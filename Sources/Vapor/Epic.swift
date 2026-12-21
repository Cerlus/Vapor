import Foundation

/// An Epic Games Store title, as Legendary (the open-source Epic client) sees it.
struct EpicGame: Identifiable, Hashable {
    let id: String          // Legendary's app_name
    let title: String
    var art: URL? = nil
    var installPath: String? = nil
    var isInstalled: Bool { installPath != nil }
}

/// Vapor talks to Epic through Legendary instead of running Epic's own launcher
/// under Wine: Legendary runs natively on the Mac, so only the game itself goes
/// through the engine.
enum EpicStore {
    /// Legendary's login page (redirects to Epic's real sign-in with Legendary's client id).
    static let loginURL = URL(string: "https://legendary.gl/epiclogin")!

    private static var home: URL { FileManager.default.homeDirectoryForCurrentUser }
    static var configDir: URL { home.appendingPathComponent(".config/legendary") }
    static var userFile: URL { configDir.appendingPathComponent("user.json") }
    static var installedFile: URL { configDir.appendingPathComponent("installed.json") }
    static var libraryCache: URL { Paths.support.appendingPathComponent("epic-library.json") }
    /// Games go inside the engine's prefix so the wrapper can see them as C:\Epic Games.
    static var installBase: URL { Paths.bottle.appendingPathComponent("drive_c/Epic Games") }

    static func legendaryPath() -> String? {
        ["\(home.path)/.local/bin/legendary", "/opt/homebrew/bin/legendary", "/usr/local/bin/legendary"]
            .first { FileManager.default.isExecutableFile(atPath: $0) }
    }

    static var isSignedIn: Bool { FileManager.default.fileExists(atPath: userFile.path) }

    /// Accepts either the bare code or the whole JSON the login page shows.
    static func authCode(from pasted: String) -> String? {
        let text = pasted.trimmingCharacters(in: .whitespacesAndNewlines)
        if let r = text.range(of: #""authorizationCode"\s*:\s*"([^"]+)""#, options: .regularExpression) {
            let match = String(text[r])
            return match.split(separator: "\"").dropLast().last.map(String.init)
        }
        let ok = text.count >= 20 && text.allSatisfy { $0.isLetter || $0.isNumber }
        return ok ? text : nil
    }

    /// Owned games from the cached `legendary list --json`, merged with what's installed.
    static func games() -> [EpicGame] {
        var byID: [String: EpicGame] = [:]
        if let data = try? Data(contentsOf: libraryCache),
           let list = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] {
            for item in list {
                guard let id = item["app_name"] as? String,
                      let title = item["app_title"] as? String, !title.isEmpty else { continue }
                let meta = item["metadata"] as? [String: Any]
                byID[id] = EpicGame(id: id, title: title, art: art(from: meta))
            }
        }
        if let data = try? Data(contentsOf: installedFile),
           let installed = try? JSONSerialization.jsonObject(with: data) as? [String: [String: Any]] {
            for (id, info) in installed {
                let platform = info["platform"] as? String ?? "Windows"
                guard platform == "Windows", let path = info["install_path"] as? String else { continue }
                var game = byID[id] ?? EpicGame(id: id, title: info["title"] as? String ?? id)
                game.installPath = path
                byID[id] = game
            }
        }
        return byID.values.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
    }

    /// Picks the widest key art Epic has (falls back to any image it lists).
    static func art(from meta: [String: Any]?) -> URL? {
        guard let images = meta?["keyImages"] as? [[String: Any]], !images.isEmpty else { return nil }
        let preferred = ["DieselGameBox", "OfferImageWide", "DieselStoreFrontWide", "Featured", "Thumbnail", "DieselGameBoxTall"]
        let ranked = images.sorted {
            (preferred.firstIndex(of: $0["type"] as? String ?? "") ?? 99) < (preferred.firstIndex(of: $1["type"] as? String ?? "") ?? 99)
        }
        for image in ranked {
            guard let raw = image["url"] as? String else { continue }
            let encoded = raw.addingPercentEncoding(withAllowedCharacters: .urlFragmentAllowed) ?? raw
            if let url = URL(string: raw) ?? URL(string: encoded) { return url }
        }
        return nil
    }

    /// Legendary prints log lines too; keep only the JSON body.
    static func jsonBody(_ data: Data) -> Data? {
        guard let text = String(data: data, encoding: .utf8),
              let start = text.firstIndex(where: { $0 == "[" || $0 == "{" }),
              let end = text.lastIndex(where: { $0 == "]" || $0 == "}" }), start <= end else { return nil }
        let body = Data(text[start...end].utf8)
        return (try? JSONSerialization.jsonObject(with: body)) != nil ? body : nil
    }

    struct Launch {
        let executable: String
        let workingDirectory: String
        let arguments: [String]
    }

    /// Reads `legendary launch <game> --json`: the exe plus the parameters Epic's
    /// launcher would pass (including a one-time login token for online games).
    static func launchInfo(_ data: Data) -> Launch? {
        guard let body = jsonBody(data),
              let json = try? JSONSerialization.jsonObject(with: body) as? [String: Any],
              var exe = json["game_executable"] as? String else { return nil }
        let dir = json["game_directory"] as? String ?? ""
        if !exe.hasPrefix("/") { exe = (dir as NSString).appendingPathComponent(exe) }
        let work = json["working_directory"] as? String ?? (exe as NSString).deletingLastPathComponent
        let args = ["game_parameters", "egl_parameters", "user_parameters"]
            .flatMap { json[$0] as? [String] ?? [] }
        return Launch(executable: exe, workingDirectory: work, arguments: args)
    }

    /// "/…/prefix/drive_c/Epic Games/X/x.exe" → "/Epic Games/X/x.exe" (what the wrapper expects).
    static func driveCPath(_ path: String) -> String? {
        guard let r = path.range(of: "/drive_c/") else { return nil }
        return "/" + path[r.upperBound...]
    }

    static func quoted(_ arg: String) -> String {
        guard arg.contains(" ") else { return arg }
        if let eq = arg.firstIndex(of: "="), arg.hasPrefix("-") {
            return String(arg[...eq]) + "\"" + arg[arg.index(after: eq)...] + "\""
        }
        return "\"\(arg)\""
    }
}
