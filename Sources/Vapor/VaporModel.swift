import Foundation
import AppKit

@MainActor
final class VaporModel: ObservableObject {
    enum Status: Equatable {
        case idle
        case working(String)
        case steamRunning
        case error(String)
    }

    @Published var status: Status = .idle
    @Published var log: String = ""
    @Published var games: [SteamGame] = []
    @Published var epicGames: [EpicGame] = []
    @Published var epicSignedIn = false
    /// The Epic game being downloaded, and Legendary's latest progress line.
    @Published var epicInstalling: String?
    @Published var epicProgress = ""
    @Published var winePath: String {
        didSet {
            UserDefaults.standard.set(winePath, forKey: "winePath")
            Paths.activeWine = winePath
        }
    }
    @Published var launchFlags: String { didSet { UserDefaults.standard.set(launchFlags, forKey: "launchFlags") } }
    @Published var renderer: Renderer { didSet { UserDefaults.standard.set(renderer.rawValue, forKey: "renderer") } }
    @Published var showFPS: Bool { didSet { UserDefaults.standard.set(showFPS, forKey: "showFPS") } }
    @Published var verboseLogs: Bool { didSet { UserDefaults.standard.set(verboseLogs, forKey: "verboseLogs") } }

    private var steamProcess: Process?
    private var watchTimer: Timer?
    private var lastLaunch = Date.distantPast

    init() {
        let d = UserDefaults.standard
        let initialWine = d.string(forKey: "winePath") ?? WineRuntime.detect() ?? ""
        _winePath = Published(initialValue: initialWine)
        let savedFlags = d.string(forKey: "launchFlags")
        _launchFlags = Published(initialValue: (savedFlags == nil || savedFlags == Defaults.oldLaunchFlags) ? Defaults.launchFlags : savedFlags!)
        _renderer = Published(initialValue: Renderer(rawValue: d.string(forKey: "renderer") ?? "") ?? .d3dmetal)
        _verboseLogs = Published(initialValue: d.bool(forKey: "verboseLogs"))
        _showFPS = Published(initialValue: d.bool(forKey: "showFPS"))
        Paths.activeWine = initialWine
        try? FileManager.default.createDirectory(at: Paths.bottle.deletingLastPathComponent(),
                                                 withIntermediateDirectories: true)
        refresh()
        startWatching()
        Task { await syncEpicLibraryIfStale() }
    }

