import Foundation
import Security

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
    // A downloaded app may run from a read-only AppTranslocation mount. Match
    // the sealed build in Applications, including its resources, even then.
    private static func verifiedHash(_ url:URL) -> Data? {
        var code:SecStaticCode?
        var info:CFDictionary?
        let strict = SecCSFlags(rawValue:kSecCSStrictValidate | kSecCSCheckNestedCode)
        guard metadata(url) != nil,
              SecStaticCodeCreateWithPath(url as CFURL, [], &code) == errSecSuccess, let code,
              SecStaticCodeCheckValidity(code, strict, nil) == errSecSuccess,
              SecCodeCopySigningInformation(code, [], &info) == errSecSuccess,
              let fields = info as? [String:Any] else { return nil }
        return fields[kSecCodeInfoUnique as String] as? Data
    }

    static func installedCopy(of source:URL, home:URL = user, shared:URL = system) -> URL? {
        // URL resource values can remain cached after an in-place replacement.
        let candidates = [home,shared].filter {
            (try? FileManager.default.attributesOfItem(atPath:$0.path)[.type] as? FileAttributeType) == .typeDirectory
        }
        let path = source.resolvingSymlinksInPath().standardizedFileURL.path
        if let direct = candidates.first(where:{ $0.resolvingSymlinksInPath().standardizedFileURL.path == path }) {
            return verifiedHash(direct) == nil ? nil : direct
        }
        guard !candidates.isEmpty, let hash = verifiedHash(source) else { return nil }
        return candidates.first { verifiedHash($0) == hash }
    }

    enum LocationError:LocalizedError {
        case invalid, conflict
        var errorDescription:String? {
            switch self {
            case .invalid: return "GameBridge의 서명이나 설치 파일을 확인할 수 없어요. 최신 DMG를 다시 받아 주세요."
            case .conflict: return "응용 프로그램 폴더에 다른 버전이나 같은 이름의 앱이 있어요. 기존 앱은 그대로 두었어요. GameBridge를 종료하고 최신 DMG에서 업데이트해 주세요."
            }
        }
    }

    // Setup can recover a missing copy, but only the DMG installer may
    // replace an existing app. Stage beside the destination before moving.
    static func prepareForSetup(from source:URL, home:URL = user, shared:URL = system) throws -> URL {
        if let installed = installedCopy(of:source,home:home,shared:shared) { return installed }
        guard let hash = verifiedHash(source) else { throw LocationError.invalid }
        let fm = FileManager.default
        guard !fm.fileExists(atPath:home.path), (try? fm.destinationOfSymbolicLink(atPath:home.path)) == nil,
              metadata(shared) == nil else { throw LocationError.conflict }
        let parent = home.deletingLastPathComponent()
        try fm.createDirectory(at:parent,withIntermediateDirectories:true)
        let stage = parent.appendingPathComponent(".GameBridge-" + UUID().uuidString)
        try fm.createDirectory(at:stage,withIntermediateDirectories:false,attributes:[.posixPermissions:0o700])
        defer { try? fm.removeItem(at:stage) }
        let copy = stage.appendingPathComponent("GameBridge.app")
        try fm.copyItem(at:source,to:copy)
        guard verifiedHash(copy) == hash else { throw LocationError.invalid }
        try fm.moveItem(at:copy,to:home)
        return home
    }
}
