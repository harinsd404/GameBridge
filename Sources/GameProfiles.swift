import AppKit
import CryptoKit

struct GameProfile: Codable, Equatable {
    enum Mode:String, Codable, CaseIterable {
        case auto = "자동", battery = "절전", balanced = "균형", fast = "고성능", inherit = "전역 설정"
    }
    var mode:Mode = .auto
    var meter = false
    func limit(renderer:String, refresh:Int, lowPower:Bool, global:Int) -> Int? {
        switch mode {
        case .inherit: return nil
        case .balanced: return 60
        case .battery: return 30
        case .fast: return 120
        case .auto:
            // Honour a lower global cap, Low Power Mode and the display ceiling.
            let target = lowPower || renderer == "dxvk" || refresh < 90 ? 60 : 120
            return min(target,global > 0 ? global : target)
        }
    }
}

struct ProfileStore {
    let home:URL
    let configRoot:URL
    init(home:URL = FileManager.default.homeDirectoryForCurrentUser, config:URL? = nil) {
        self.home = home
        self.configRoot = config ?? home.appendingPathComponent(".config")
    }
    static var live: ProfileStore {
        let path = ProcessInfo.processInfo.environment["XDG_CONFIG_HOME"] ?? ""
        return ProfileStore(config:path.hasPrefix("/") ? URL(fileURLWithPath:path) : nil)
    }
    var defaults:URL { home.appendingPathComponent("Library/Application Support/protonish/plugin-defaults") }
    func file(_ id:UInt32) -> URL {
        configRoot.appendingPathComponent("protonish/plugins/81-gamebridge-\(id).conf")
    }
    static func renderers(_ url: URL) -> [UInt32:String] {
        guard let data = try? Data(contentsOf:url), data.count < 10_000_000,
              let obj = try? JSONSerialization.jsonObject(with:data) as? [String:Any],
              let games = obj["games"] as? [[String:Any]] else { return [:] }
        var table = [UInt32:String]()
        for item in games {
            guard let id = item["steam_appid"].flatMap({ UInt32(String(describing:$0)) }),
                  let name = item["renderer"] as? String, ["dxmt","dxvk","d3dmetal","wined3d"].contains(name) else { continue }
            table[id] = name
        }
        return table
    }
    private func read(_ url:URL) throws -> String? {
        do {
            let info = try FileManager.default.attributesOfItem(atPath:url.path)
            guard info[.type] as? FileAttributeType == .typeRegular, (info[.size] as? NSNumber)?.intValue ?? Int.max < 65536 else {
                throw CocoaError(.fileReadNoPermission)
            }
            return try String(contentsOf:url,encoding:.utf8)
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile || error.code == .fileNoSuchFile { return nil }
    }
    private func marked(_ body:String) -> String {
        let hash = SHA256.hash(data:Data(body.utf8)).map{ String(format:"%02x",$0) }.joined()
        return "# GameBridge 2.2 \(hash)\n" + body
    }
    // Only game-specific Proton-ish settings. Do not touch Steam launch options,
    // shared defaults, third-party descriptors or game files.
    func apply(id:UInt32,cap:Int?,meter:Bool,dxmt:Bool) throws {
        guard id > 0, id != 228980, cap == nil || [30,60,120].contains(cap) else { throw CocoaError(.fileWriteUnknown) }
        let fm = FileManager.default, path = file(id)
        let feature = "NOTPROTON_GAMEBRIDGE_TITLE_\(id)"
        let key = "windows " + feature
        let old = try read(path)
        let initial = try read(defaults)
        if let old {
            let payload = String(old.drop(while:{$0 != "\n"}).dropFirst())
            guard payload.hasPrefix("[\(feature)]\n"), marked(payload) == old else { throw CocoaError(.fileWriteFileExists) }
        }
        var lines = (initial ?? "").components(separatedBy:"\n").filter { $0 != key }
        var next:String?
        if cap != nil || meter {
            var body = "[\(feature)]\nlabel = GameBridge \(id)\napps = \(id)\ntools = protonish-highball-\(MetalEngine.build)\n"
            if let cap {
                body += "env = DXMT_CONFIG=d3d11.preferredMaxFrameRate=\(cap)\nenv = DXVK_FRAME_RATE=\(cap)\n"
            }
            if meter {
                body += "env = MTL_HUD_ENABLED=1\n"
                if dxmt {
                    body += "graphics_backends = auto dxmt\n"
                    body += "env = GAMEBRIDGE_METER_ID=\(id)\n"
                    body += "env = WINEDLLPATH_PREPEND=~/Library/Application Support/GameBridge/Meter-r29/wine\n"
                }
            }
            next = marked(body)
            lines.insert(key,at:0)
        }
        let changes = lines.joined(separator:"\n")
        guard old != next || changes != (initial ?? "") else { return }
        if next != nil { try fm.createDirectory(at:path.deletingLastPathComponent(),withIntermediateDirectories:true) }
        guard try read(path) == old, try read(defaults) == initial else { throw CocoaError(.fileWriteFileExists) }
        if let next, old != next { try Data(next.utf8).write(to:path,options:old == nil ? .withoutOverwriting : .atomic) }
        do {
            if changes != (initial ?? "") {
                if changes.isEmpty { try fm.removeItem(at:defaults) }
                else { try Data(changes.utf8).write(to:defaults,options:initial == nil ? .withoutOverwriting : .atomic) }
            }
        } catch {
            if old == nil, next != nil, (try? read(path)) == next { try? fm.removeItem(at:path) }
            throw error
        }
        if old != nil && next == nil { try fm.removeItem(at:path) }
    }
}

@MainActor final class GameProfiles:ObservableObject {
    private let key = "GameBridge.profiles.v1"
    @Published private(set) var entries = [String:GameProfile]()
    @Published private(set) var renderers = [UInt32:String]()
    init() {
        if let data = UserDefaults.standard.data(forKey:key),
           let prior = try? JSONDecoder().decode([String:GameProfile].self,from:data) { entries = prior }
        reload()
    }
    func reload() {
        let url = MacSteam.environment.appendingPathComponent("highball-db.json")
        Task {
            renderers = await Task.detached { ProfileStore.renderers(url) }.value
        }
    }
    func value(_ id:UInt32) -> GameProfile { entries[String(id)] ?? GameProfile() }
    func remove(_ id:UInt32) throws {
        try ProfileStore.live.apply(id:id,cap:nil,meter:false,dxmt:false)
        entries[String(id)] = nil
        UserDefaults.standard.set(try JSONEncoder().encode(entries),forKey:key)
    }
    func cap(_ p:GameProfile, id:UInt32, global:Int) -> Int? {
        p.limit(renderer:renderers[id] ?? "", refresh:NSScreen.main?.maximumFramesPerSecond ?? 60,
                lowPower:ProcessInfo.processInfo.isLowPowerModeEnabled,global:global)
    }
    var supported: Bool {
        let tool = try? String(contentsOf:MacSteam.environment.appendingPathComponent("default-tool"),encoding:.utf8)
        return tool?.trimmingCharacters(in:.whitespacesAndNewlines) == "protonish-highball-" + MetalEngine.build
    }
    func apply(_ p:GameProfile, id:UInt32, global:Int, experimental:Bool) throws {
        let useDXMT = p.meter && (renderers[id] == "dxmt" || renderers[id] == nil) && !(id == 3241660 && experimental)
        if useDXMT {
            try FileManager.default.createDirectory(at:FrameSample.directory,withIntermediateDirectories:true)
            try MetalEngine(meter:true).stageMeter()
        }
        try ProfileStore.live.apply(id:id,cap:cap(p,id:id,global:global),meter:p.meter,dxmt:useDXMT)
        if entries[String(id)] != p {
            entries[String(id)] = p
            UserDefaults.standard.set(try JSONEncoder().encode(entries),forKey:key)
        }
    }
}