    /// Polls every 3s for a running Windows steam.exe so status stays right
    /// even after Steam's updater restarts itself.
    private func startWatching() {
        watchTimer = Timer.scheduledTimer(withTimeInterval: 3, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.syncSteamStatus() }
        }
    }

    private func syncSteamStatus() {
        if !setupComplete { refresh() }
        let running = Self.isWindowsSteamRunning()
        if running && (status == .idle) { status = .steamRunning }
        let starting = Date().timeIntervalSince(lastLaunch) < 90 // Steam can take a while to appear
        if !running && !starting && status == .steamRunning && steamProcess == nil { status = .idle; refresh() }
    }

    nonisolated static func isWindowsSteamRunning() -> Bool {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/pgrep")
        p.arguments = ["-fi", "steam\\.exe"]
        p.standardOutput = FileHandle.nullDevice
        p.standardError = FileHandle.nullDevice
        do { try p.run(); p.waitUntilExit() } catch { return false }
        return p.terminationStatus == 0
    }

    var wineFound: Bool { FileManager.default.isExecutableFile(atPath: winePath) }
    var steamInstalled: Bool { FileManager.default.fileExists(atPath: Paths.steamExe.path) }
    var isBusy: Bool { if case .working = status { return true } else { return false } }
    private var wineBinDir: String { (winePath as NSString).deletingLastPathComponent }

    func refresh() {
        if let found = WineRuntime.detect(),
           !wineFound || (!WineRuntime.isCrossOverEngine(winePath) && WineRuntime.isCrossOverEngine(found)) {
            winePath = found
        }
        games = SteamLibrary.installedGames()
        refreshEpic()
        objectWillChange.send()
    }

    // MARK: Steam

    func setUpSteam() {
        Task {
            do {
                if wrapperApp != nil {
                    try await setUpSteamInWrapper()
                    return
                }
                var code: Int32 = 0
                let bottleExists = FileManager.default.fileExists(atPath: Paths.bottle.appendingPathComponent("system.reg").path)
                if !bottleExists {
                    status = .working("Creating Windows bottle…")
                    appendLog("== Creating bottle at \(Paths.bottle.path)\n")
                    code = await runWine(["wineboot", "--init"])
                    guard code == 0 else { throw VaporError.step("Bottle setup failed (code \(code)). See log.") }
                } else {
                    appendLog("== Using existing bottle at \(Paths.bottle.path)\n")
                }
                _ = await runWine(["reg", "add", "HKCU\\Software\\Wine", "/v", "Version", "/d", "win10", "/f"])

                status = .working("Downloading Steam installer…")
                let installer = Paths.support.appendingPathComponent("SteamSetup.exe")
                let (tmp, response) = try await URLSession.shared.download(from: Defaults.steamInstallerURL)
                guard (response as? HTTPURLResponse)?.statusCode == 200 else {
                    throw VaporError.step("Couldn't download the Steam installer.")
                }
                try? FileManager.default.removeItem(at: installer)
                try FileManager.default.moveItem(at: tmp, to: installer)

                status = .working("Installing Steam…")
                appendLog("== Running SteamSetup.exe\n")
                code = await runWine([installer.path, "/S"])
                appendLog("== Installer finished (code \(code))\n")
                guard steamInstalled else { throw VaporError.step("Steam didn't install. See log.") }
                status = .idle
                refresh()
            } catch {
                status = .error(error.localizedDescription)
                appendLog("!! \(error.localizedDescription)\n")
            }
        }
    }

    func launchSteam(extraArgs: [String] = []) {
        guard steamProcess == nil, status != .steamRunning, wineFound, steamInstalled else { return }
        lastLaunch = Date()
        if wrapperApp != nil {
            runInWrapper(program: "/Program Files (x86)/Steam/steam.exe",
                         flags: ([launchFlags] + extraArgs).joined(separator: " "),
                         newInstance: true)
            status = .steamRunning
            return
        }
        let args = [Paths.steamExe.path]
            + launchFlags.split(separator: " ").map(String.init)
            + extraArgs
        let p = makeProcess(args)
        p.terminationHandler = { [weak self] proc in
            (proc.standardOutput as? Pipe)?.fileHandleForReading.readabilityHandler = nil
            let code = proc.terminationStatus
            Task { @MainActor in
                guard let self else { return }
                self.steamProcess = nil
                self.appendLog("== Steam launcher process exited (code \(code)); watching for Steam\n")
                self.refresh()
            }
        }
        do {
            try p.run()
            steamProcess = p
            status = .steamRunning
            appendLog("== Launching Steam \(launchFlags)\n")
        } catch {
            status = .error("Couldn't start Wine: \(error.localizedDescription)")
        }
    }

    func launchGame(_ game: SteamGame) {
        appendLog("== Launching \(game.name) (\(game.id))\n")
        if steamProcess == nil && status != .steamRunning {
            launchSteam(extraArgs: ["-applaunch", game.id])
        } else if wrapperApp != nil {
            runInWrapper(program: "/Program Files (x86)/Steam/steam.exe",
                         flags: "\(launchFlags) -applaunch \(game.id)", newInstance: true)
        } else {
            let p = makeProcess([Paths.steamExe.path, "-applaunch", game.id])
            p.terminationHandler = { proc in
                (proc.standardOutput as? Pipe)?.fileHandleForReading.readabilityHandler = nil
            }
            try? p.run()
        }
    }

    func stopSteam() {
        Task {
            status = .working("Stopping Steam…")
            _ = await runWine(["-k"], executable: wineBinDir + "/wineserver")
            if let app = wrapperApp {
                let p = Process()
                p.executableURL = URL(fileURLWithPath: "/usr/bin/pkill")
                p.arguments = ["-f", app + "/Contents/MacOS"]
                try? p.run(); p.waitUntilExit()
            }
            steamProcess = nil
            status = .idle
            refresh()
        }
    }

    func runWinecfg() {
        Task { _ = await runWine(["winecfg"]) }
    }

    func chooseWine() {
        let panel = NSOpenPanel()
        panel.message = "Choose a Wine app (e.g. Wine Staging.app) or a wine binary"
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.treatsFilePackagesAsDirectories = false
        if panel.runModal() == .OK, let url = panel.url {
            winePath = url.pathExtension == "app" ? (WineRuntime.binary(inApp: url.path) ?? url.path) : url.path
        }
    }

    // MARK: Setup assistant (first run)

    var setupComplete: Bool { wineFound && steamInstalled }
    /// Lets people reopen the checklist from Settings after setup.
    @Published var showChecklist = false

    static let brewPaths = ["/opt/homebrew/bin/brew", "/usr/local/bin/brew"]
    var brewPath: String? { Self.brewPaths.first { FileManager.default.isExecutableFile(atPath: $0) } }
    var hasHomebrew: Bool { brewPath != nil }

    static var sikarugirCreatorURL: URL? {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        return ["/Applications/Sikarugir Creator.app", "\(home)/Applications/Sikarugir Creator.app"]
            .first { FileManager.default.fileExists(atPath: $0) }
            .map { URL(fileURLWithPath: $0) }
    }
    var hasSikarugir: Bool { Self.sikarugirCreatorURL != nil }
    var hasEngine: Bool { wineFound }

    /// Installs Sikarugir Creator with Homebrew (the same three commands as the
    /// manual setup), streaming output to the log.
    func installSikarugir() {
        guard let brew = brewPath else { return }
        Task {
            status = .working("Installing Sikarugir…")
            let steps: [[String]] = [
                ["tap", "sikarugir-app/sikarugir"],
                ["trust", "--cask", "sikarugir-app/sikarugir/sikarugir"],
                ["install", "--cask", "sikarugir-app/sikarugir/sikarugir"],
            ]
            for args in steps {
                appendLog("$ brew \(args.joined(separator: " "))\n")
                let code = await runTool(brew, args)
                if code != 0 && args.first == "install" {
                    status = .error("Sikarugir install failed (code \(code)). See log.")
                    return
                }
            }
            if let app = Self.sikarugirCreatorURL {
                _ = await runTool("/usr/bin/xattr", ["-dr", "com.apple.quarantine", app.path])
            }
            status = .idle
            appendLog("== Sikarugir installed\n")
            objectWillChange.send()
        }
    }

    func openSikarugirCreator() {
        if let app = Self.sikarugirCreatorURL { NSWorkspace.shared.open(app) }
    }

    /// Runs a command-line tool (not Wine), streaming its output to the log.
    func runTool(_ path: String, _ args: [String], onOutput: ((String) -> Void)? = nil) async -> Int32 {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: path)
        p.arguments = args
        var env = ProcessInfo.processInfo.environment
        env["NONINTERACTIVE"] = "1"
        env["HOMEBREW_NO_ENV_HINTS"] = "1"
        env["PATH"] = "/opt/homebrew/bin:/usr/local/bin:" + (env["PATH"] ?? "/usr/bin:/bin")
        p.environment = env
        let out = Pipe(), input = Pipe()
        p.standardOutput = out
        p.standardError = out
        p.standardInput = input
        out.fileHandleForReading.readabilityHandler = { [weak self] h in
            let data = h.availableData
            guard !data.isEmpty, let text = String(data: data, encoding: .utf8) else { return }
            Task { @MainActor in self?.appendLog(text); onOutput?(text) }
        }
        return await withCheckedContinuation { (cont: CheckedContinuation<Int32, Never>) in
            p.terminationHandler = { proc in
                (proc.standardOutput as? Pipe)?.fileHandleForReading.readabilityHandler = nil
                cont.resume(returning: proc.terminationStatus)
            }
            do {
                try p.run()
                // Answer "yes" to any Homebrew confirmation prompt.
                input.fileHandleForWriting.write("y\ny\n".data(using: .utf8)!)
                try? input.fileHandleForWriting.close()
            } catch {
                appendLog("!! Couldn't run \(path): \(error.localizedDescription)\n")
                cont.resume(returning: -1)
            }
        }
    }

    // MARK: Sikarugir wrapper mode
    // A Sikarugir engine only runs reliably with the environment its own
    // launcher builds, so in CX mode Vapor hands files to the wrapper app
    // (it opens any file with Wine) instead of calling wine directly.

    var wrapperApp: String? {
        guard WineRuntime.isCrossOverEngine(winePath),
              let range = winePath.range(of: ".app/") else { return nil }
        return String(winePath[..<range.lowerBound]) + ".app"
    }

    /// Points the wrapper at a Windows program (path relative to C:) with flags,
    /// re-seals its signature, and opens it. The wrapper's own launcher then runs
    /// the program with the environment the engine needs.
    func runInWrapper(program: String, flags: String, newInstance: Bool = false) {
        guard let app = wrapperApp else { return }
        let plistURL = URL(fileURLWithPath: app + "/Contents/Info.plist")
        do {
            let data = try Data(contentsOf: plistURL)
            guard var dict = try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any] else {
                throw VaporError.step("Wrapper Info.plist is unreadable")
            }
            dict["Program Name and Path"] = program
            dict["Program Flags"] = flags
            dict["D3DMETAL"] = renderer == .d3dmetal ? 1 : 0
            dict["DXVK"] = renderer == .dxvk ? 1 : 0   // both off = DXMT
            // Performance: Sikarugir's default logs every DLL load (+loaddll);
            // keep Wine quiet unless verbose logs are on.
            dict["WINEDEBUG"] = verboseLogs ? "-plugplay,+loaddll" : "-all"
            dict["WINEMSYNC"] = 1
            dict["FASTMATH"] = 1          // MoltenVK fast math (DXVK path)
            dict["METAL_HUD"] = showFPS ? 1 : 0
            let out = try PropertyListSerialization.data(fromPropertyList: dict, format: .xml, options: 0)
            try out.write(to: plistURL)
        } catch {
            appendLog("!! Couldn't configure wrapper: \(error.localizedDescription)\n")
            return
        }
        // Sikarugir wrappers aren't code-signed (their launcher is a symlink),
        // so editing Info.plist needs no re-signing; just open the wrapper.
        // -n starts a second launcher, which hands -applaunch to the running Steam.
        for (tool, args) in [("/usr/bin/open", newInstance ? ["-n", app] : [app])] {
            let p = Process()
            p.executableURL = URL(fileURLWithPath: tool)
            p.arguments = args
            p.standardOutput = FileHandle.nullDevice
            p.standardError = FileHandle.nullDevice
            do { try p.run(); if tool.hasSuffix("codesign") { p.waitUntilExit() } }
            catch { appendLog("!! \(tool) failed: \(error.localizedDescription)\n") }
        }
        appendLog("== Wrapper running \(program) \(flags) [\(renderer.rawValue)]\n")
    }

    /// Opens Sikarugir's Configure window (Winetricks, renderer, etc.).
    /// Points the wrapper at a no-op program first so Steam doesn't pop up.
    func openEngineConfigure() {
        guard let app = wrapperApp else { return }
        let plistURL = URL(fileURLWithPath: app + "/Contents/Info.plist")
        if let data = try? Data(contentsOf: plistURL),
           var dict = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any] {
            dict["Program Name and Path"] = "/nothing.exe"
            dict["Program Flags"] = ""
            if let out = try? PropertyListSerialization.data(fromPropertyList: dict, format: .xml, options: 0) {
                try? out.write(to: plistURL)
            }
        }
        NSWorkspace.shared.open(URL(fileURLWithPath: app + "/Contents/Configure.app"))
        appendLog("== Opened engine Configure (quit Steam first for Winetricks)\n")
    }

    private func setUpSteamInWrapper() async throws {
        status = .working("Downloading Steam installer…")
        let installer = Paths.bottle.appendingPathComponent("drive_c/SteamSetup.exe")
        let (tmp, response) = try await URLSession.shared.download(from: Defaults.steamInstallerURL)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else {
            throw VaporError.step("Couldn't download the Steam installer.")
        }
        try? FileManager.default.removeItem(at: installer)
        try FileManager.default.moveItem(at: tmp, to: installer)
        status = .working("Installing Steam…")
        runInWrapper(program: "/SteamSetup.exe", flags: "/S", newInstance: true)
        for _ in 0..<300 { // wait up to 10 minutes
            if steamInstalled { break }
            try await Task.sleep(nanoseconds: 2_000_000_000)
        }
        guard steamInstalled else { throw VaporError.step("Steam didn't install. See log.") }
        appendLog("== Steam installed\n")
        status = .idle
        refresh()
    }

    // MARK: Process plumbing

    private func environment() -> [String: String] {
        var env = ProcessInfo.processInfo.environment
        env["PATH"] = wineBinDir + ":" + (env["PATH"] ?? "/usr/bin:/bin")
        env["WINEPREFIX"] = Paths.bottle.path
        env["WINEDEBUG"] = verboseLogs ? "fixme-all" : "-all"
        env["WINEMSYNC"] = "1"
        env["MVK_CONFIG_LOG_LEVEL"] = verboseLogs ? "3" : "1"
        // Engines inside a wrapper app (Sikarugir) keep their libraries in
        // Contents/Frameworks; their launcher normally adds this path for them.
        if let range = winePath.range(of: ".app/Contents/") {
            let contents = String(winePath[..<range.upperBound])
            env["DYLD_FALLBACK_LIBRARY_PATH"] = contents + "Frameworks:" + contents + "SharedSupport/wine/lib:/usr/lib"
        }
        return env
    }

    func makeProcess(_ args: [String], executable: String? = nil) -> Process {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: executable ?? winePath)
        p.arguments = args
        p.environment = environment()
        p.currentDirectoryURL = Paths.support
        let pipe = Pipe()
        p.standardOutput = pipe
        p.standardError = pipe
        pipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            guard !data.isEmpty, let text = String(data: data, encoding: .utf8) else { return }
            Task { @MainActor in self?.appendLog(text) }
        }
        return p
    }

    @discardableResult
    private func runWine(_ args: [String], executable: String? = nil) async -> Int32 {
        let p = makeProcess(args, executable: executable)
        return await withCheckedContinuation { (cont: CheckedContinuation<Int32, Never>) in
            p.terminationHandler = { proc in
                (proc.standardOutput as? Pipe)?.fileHandleForReading.readabilityHandler = nil
                cont.resume(returning: proc.terminationStatus)
            }
            do {
                try p.run()
            } catch {
                appendLog("!! Couldn't run \(args.first ?? "wine"): \(error.localizedDescription)\n")
                cont.resume(returning: -1)
            }
        }
    }

    func appendLog(_ text: String) {
        // Show the home folder as ~ so screenshots never reveal the username.
        log += text.replacingOccurrences(of: NSHomeDirectory(), with: "~")
        if log.count > 200_000 { log = String(log.suffix(150_000)) }
    }
}
