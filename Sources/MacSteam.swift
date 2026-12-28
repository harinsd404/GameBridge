import Foundation

/// Ask the Mac client to handle library operations. Steam owns sign-in and installation.
enum MacSteam {
    static let support = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support")
    static let applications = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Applications")
    static let launcher = Runtime.root.appendingPathComponent("Client/Steam.app")
    static var proton: URL {
        let local = applications.appendingPathComponent("Proton-ish.app")
        return FileManager.default.fileExists(atPath:local.path) ? local : URL(fileURLWithPath:"/Applications/Proton-ish.app")
    }
    static let library = support.appendingPathComponent("Steam/steamapps")
    static let environment = support.appendingPathComponent("protonish")
    static var enabled: Bool {
        let plist = launcher.appendingPathComponent("Contents/Info.plist")
        guard let data = try? Data(contentsOf: plist),
              let info = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String:Any],
              info["CFBundleIdentifier"] as? String == "com.valvesoftware.steam",
              let options = info["LSEnvironment"] as? [String:String],
              options.values.contains(where: { $0 == launcher.appendingPathComponent("Contents/MacOS/protonish.dylib").path && FileManager.default.fileExists(atPath:$0) })
        else { return false }
        return true
    }
    static func hasRunner(at root: URL) -> Bool {
        let fm = FileManager.default
        let runners = root.appendingPathComponent("runners")
        let builds = (try? fm.contentsOfDirectory(atPath:runners.path)) ?? []
        return fm.fileExists(atPath:root.appendingPathComponent("bridge/steamclient64.dll").path) &&
            builds.contains { $0.hasPrefix("highball-") && fm.isExecutableFile(atPath:runners.appendingPathComponent($0 + "/root/bin/wine").path) }
    }
    static var engineInstalled: Bool { hasRunner(at:environment) }

    // Recheck just the requested manifest on Play. Full discovery runs on refresh.
    static func state(for id:UInt32, in folder: URL = library) -> GameState {
        let url = folder.appendingPathComponent("appmanifest_\(id).acf")
        guard let text = try? String(contentsOf:url, encoding:.utf8),
              let match = Manifest(text, in:folder), match.game.steam == id else { return .available }
        return match.state
    }

    enum Request: Equatable {
        case library, details(UInt32), store(UInt32), install(UInt32), downloads, play(UInt32)
        var address: URL {
            let route: String
            switch self {
            case .library: route = "open/games"
            case .details(let id): route = "nav/games/details/\(id)"
            case .store(let id): route = "store/\(id)"
            case .install(let id): route = "install/\(id)"
            case .downloads: route = "open/downloads"
            case .play(let id): route = "run/\(id)"
            }
            return URL(string:"steam://" + route)!
        }
        static func action(for id:UInt32, state:GameState) -> Request {
            switch state {
            case .available, .missing: return .install(id)
            case .installing: return .downloads
            case .ready: return .play(id)
            }
        }
    }
    static func scan(games: [Game]) -> [Manifest] {
        let ids = Set(games.compactMap { $0.steam })
        return Manifest.scan(in: library).filter { record in
            guard let id = record.game.steam else { return false }
            if ids.contains(id) { return true }
            // Include added Windows titles without bringing unrelated native Mac games into the list.
            let folder = library.appendingPathComponent("compatdata/\(id)")
            return FileManager.default.fileExists(atPath:folder.path)
        }
    }
}

// Track this launch only. Sample the final few KB and never persist log content.
struct RepoStart {
    let started = Date()
    let base: URL
    init(library:URL = MacSteam.library) {
        base = library.appendingPathComponent("compatdata/3241660")
    }
    static func phase(player:String, runner:String) -> String? {
        if player.contains("Switch to UI Inputs") || player.contains("Switch to Player Inputs") ||
            player.contains("ApplicationQuit") || runner.contains("=== game exited status=") { return nil }
        if player.contains("Steam - App ID") { return "메뉴 불러오는 중" }
        if player.contains("Direct3D:") { return "그래픽 준비 중" }
        if !player.isEmpty || runner.contains("=== launching (") { return "게임 시작 중" }
        if runner.contains("=== building the prefix") { return "첫 실행 환경 준비 중" }
        return runner.isEmpty ? "Steam 연결 중" : "Windows 환경 준비 중"
    }
    func recent(_ path:String) -> String {
        let url = base.appendingPathComponent(path)
        guard let attrs = try? url.resourceValues(forKeys:[.isRegularFileKey,.contentModificationDateKey]),
              attrs.isRegularFile == true, let time = attrs.contentModificationDate, time >= started,
              let file = try? FileHandle(forReadingFrom:url) else { return "" }
        defer { try? file.close() }
        guard let size = try? file.seekToEnd() else { return "" }
        let limit:UInt64 = 16384
        do {
            try file.seek(toOffset:size > limit ? size-limit : 0)
            return String(decoding:try file.read(upToCount:Int(limit)) ?? Data(), as:UTF8.self)
        } catch { return "" }
    }
    func phase() -> String? {
        let log = recent("protonish-run.log").components(separatedBy:"=== notproton run").last ?? ""
        let player = recent("pfx/drive_c/users/steamuser/AppData/LocalLow/semiwork/Repo/Player.log")
        return Self.phase(player:player,runner:log)
    }
}
