import Foundation
import AppKit

// MARK: Epic Games (through Legendary)

extension VaporModel {
    var legendaryPath: String? { EpicStore.legendaryPath() }
    var hasLegendary: Bool { legendaryPath != nil }

    func refreshEpic() {
        epicSignedIn = EpicStore.isSignedIn
        epicGames = epicSignedIn ? EpicStore.games() : []
    }

    /// Installs Legendary with pipx (from Homebrew), so it stays out of the system Python.
    func installLegendary() {
        guard let brew = brewPath else { return }
        Task {
            status = .working("Installing Legendary…")
            appendLog("$ brew install pipx\n")
            guard await runTool(brew, ["install", "pipx"]) == 0 else {
                status = .error("Couldn't install pipx. See log."); return
            }
            let pipx = (brew as NSString).deletingLastPathComponent + "/pipx"
            appendLog("$ pipx install legendary-gl\n")
            _ = await runTool(pipx, ["install", "legendary-gl"])
            guard hasLegendary else { status = .error("Legendary didn't install. See log."); return }
            appendLog("== Legendary installed\n")
            status = .idle
            objectWillChange.send()
        }
    }

    func openEpicLogin() { NSWorkspace.shared.open(EpicStore.loginURL) }

    /// Signs in with the one-time code from Epic's login page. The code is never logged.
    func signInEpic(pasted: String) {
        guard let legendary = legendaryPath else { return }
        guard let code = EpicStore.authCode(from: pasted) else {
            status = .error("That doesn't look like an Epic code. Copy the authorizationCode value."); return
        }
        Task {
            status = .working("Signing in to Epic…")
            appendLog("$ legendary auth --code ••••••\n")
            let (exit, _) = await runCapture(legendary, ["auth", "--code", code], logErrors: false)
            refreshEpic()
            guard exit == 0, epicSignedIn else {
                status = .error("Epic sign-in failed. Codes expire fast, so get a fresh one."); return
            }
            appendLog("== Signed in to Epic\n")
            await syncEpicLibrary()
            status = .idle
        }
    }

    func signOutEpic() {
        guard let legendary = legendaryPath else { return }
        Task {
            _ = await runCapture(legendary, ["auth", "--delete"])
            try? FileManager.default.removeItem(at: EpicStore.libraryCache)
            appendLog("== Signed out of Epic\n")
            refreshEpic()
        }
    }

