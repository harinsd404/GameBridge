import Foundation

struct Runtime {
    static let root = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/GameBridge")
    static let prefix = root.appendingPathComponent("Windows")
    static let drive = prefix.appendingPathComponent("drive_c")
    static let steam = drive.appendingPathComponent("Program Files (x86)/Steam")
    static let apps = steam.appendingPathComponent("steamapps")
    static let engine = root.appendingPathComponent("Engine")
    static let wine = engine.appendingPathComponent("v10/wswine.bundle/bin/wine")
    static let logs = root.appendingPathComponent("Logs")
    static let store = root.appendingPathComponent("Library.json")
    static let probe = drive.appendingPathComponent("GameBridge/GraphicsTest.exe")
    static var installed: Bool { FileManager.default.isExecutableFile(atPath: wine.path) }
    static var steamInstalled: Bool { FileManager.default.fileExists(atPath: steam.appendingPathComponent("steam.exe").path) }
    static var env: [String: String] {
        let dir = engine.path
        let gst = dir + "/Frameworks/GStreamer.framework/Versions/1.0"
        let modules = dir + "/v10/wswine.bundle/lib/wine/x86_64-unix"
        var result = ProcessInfo.processInfo.environment
        let extra = [
            "WINEPREFIX":prefix.path, "WINEMSYNC":"1", "LANG":"ko_KR.UTF-8", "LC_ALL":"ko_KR.UTF-8",
            "WINEDEBUG":"-all", "MVK_CONFIG_LOG_LEVEL":"1", "WINEDLLOVERRIDES":"winemenubuilder.exe=d",
            "DYLD_LIBRARY_PATH":"\(dir)/Frameworks:\(gst)/lib:\(modules)",
            "GST_PLUGIN_SYSTEM_PATH_1_0":"\(gst)/lib/gstreamer-1.0",
            "GST_PLUGIN_SCANNER":"\(gst)/libexec/gstreamer-1.0/gst-plugin-scanner",
            "GST_REGISTRY":root.appendingPathComponent("gst-cache.bin").path,
            "WINEDLLPATH_DXMT":dir + "/SharedSupport/renderer/dxmt/wine",
            "WINEDLLPATH_D9VK":dir + "/SharedSupport/renderer/d9vk/wine",
            "VK_DRIVER_FILES":dir + "/Resources/vulkan/icd.d/MoltenVK_icd.json",
            "PATH":wine.deletingLastPathComponent().path + ":/usr/bin:/bin:/usr/sbin:/sbin"
        ]
        result.merge(extra) { _,new in new }
        return result
    }

    struct Command {
        let args: [String]
        let cwd: URL
        init(_ args: [String], at cwd: URL = drive) { self.args = args; self.cwd = cwd }
        static func client(_ extra: [String] = ["--","steam://open/main"]) -> Command {
            Command([steam.appendingPathComponent("steam.exe").path, "-language","koreana","-cef-disable-gpu"] + extra, at: steam)
        }
        static func launch(_ game: Game, _ state: GameState) -> Command? {
            guard state != .missing else { return nil }
            if let id = game.steam {
                switch state {
                case .available: return .client(["--","steam://install/\(id)"])
                case .installing: return .client(["--","steam://open/downloads"])
                case .ready: return .client(["-applaunch",String(id)] + (game.featured ? ["-force-d3d11"] : []))
                case .missing: return nil
                }
            } else if let file = game.file, file.isFileURL {
                let cwd = file.deletingLastPathComponent()
                if game.isMSI {
                    return Command(["msiexec", "/i", "Z:" + file.path.replacingOccurrences(of: "/", with: "\\")], at: cwd)
                }
                if file.pathExtension.lowercased() == "exe" { return Command([file.path], at: cwd) }
            }
            return nil
        }

        @discardableResult func start(finished: @escaping (Int32) -> Void) throws -> Process {
            let fm = FileManager.default
            try fm.createDirectory(at: logs, withIntermediateDirectories: true)
            let path = logs.appendingPathComponent("GameBridge.log")
            if !fm.fileExists(atPath: path.path) { fm.createFile(atPath: path.path, contents: nil) }
            let out = try FileHandle(forWritingTo: path)
            if try out.seekToEnd() > 4_000_000 { try out.truncate(atOffset: 0) }
            try out.write(contentsOf: Data("\n[\(Date())] \(URL(fileURLWithPath: args[0]).lastPathComponent)\n".utf8))
            let proc = Process()
            proc.executableURL = wine
            proc.environment = env
            proc.currentDirectoryURL = cwd
            proc.arguments = args
            proc.standardInput = FileHandle.nullDevice
            proc.standardOutput = out
            proc.standardError = out
            proc.terminationHandler = { p in
                try? out.close()
                finished(p.terminationStatus)
            }
            try proc.run()
            return proc
        }
    }
}
