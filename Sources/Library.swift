import Foundation

struct Game: Identifiable, Codable, Equatable {
    var title: String
    var steam: UInt32?
    var file: URL?
    var id: String { steam.map { "steam-\($0)" } ?? file?.path ?? "" }
    var isMSI: Bool { file?.pathExtension.lowercased() == "msi" }
    var featured: Bool { steam == 3241660 || steam == 3527290 }
    static let featuredGames = [Game(title: "R.E.P.O.", steam: 3241660), Game(title: "PEAK", steam: 3527290)]

    static func appID(_ input: String) -> UInt32? {
        let s = input.trimmingCharacters(in: .whitespacesAndNewlines)
        if let id = UInt32(s), id > 0 { return id }
        guard let url = URL(string: s), let host = url.host?.lowercased() else { return nil }
        let parts = url.path.split(separator: "/")
        if url.scheme == "steam", ["run","rungameid","install"].contains(host),
           let raw = parts.first, let id = UInt32(raw), id > 0 { return id }
        if ["https","http"].contains(url.scheme?.lowercased() ?? ""),
           host == "store.steampowered.com", parts.count > 1, parts[0] == "app",
           let id = UInt32(parts[1]), id > 0 { return id }
        return nil
    }
}

enum GameState: Equatable {
    case available, installing, ready, missing
    var action: String {
        switch self {
        case .available: return "설치"
        case .installing: return "다운로드 보기"
        case .ready: return "플레이"
        case .missing: return "파일 찾기"
        }
    }
    var symbol: String {
        switch self {
        case .available: return "arrow.down.to.line"
        case .installing: return "arrow.down.circle"
        case .ready: return "play.fill"
        case .missing: return "folder"
        }
    }
}

struct Manifest {
    let game: Game
    let state: GameState
    init?(_ text: String, in library: URL) {
        func value(_ name: String) -> String? {
            let pattern = "(?im)^[ \\t]*\"" + name + "\"[ \\t]+\"([^\"\\r\\n]*)\""
            guard let span = text.range(of: pattern, options: .regularExpression) else { return nil }
            return text[span].split(separator: "\"", omittingEmptySubsequences: false).dropFirst(3).first.map(String.init)
        }
        guard let id = UInt32(value("appid") ?? ""), id > 0,
              let flags = UInt32(value("StateFlags") ?? ""),
              let folder = value("installdir"), !folder.isEmpty,
              !folder.contains("/"), folder != ".", folder != ".." else { return nil }
        game = Game(title: value("name") ?? "Steam \(id)", steam: id)
        let fm = FileManager.default
        let installed = library.appendingPathComponent("common").appendingPathComponent(folder)
        let transfer = library.appendingPathComponent("downloading/\(id)")
        if flags & 4 != 0 && fm.fileExists(atPath: installed.path) {
            state = .ready
        } else if flags & 0xFFFF00 != 0 || fm.fileExists(atPath: transfer.path) {
            state = .installing
        } else {
            state = .available
        }
    }

    static func scan(in library: URL) -> [Manifest] {
        let files = (try? FileManager.default.contentsOfDirectory(at: library, includingPropertiesForKeys: nil)) ?? []
        return files.compactMap { url in
            guard url.lastPathComponent.hasPrefix("appmanifest_"), url.pathExtension == "acf",
                  let text = try? String(contentsOf: url, encoding: .utf8),
                  let entry = Manifest(text, in: library), let id = entry.game.steam,
                  id != 228980, url.lastPathComponent == "appmanifest_\(id).acf" else { return nil }
            return entry
        }.sorted { $0.game.title.localizedStandardCompare($1.game.title) == .orderedAscending }
    }
}

struct Library: Codable, Equatable {
    var games = Game.featuredGames
    var hidden: Set<String> = []

    mutating func insert(_ game: Game) {
        hidden.remove(game.id)
        if let index = games.firstIndex(where: { $0.id == game.id }) { games[index] = game }
        else { games.append(game) }
    }
    mutating func remove(_ game: Game) {
        games.removeAll { $0.id == game.id }
        if game.steam != nil { hidden.insert(game.id) }
    }
    mutating func update(from installed: [Manifest]) -> [String:GameState] {
        var states = [String:GameState]()
        for record in installed {
            let game = record.game
            states[game.id] = record.state
            if !hidden.contains(game.id) && !games.contains(where: { $0.id == game.id }) { insert(game) }
        }
        for game in games {
            if let url = game.file {
                states[game.id] = FileManager.default.fileExists(atPath: url.path) ? .ready : .missing
            }
        }
        return states
    }
}
