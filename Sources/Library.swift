import Foundation
import Darwin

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
    private let folder: String
    private let flags: UInt32
    private(set) var state: GameState = .available
    // Compile just once, even when the client rewrites several manifests at once.
    private static let fields = try! NSRegularExpression(
        pattern: #"(?im)^[ \t]*"(appid|name|StateFlags|installdir)"[ \t]+"([^"\r\n]*)""#)
    init?(_ text: String, in library: URL) {
        var values = [String:String]()
        let source = text as NSString
        Self.fields.enumerateMatches(in:text, range:NSRange(location:0,length:source.length)) { match,_,stop in
            guard let match else { return }
            let key = source.substring(with:match.range(at:1)).lowercased()
            if values[key] == nil { values[key] = source.substring(with:match.range(at:2)) }
            if values.count == 4 { stop.pointee = true }
        }
        guard let id = UInt32(values["appid"] ?? ""), id > 0,
              let flags = UInt32(values["stateflags"] ?? ""),
              let folder = values["installdir"], !folder.isEmpty,
              !folder.contains("/"), folder != ".", folder != ".." else { return nil }
        game = Game(title: values["name"] ?? "Steam \(id)", steam: id)
        self.folder = folder
        self.flags = flags
        refreshState(in:library)
    }
    fileprivate mutating func refreshState(in library:URL) {
        guard let id = game.steam else { return }
        let fm = FileManager.default
        let installed = library.appendingPathComponent("common",isDirectory:true).appendingPathComponent(folder,isDirectory:true)
        if flags & 4 != 0 && fm.fileExists(atPath: installed.path) {
            state = .ready
        } else if flags & 0xFFFF00 != 0 || fm.fileExists(atPath: library.appendingPathComponent("downloading/\(id)",isDirectory:true).path) {
            state = .installing
        } else {
            state = .available
        }
    }

    static func scan(in library: URL) -> [Manifest] {
        var index = ManifestIndex()
        return index.scan(in:library)
    }
}

/// Keep metadata in memory for a single library. Recheck installation paths on
/// every scan because a download can start before Steam updates its manifest.
struct ManifestIndex {
    private struct Revision: Equatable {
        let inode: UInt64
        let size: Int64
        let modified: Int
        let nanos: Int
        let changed: Int
        let changeNanos: Int

        init?(_ url: URL) {
            var entry = stat()
            guard lstat(url.path, &entry) == 0,
                  entry.st_mode & S_IFMT == S_IFREG else { return nil }
            inode = entry.st_ino
            size = entry.st_size
            modified = entry.st_mtimespec.tv_sec
            nanos = entry.st_mtimespec.tv_nsec
            changed = entry.st_ctimespec.tv_sec
            changeNanos = entry.st_ctimespec.tv_nsec
        }
    }
    private struct Entry {
        let revision: Revision
        let manifest: Manifest
    }
    private var cache: [URL:Entry] = [:]
    private var order = [URL]()
    private(set) var reads = 0

    mutating func scan(in library: URL) -> [Manifest] {
        let fm = FileManager.default
        let names = (try? fm.contentsOfDirectory(atPath:library.path)) ?? []
        var next = [URL:Entry]()
        next.reserveCapacity(cache.count)
        reads = 0
        for name in names where name.hasPrefix("appmanifest_") && name.hasSuffix(".acf") {
            let url = library.appendingPathComponent(name,isDirectory:false)
            guard let revision = Revision(url) else { continue }
            if let old = cache[url], old.revision == revision {
                var entry = old.manifest
                entry.refreshState(in:library)
                next[url] = Entry(revision:revision,manifest:entry)
            } else {
                reads += 1
                guard let text = try? String(contentsOf:url,encoding:.utf8),
                      let entry = Manifest(text,in:library), let id = entry.game.steam,
                      name == "appmanifest_\(id).acf" else { continue }
                next[url] = Entry(revision:revision,manifest:entry)
            }
        }
        if reads != 0 || next.count != cache.count {
            order = next.filter { $0.value.manifest.game.steam != 228980 }
                .sorted { $0.value.manifest.game.title.localizedStandardCompare($1.value.manifest.game.title) == .orderedAscending }
                .map(\.key)
        }
        cache = next
        return order.compactMap { next[$0]?.manifest }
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
        var known = Set(games.map(\.id))
        for record in installed {
            let game = record.game
            states[game.id] = record.state
            if !hidden.contains(game.id) && known.insert(game.id).inserted { games.append(game) }
        }
        for game in games {
            if let url = game.file {
                states[game.id] = FileManager.default.fileExists(atPath: url.path) ? .ready : .missing
            }
        }
        return states
    }
}
