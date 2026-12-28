import Foundation

@main
struct IntegrationChecks {
    static func main() async throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try fm.createDirectory(at:root,withIntermediateDirectories:true)
        defer { try? fm.removeItem(at:root) }
        let validURL = #"{"42":{"success":true,"data":{"header_image":"https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/42/header.jpg"}}}"#
        precondition(SteamBanner.remoteURL(Data(validURL.utf8),id:42) != nil)
        for bad in ["steamstatic.com.example.org","unsafe.net"] {
            precondition(SteamBanner.remoteURL(Data(validURL.replacingOccurrences(of:"steamstatic.com",with:bad).utf8),id:42) == nil)
        }
        precondition(!SteamBanner.valid(Data("missing".utf8)))
        let cache = root.appendingPathComponent("Banners")
        let local = SteamBanner(cache:cache)
        let fallback = SteamBanner(library:root.appendingPathComponent("Empty"),cache:cache)
        if CommandLine.arguments.contains("--live") {
            for id:UInt32 in [3241660,3527290,1259790] {
                let image = await local.load(id,offline:true)
                let offline = await fallback.load(id,offline:true)
                precondition(image != nil && image == offline)
                let wide = await local.hero(id)
                precondition(wide.map { SteamBanner.valid($0,wide:true) } == true)
                print("Steam library + offline cache",id,image!.count)
            }
            let remote = SteamBanner(library:root.appendingPathComponent("Empty"),cache:root.appendingPathComponent("network"))
            let online = await remote.load(3527290)
            precondition(online != nil)
            print("Steam Store API",online!.count)
        }
        let support = root.appendingPathComponent("Library/Application Support")
        let defaults = support.appendingPathComponent("protonish/plugin-defaults")
        try fm.createDirectory(at:defaults.deletingLastPathComponent(),withIntermediateDirectories:true)
        let engine = MetalEngine(home:root,module:URL(fileURLWithPath:"build/Full/GameBridge.app/Contents/Resources/Metal/winemetal.so"))
        precondition(!engine.enabled && !engine.supported)
        let subpath = "Highball/engines/\(MetalEngine.build)/renderers/dxmt/wine"
        let renderer = MacSteam.support.appendingPathComponent(subpath)
        if fm.fileExists(atPath:renderer.path) && fm.fileExists(atPath:engine.module!.path) {
            let original = support.appendingPathComponent(subpath)
            try fm.createDirectory(at:original.deletingLastPathComponent(),withIntermediateDirectories:true)
            try fm.copyItem(at:renderer,to:original)
            let prior = Data("windows NOTPROTON_OTHER\nmacos NOTPROTON_TEST\n".utf8)
            try prior.write(to:defaults)
            try engine.setEnabled(true)
            precondition(engine.enabled)
            try engine.setEnabled(false)
            precondition(!engine.enabled && (try? Data(contentsOf:defaults)) == prior)
            try fm.removeItem(at:defaults)
            try engine.setEnabled(true)
            precondition(engine.enabled)
            try engine.setEnabled(false)
            precondition(!fm.fileExists(atPath:defaults.path))
            let external = root.appendingPathComponent(".config/protonish/plugins/90-gamebridge-repo.conf")
            try prior.write(to:external)
            precondition((try? engine.setEnabled(true)) == nil)
            precondition((try? Data(contentsOf:external)) == prior)
            print("Metal install + restore + existing plugin preservation passed")
        }
    }
}
