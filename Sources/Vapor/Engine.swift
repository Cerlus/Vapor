import Foundation

enum Paths {
    static let support = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Application Support/Vapor")
    /// Set by VaporModel whenever the engine changes.
    static var activeWine: String = UserDefaults.standard.string(forKey: "winePath") ?? ""

    /// Sikarugir engines use their wrapper's own prefix (Sikarugir creates and
    /// maintains it correctly); WineHQ builds use Vapor's own bottle.
    static var bottle: URL {
        if let range = activeWine.range(of: ".app/Contents/"), WineRuntime.isCrossOverEngine(activeWine) {
            return URL(fileURLWithPath: String(activeWine[..<range.upperBound]) + "SharedSupport/prefix")
        }
        return support.appendingPathComponent("Bottles/Steam")
    }

    static var steamDir: URL { bottle.appendingPathComponent("drive_c/Program Files (x86)/Steam") }
    static var steamExe: URL { steamDir.appendingPathComponent("steam.exe") }
}

enum Defaults {
    static let steamInstallerURL = URL(string: "https://cdn.cloudflare.steamstatic.com/client/installer/SteamSetup.exe")!
    // Steam's built-in browser (CEF) is the fussy part under Wine; these keep it on the safe path.
    static let launchFlags = "-no-cef-sandbox"
    static let oldLaunchFlags = "-no-cef-sandbox -cef-disable-gpu -cef-disable-gpu-compositing"
}

enum WineRuntime {
    static let bundleNames = ["Wine Staging.app", "Wine Devel.app", "Wine Stable.app"]

    static func isCrossOverEngine(_ path: String) -> Bool {
        path.contains("/Sikarugir/") || path.contains("CrossOver")
    }

    /// Prefers a CrossOver-source engine from a Sikarugir wrapper (Steam renders
    /// correctly there), then falls back to WineHQ builds.
    static func detect() -> String? {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        if let cx = sikarugirEngine(home: home) { return cx }
        for base in ["\(home)/Applications", "/Applications"] {
            for app in bundleNames {
                if let p = binary(inApp: "\(base)/\(app)") { return p }
            }
        }
        return nil
    }

    static func sikarugirEngine(home: String) -> String? {
        let dir = "\(home)/Applications/Sikarugir"
        guard let apps = try? FileManager.default.contentsOfDirectory(atPath: dir) else { return nil }
        for app in apps.sorted() where app.hasSuffix(".app") {
            if let p = binary(inApp: "\(dir)/\(app)") { return p }
        }
        return nil
    }

    static func binary(inApp appPath: String) -> String? {
        for folder in ["Contents/Resources/wine/bin", "Contents/SharedSupport/wine/bin"] {
            for name in ["wine", "wine64"] {
                let p = "\(appPath)/\(folder)/\(name)"
                if FileManager.default.isExecutableFile(atPath: p) { return p }
            }
        }
        return nil
    }
}

enum VaporError: LocalizedError {
    case step(String)
    var errorDescription: String? {
        switch self { case .step(let s): return s }
    }
}

struct SteamGame: Identifiable, Hashable {
    let id: String
    let name: String
    /// Art from Steam's own library cache (covers playtests the public CDN lacks).
    var localHeader: URL? = nil
    var headerURL: URL? { URL(string: "https://cdn.cloudflare.steamstatic.com/steam/apps/\(id)/header.jpg") }
}

enum SteamLibrary {
    static let hiddenAppIDs: Set<String> = ["228980"] // Steamworks Common Redistributables

    static func installedGames() -> [SteamGame] {
        let dir = Paths.steamDir.appendingPathComponent("steamapps")
        guard let files = try? FileManager.default.contentsOfDirectory(atPath: dir.path) else { return [] }
        return files
            .filter { $0.hasPrefix("appmanifest_") && $0.hasSuffix(".acf") }
            .compactMap { file -> SteamGame? in
                guard let text = try? String(contentsOf: dir.appendingPathComponent(file), encoding: .utf8),
                      let id = value("appid", in: text),
                      let name = value("name", in: text),
                      !hiddenAppIDs.contains(id) else { return nil }
                return SteamGame(id: id, name: name, localHeader: cachedArt(for: id))
            }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    /// Finds the best wide image Steam has cached for an app. Newer clients
    /// store art in hashed subfolders, so search the app's folder recursively.
    static func cachedArt(for appID: String) -> URL? {
        let dir = Paths.steamDir.appendingPathComponent("appcache/librarycache/\(appID)")
        guard let walker = FileManager.default.enumerator(at: dir, includingPropertiesForKeys: nil) else { return nil }
        var found: [String: URL] = [:]
        for case let url as URL in walker { found[url.lastPathComponent] = url }
        for name in ["library_header.jpg", "header.jpg", "library_hero.jpg"] {
            if let url = found[name] { return url }
        }
        return nil
    }

    /// Reads a top-level "key" "value" pair from a Steam .acf manifest.
    static func value(_ key: String, in text: String) -> String? {
        for line in text.split(separator: "\n") {
            let parts = line.split(separator: "\"")
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }
            if parts.count >= 2, parts[0] == key { return parts[1] }
        }
        return nil
    }
}

/// How DirectX calls are translated to Metal on the CX engine.
enum Renderer: String, CaseIterable, Identifiable {
    case d3dmetal, dxmt, dxvk
    var id: String { rawValue }
    var label: String {
        switch self {
        case .d3dmetal: return "D3DMetal (Apple GPTK) — best compatibility"
        case .dxmt: return "DXMT — fast DirectX 11"
        case .dxvk: return "DXVK (via Vulkan) — fallback"
        }
    }
}
