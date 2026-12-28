import Foundation

@main
struct Features {
    /// The fixture substitutes only the external services. Exercise the same
    /// Swift session, signed bundle and --install script as the setup button.
    @MainActor static func firstRun() async throws {
        guard let home = ProcessInfo.processInfo.environment["GB_FIXTURE_HOME"],
              home == FileManager.default.homeDirectoryForCurrentUser.path,
              Bundle.main.bundleURL.pathComponents.contains("AppTranslocation") else { exit(1) }
        let session = SetupSession()
        session.start()
        for _ in 0..<200 where session.state == .working { try await Task.sleep(for:.milliseconds(50)) }
        guard session.step == 2, session.state == .waiting("Steam fixture"),
              AppLocation.installedCopy(of:Bundle.main.bundleURL)?.path == AppLocation.user.path else {
            print("First-run check failed",session.step,session.state,session.detail)
            exit(1)
        }
        session.proceed()
        for _ in 0..<200 where session.state == .working { try await Task.sleep(for:.milliseconds(50)) }
        guard session.step == 5, session.state == .done else {
            print("Setup handoff failed",session.step,session.state,session.detail)
            exit(1)
        }
        print("First-run setup from temporary path reached Steam, resumed and completed all five fixture steps")
    }

    static func main() async throws {
        if CommandLine.arguments.dropFirst().first == "--first-run" { try await firstRun(); return }
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("GameBridge-\(UUID().uuidString)")
        try fm.createDirectory(at:root,withIntermediateDirectories:true)
        defer { try? fm.removeItem(at:root) }

        var history = TransferHistory()
        let id = "steam-42"
        func reading(_ t:Double, _ received:Int, _ staged:Int=0, flags:Int=1048580) -> SteamTransfer? {
            let copy = """
            "appid" "42"
            "name" "Demo"
            "StateFlags" "\(flags)"
            "installdir" "demo"
            "BytesToDownload" "1000"
            "BytesDownloaded" "\(received)"
            "BytesToStage" "2000"
            "BytesStaged" "\(staged)"
            """
            let item = Manifest(copy,in:root)!
            return history.update([item],now:t)[id]
        }
        try fm.createDirectory(at:root.appendingPathComponent("common/demo"),withIntermediateDirectories:true)
        let first = reading(0,100)
        precondition(first?.phase == .network && first?.fraction == 0.1 && first?.remaining == nil)
        let second = reading(2,300)
        precondition(second?.remaining == 7 && second?.speed == 100)
        precondition(reading(7,300)?.speed == 100)
        precondition(reading(11,300)?.speed == nil)
        precondition(reading(12,0)?.speed == nil)
        let disk = reading(14,1000,1000)
        precondition(disk?.phase == .staging && disk?.fraction == 0.5 && disk?.speed == nil)
        precondition(reading(15,1000,1500)?.remaining == 1)
        precondition(reading(16,1000,2000)?.phase == .finishing)
        precondition(reading(17,1000,2000,flags:4) == nil)
        precondition(reading(18,10)?.speed == nil)
        precondition(SteamTransfer([:]).fraction == nil)
        print("Download, pause, restart, staging, install and update checks passed")

        let store = ProfileStore(home:root)
        let custom = Data("windows NOTPROTON_OTHER\nmacos USER\n".utf8)
        try fm.createDirectory(at:store.defaults.deletingLastPathComponent(),withIntermediateDirectories:true)
        try custom.write(to:store.defaults)
        let mode = GameProfile()
        precondition(mode.limit(renderer:"dxmt",refresh:120,lowPower:false,global:120) == 120)
        precondition(mode.limit(renderer:"dxvk",refresh:120,lowPower:false,global:120) == 60)
        precondition(mode.limit(renderer:"dxmt",refresh:120,lowPower:true,global:120) == 60)
        precondition(mode.limit(renderer:"dxmt",refresh:60,lowPower:false,global:120) == 60)
        precondition(mode.limit(renderer:"dxmt",refresh:120,lowPower:false,global:60) == 60)
        precondition(GameProfile(mode:.inherit).limit(renderer:"",refresh:120,lowPower:true,global:120) == nil)
        let table = root.appendingPathComponent("db.json")
        try Data(#"{"games":[{"steam_appid":42,"renderer":"dxvk"},{"steam_appid":"43","renderer":"dxmt"}]}"#.utf8).write(to:table)
        precondition(ProfileStore.renderers(table) == [42:"dxvk",43:"dxmt"])
        try store.apply(id:42,cap:60,meter:true,dxmt:false)
        try store.apply(id:43,cap:120,meter:true,dxmt:true)
        let a = try String(contentsOf:store.file(42),encoding:.utf8)
        let b = try String(contentsOf:store.file(43),encoding:.utf8)
        precondition(a.contains("DXVK_FRAME_RATE=60") && !a.contains("WINEDLLPATH"))
        precondition(b.contains("GAMEBRIDGE_METER_ID=43") && b.contains("graphics_backends = auto dxmt"))
        try store.apply(id:42,cap:nil,meter:false,dxmt:false)
        precondition(!fm.fileExists(atPath:store.file(42).path))
        precondition((try? String(contentsOf:store.file(43),encoding:.utf8)) == b)
        try store.apply(id:43,cap:nil,meter:false,dxmt:false)
        precondition((try? Data(contentsOf:store.defaults)) == custom)
        try custom.write(to:store.file(42))
        precondition((try? store.apply(id:42,cap:60,meter:false,dxmt:false)) == nil)
        precondition((try? Data(contentsOf:store.file(42))) == custom)
        try fm.createSymbolicLink(at:store.file(43),withDestinationURL:store.file(42))
        precondition((try? store.apply(id:43,cap:60,meter:false,dxmt:false)) == nil)
        precondition((try? store.apply(id:44,cap:45,meter:false,dxmt:false)) == nil)
        print("Auto profiles, per-game isolation and user settings preservation passed")

        let sample = root.appendingPathComponent("42.txt")
        try Data("77 16667 21000\n".utf8).write(to:sample)
        let frame = FrameSample.latest(42,at:root,now:Date().addingTimeInterval(1))!
        precondition(abs(frame.fps-60) < 0.01 && frame.p95 == 21)
        precondition(FrameSample.latest(42,at:root,now:Date().addingTimeInterval(5)) == nil)
        try Data("77 0 21000\n".utf8).write(to:sample)
        precondition(FrameSample.latest(42,at:root) == nil)
        let hw = HardwareSampler()
        _ = await hw.read([])
        try await Task.sleep(for:.milliseconds(500))
        let result = await hw.read([])
        print("Frame time and stale sample checks passed, hardware metrics available",result.cpu != nil,result.ram != nil,result.gpu != nil)
        func check(_ tag:String, _ feed:Bool=true, _ beta:Bool=false) -> PublicRelease.Availability {
            PublicRelease(tag_name:tag,draft:false,prerelease:beta,assets:feed ? [.init(name:"appcast.xml")] : []).compare(with:"2.2.0")
        }
        precondition(check("v2.10.0") == .signedFeed && check("2.2.0") == .current && check("v1.2.0") == .current)
        precondition(check("v2.2.1",false) == .unavailable && check("3.0.1",true,true) == .unavailable)
        precondition(check("v2.x.1") == .unavailable && check("2.3.0-rc") == .unavailable)
        print("GitHub stable version ordering and feed checks passed")
    }
}
