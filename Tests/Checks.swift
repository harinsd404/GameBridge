import Foundation
@main
struct Checks {
    static func main() throws {
        let fm = FileManager.default
        let temp = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try fm.createDirectory(at: temp.appendingPathComponent("common/PEAK"), withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: temp) }
        let fixture = """
        "AppState"
        {
            "appid"  "3527290"
            "name"   "PEAK"
            "StateFlags"  "4"
            "installdir"  "PEAK"
        }
        """
        try fixture.write(to: temp.appendingPathComponent("appmanifest_3527290.acf"), atomically: true, encoding: .utf8)
        precondition(MacSteam.state(for:3527290, in:temp) == .ready)
        precondition(MacSteam.state(for:3241660, in:temp) == .available)
        precondition(!MacSteam.hasRunner(at:temp))
        precondition(RepoStart.phase(player:"",runner:"") == "Steam 연결 중")
        precondition(RepoStart.phase(player:"",runner:"=== building the prefix") == "첫 실행 환경 준비 중")
        precondition(RepoStart.phase(player:"Direct3D:",runner:"") == "그래픽 준비 중")
        precondition(RepoStart.phase(player:"Steam - App ID",runner:"") == "메뉴 불러오는 중")
        precondition(RepoStart.phase(player:"Switch to UI Inputs",runner:"") == nil)
        precondition(RepoStart.phase(player:"",runner:"=== game exited status=0") == nil)
        let scan = Manifest.scan(in: temp)
        precondition(scan.count == 1 && scan[0].state == .ready && scan[0].game.title == "PEAK")
        precondition(Manifest(fixture.replacingOccurrences(of: "\"4\"", with: "\"1026\""), in: temp)?.state == .installing)
        precondition(Manifest(fixture.replacingOccurrences(of: "\"4\"", with: "\"2\""), in: temp)?.state == .available)
        precondition(Game.appID("https://store.steampowered.com/app/3527290/PEAK/?l=koreana") == 3527290)
        precondition(Game.appID("steam://install/3241660") == 3241660)
        precondition(Game.appID("123 -bad") == nil && Game.appID("0") == nil)
        var lib = Library()
        for item in lib.games {
            let id = item.steam!
            precondition(MacSteam.Request.action(for:id, state:.ready).address.absoluteString == "steam://run/\(id)")
            precondition(MacSteam.Request.action(for:id, state:.available).address.absoluteString == "steam://install/\(id)")
            precondition(MacSteam.Request.action(for:id, state:.installing) == .downloads)
            precondition(Runtime.Command.launch(item, .available)?.args.last == "steam://install/\(id)")
            precondition(Runtime.Command.launch(item, .ready)!.args.suffix(3) == ["-applaunch", String(id), "-force-d3d11"])
            precondition(Runtime.Command.launch(item, .installing)?.args.last == "steam://open/downloads")
        }
        lib.remove(scan[0].game)
        _ = lib.update(from:scan)
        precondition(lib.games.count == 1)
        lib.insert(scan[0].game)
        precondition(lib.update(from:scan)[scan[0].game.id] == .ready)
        let data = try JSONEncoder().encode(lib)
        let copy = try JSONDecoder().decode(Library.self, from:data)
        precondition(copy == lib)
        let msi = Game(title: "한글", file:URL(fileURLWithPath:"/tmp/한 글/setup.msi"))
        precondition(Runtime.Command.launch(msi,.ready)!.args == ["msiexec","/i","Z:\\tmp\\한 글\\setup.msi"])
        guard fm.fileExists(atPath:Runtime.probe.path) else {
            print("Launch states, library, Steam and MSI passed. Optional Wine test not installed.")
            return
        }
        let exe = Game(title: "Graphics", file: Runtime.probe)
        let proc = try Runtime.Command.launch(exe, .ready)!.start { _ in }
        proc.waitUntilExit()
        precondition(proc.terminationStatus == 0)
        print("Library, Steam routing, MSI and live Direct3D EXE passed")
    }
}