    func syncEpicLibraryIfStale() async {
        guard EpicStore.isSignedIn, hasLegendary else { return }
        let date = (try? EpicStore.libraryCache.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
        if date == nil || Date().timeIntervalSince(date!) > 6 * 3600 { await syncEpicLibrary() }
    }

    /// Fetches the owned-games list (Windows builds) and caches it for fast startup.
    func syncEpicLibrary() async {
        guard let legendary = legendaryPath else { return }
        let wasIdle = !isBusy
        if wasIdle { status = .working("Syncing Epic library…") }
        var (code, data) = await runCapture(legendary, ["list", "--json", "--platform", "Windows"])
        if code != 0 { (code, data) = await runCapture(legendary, ["list", "--json"]) }
        if code == 0, let body = EpicStore.jsonBody(data) {
            try? body.write(to: EpicStore.libraryCache)
            refreshEpic()
            appendLog("== Epic library synced (\(epicGames.count) games, \(epicGames.filter { $0.art != nil }.count) with art)\n")
        } else {
            appendLog("!! Couldn't sync the Epic library (code \(code))\n")
        }
        if wasIdle { status = .idle }
    }

    func syncEpic() { Task { await syncEpicLibrary() } }

    /// Downloads the Windows build into C:\Epic Games inside the engine's prefix.
    func installEpic(_ game: EpicGame) {
        guard let legendary = legendaryPath, epicInstalling == nil else { return }
        Task {
            epicInstalling = game.id
            epicProgress = "Starting…"
            status = .working("Installing \(game.title)…")
            try? FileManager.default.createDirectory(at: EpicStore.installBase, withIntermediateDirectories: true)
            appendLog("$ legendary install \(game.id) --platform Windows\n")
            let code = await runTool(legendary, ["-y", "install", game.id, "--platform", "Windows",
                                                 "--base-path", EpicStore.installBase.path, "--skip-sdl"]) { text in
                if let line = Self.progressLine(text) { self.epicProgress = line }
            }
            epicInstalling = nil
            epicProgress = ""
            refreshEpic()
            if code == 0, epicGames.first(where: { $0.id == game.id })?.isInstalled == true {
                appendLog("== Installed \(game.title)\n")
                status = .idle
            } else {
                status = .error("\(game.title) didn't install (code \(code)). See log.")
            }
        }
    }

    /// "Progress: 41.20% (…), ETA: 00:03:12" → "41% · 3 min left"
    nonisolated static func progressLine(_ text: String) -> String? {
        guard let r = text.range(of: #"Progress: ([0-9.]+)%"#, options: .regularExpression) else { return nil }
        let pct = text[r].dropFirst("Progress: ".count).dropLast()
        var line = "\(Int(Double(pct) ?? 0))%"
        if let e = text.range(of: #"ETA: \d+:\d\d:\d\d"#, options: .regularExpression) {
            let parts = text[e].dropFirst(5).split(separator: ":").compactMap { Int($0) }
            if parts.count == 3 {
                let mins = parts[0] * 60 + parts[1] + (parts[2] > 0 ? 1 : 0)
                line += " · \(mins) min left"
            }
        }
        return line
    }

    /// Asks Legendary for the launch command (with a fresh Epic login token), then
    /// runs the exe through the same engine and graphics settings as Steam games.
    func launchEpic(_ game: EpicGame) {
        guard let legendary = legendaryPath else { return }
        Task {
            let before = status
            status = .working("Starting \(game.title)…")
            appendLog("== Launching \(game.title) (Epic)\n")
            var (code, data) = await runCapture(legendary, ["launch", game.id, "--json", "--no-wine", "--skip-version-check"])
            if code != 0 { (code, data) = await runCapture(legendary, ["launch", game.id, "--json", "--skip-version-check"]) }
            guard code == 0, let launch = EpicStore.launchInfo(data) else {
                status = .error("Legendary couldn't prepare \(game.title). See log."); return
            }
            if wrapperApp != nil, let program = EpicStore.driveCPath(launch.executable) {
                runInWrapper(program: program,
                             flags: launch.arguments.map(EpicStore.quoted).joined(separator: " "),
                             newInstance: true)
            } else {
                let p = makeProcess([launch.executable] + launch.arguments)
                p.currentDirectoryURL = URL(fileURLWithPath: launch.workingDirectory)
                p.terminationHandler = { proc in
                    (proc.standardOutput as? Pipe)?.fileHandleForReading.readabilityHandler = nil
                }
                do { try p.run() } catch {
                    status = .error("Couldn't start Wine: \(error.localizedDescription)"); return
                }
            }
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            status = before == .steamRunning ? .steamRunning : .idle
        }
    }

    func showEpicFolder() {
        try? FileManager.default.createDirectory(at: EpicStore.installBase, withIntermediateDirectories: true)
        NSWorkspace.shared.open(EpicStore.installBase)
    }

    /// Runs a tool and returns its stdout; stderr goes to the log unless it may hold secrets.
    func runCapture(_ path: String, _ args: [String], logErrors: Bool = true) async -> (Int32, Data) {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: path)
        p.arguments = args
        var env = ProcessInfo.processInfo.environment
        env["PATH"] = "/opt/homebrew/bin:/usr/local/bin:" + (env["PATH"] ?? "/usr/bin:/bin")
        p.environment = env
        let out = Pipe(), err = Pipe()
        p.standardOutput = out
        p.standardError = err
        p.standardInput = FileHandle.nullDevice
        return await withCheckedContinuation { (cont: CheckedContinuation<(Int32, Data), Never>) in
            DispatchQueue.global().async {
                do { try p.run() } catch {
                    cont.resume(returning: (-1, Data())); return
                }
                // Read both pipes fully before waiting, so a big library list can't stall the pipe.
                var errData = Data()
                let group = DispatchGroup()
                group.enter()
                DispatchQueue.global().async { errData = err.fileHandleForReading.readDataToEndOfFile(); group.leave() }
                let data = out.fileHandleForReading.readDataToEndOfFile()
                group.wait()
                p.waitUntilExit()
                let code = p.terminationStatus
                if logErrors, code != 0, let text = String(data: errData, encoding: .utf8), !text.isEmpty {
                    Task { @MainActor in self.appendLog(text) }
                }
                cont.resume(returning: (code, data))
            }
        }
    }
}
