import Foundation

/// Installer and launcher share a destination, even when the user has a system-wide copy.
enum AppLocation {
    static let id = "local.gamebridge.launcher"
    static let request = Notification.Name(id + ".showLibrary")
    static let ready = Notification.Name(id + ".libraryVisible")
    static var user:URL { FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Applications/GameBridge.app") }
    static let system = URL(fileURLWithPath:"/Applications/GameBridge.app")
    static func metadata(_ url:URL) -> (build:Int,version:String)? {
        // Bundle(url:) caches stale versions across an in-place update.
        guard let data = try? Data(contentsOf:url.appendingPathComponent("Contents/Info.plist")),
              let info = try? PropertyListSerialization.propertyList(from:data,format:nil) as? [String:Any],
              info["CFBundleIdentifier"] as? String == id,
              let text = info["CFBundleVersion"] as? String, let build = Int(text), build > 0,
              let version = info["CFBundleShortVersionString"] as? String else { return nil }
        return (build,version)
    }
    static func destination(home:URL = user, shared:URL = system) -> URL {
        if FileManager.default.fileExists(atPath:home.path) { return home }
        return metadata(shared) == nil ? home : shared
    }
    static func isInstalled(_ url:URL) -> Bool {
        let resolved = url.resolvingSymlinksInPath().standardizedFileURL.path
        return [user,system].contains { $0.resolvingSymlinksInPath().standardizedFileURL.path == resolved }
    }
}
