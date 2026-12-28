import Foundation

/// Ask the Mac client to handle library operations. Steam owns sign-in and installation.
enum MacSteam {
    static let support = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support")
    static let applications = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Applications")
    static let launcher = Runtime.root.appendingPathComponent("Client/Steam.app")
    static let proton = applications.appendingPathComponent("Proton-ish.app")
    static let library = support.appendingPathComponent("Steam/steamapps")
    static let environment = support.appendingPathComponent("protonish")
    static let engines = support.appendingPathComponent("Highball/engines")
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
    static var engineInstalled: Bool {
        ((try? FileManager.default.contentsOfDirectory(atPath:engines.path)) ?? []).contains { $0.hasPrefix("x64-crossover") }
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
