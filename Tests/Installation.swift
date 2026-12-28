import Foundation

/// Use the actual signed launcher on the read-only disk image as the running
/// copy. The install targets must all live inside the disposable test folder.
@main struct InstallationChecks {
    static func main() throws {
        let fm = FileManager.default
        let source = URL(fileURLWithPath:CommandLine.arguments[1])
        let root = fm.temporaryDirectory.appendingPathComponent("GBLocations-\(UUID().uuidString)")
        try fm.createDirectory(at:root,withIntermediateDirectories:true)
        defer { try? fm.removeItem(at:root) }
        let user = root.appendingPathComponent("Test User/Applications/GameBridge.app")
        let shared = root.appendingPathComponent("Applications/GameBridge.app")
        func installed(_ app:URL) -> String? {
            AppLocation.installedCopy(of:app,home:user,shared:shared)?.path
        }
        func prepare(_ app:URL) throws -> URL {
            try AppLocation.prepareForSetup(from:app,home:user,shared:shared)
        }
        precondition(installed(source) == nil)
        let app = try prepare(source)
        precondition(app.path == user.path && installed(app) == user.path && installed(source) == user.path)
        let script = app.appendingPathComponent("Contents/Resources/desktop.zsh")
        precondition(fm.isReadableFile(atPath:script.path))
        let alias = root.appendingPathComponent("Desktop shortcut.app")
        try fm.createSymbolicLink(at:alias,withDestinationURL:app)
        precondition(installed(alias) == user.path)
        let relocated = root.appendingPathComponent("AppTranslocation/123/d/GameBridge.app")
        try fm.createDirectory(at:relocated.deletingLastPathComponent(),withIntermediateDirectories:true)
        try fm.copyItem(at:source,to:relocated)
        let recovered = try prepare(relocated)
        precondition(recovered.path == user.path)
        print("Missing app, installed app, shortcut, read-only and relocated launch checks passed")

        try fm.createDirectory(at:shared.deletingLastPathComponent(),withIntermediateDirectories:true)
        try fm.moveItem(at:user,to:shared)
        precondition(installed(relocated) == shared.path)
        try fm.createDirectory(at:user,withIntermediateDirectories:false)
        let marker = user.appendingPathComponent("preserve")
        try Data("preserve".utf8).write(to:marker)
        precondition(installed(relocated) == shared.path)
        try fm.removeItem(at:shared)
        precondition((try? prepare(relocated)) == nil && fm.fileExists(atPath:marker.path))
        try fm.removeItem(at:user)
        try fm.createSymbolicLink(at:user,withDestinationURL:relocated)
        precondition((try? prepare(source)) == nil)
        try fm.removeItem(at:user)
        try fm.copyItem(at:source,to:user)
        let altered = Data("changed script".utf8)
        try altered.write(to:script,options:.atomic)
        precondition(installed(source) == nil && (try? prepare(source)) == nil)
        precondition((try? Data(contentsOf:script)) == altered)
        // An ad-hoc re-sign makes the modified app valid on its own, but it
        // must still be rejected even with unchanged version and bundle ID.
        let sign = Process()
        sign.executableURL = URL(fileURLWithPath:"/usr/bin/codesign")
        sign.arguments = ["--force","--sign","-",user.path]
        try sign.run()
        sign.waitUntilExit()
        precondition(sign.terminationStatus == 0 && installed(user) == user.path)
        precondition(installed(relocated) == nil && (try? prepare(relocated)) == nil)
        precondition((try? Data(contentsOf:script)) == altered)
        print("Shared installation, conflict, symlink, damaged and differently signed build checks passed")
    }
}
