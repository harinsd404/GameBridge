import Foundation
import ImageIO

/// Cache only public banner images. Never load the Steam client's cookies or account.
actor SteamBanner {
    static let shared = SteamBanner()
    private let library: URL
    private let cache: URL
    private let session: URLSession
    private var requests = [UInt32:Task<Data?,Never>]()

    init(library:URL = MacSteam.support.appendingPathComponent("Steam/appcache/librarycache"),
         cache:URL = MacSteam.support.deletingLastPathComponent().appendingPathComponent("Caches/local.gamebridge.launcher/Banners")) {
        self.library = library
        self.cache = cache
        let config = URLSessionConfiguration.ephemeral
        config.httpShouldSetCookies = false
        config.httpCookieStorage = nil
        config.httpMaximumConnectionsPerHost = 3
        config.timeoutIntervalForRequest = 8
        config.timeoutIntervalForResource = 12
        session = URLSession(configuration:config)
    }
    static func valid(_ data:Data, wide:Bool = false) -> Bool {
        guard data.count < 4_000_000,
              let image = CGImageSourceCreateWithData(data as CFData,nil),
              let props = CGImageSourceCopyPropertiesAtIndex(image,0,nil) as? [CFString:Any],
              let width = props[kCGImagePropertyPixelWidth] as? Int,
              let height = props[kCGImagePropertyPixelHeight] as? Int,
              (300...3000).contains(width), (120...1500).contains(height),
              (wide ? 2.4...4.4 : 1.85...2.4).contains(Double(width)/Double(height)) else { return false }
        return CGImageSourceGetStatus(image) == .statusComplete
    }
    private func file(_ url:URL,wide:Bool = false) -> Data? {
        guard let info = try? url.resourceValues(forKeys:[.fileSizeKey,.isRegularFileKey,.isSymbolicLinkKey]),
              info.isRegularFile == true, info.isSymbolicLink != true, (info.fileSize ?? Int.max) < 4_000_000,
              let bytes = try? Data(contentsOf:url), Self.valid(bytes,wide:wide) else { return nil }
        return bytes
    }
    func hero(_ id:UInt32) async -> Data? {
        if let wide = local(id,wide:true) { return wide }
        return await load(id)
    }
    private func local(_ id: UInt32,wide:Bool = false) -> Data? {
        let dir = library.appendingPathComponent(String(id),isDirectory:true)
        let fm = FileManager.default
        let names = wide ? ["library_hero_koreana.jpg","library_hero.jpg"] : ["library_header_koreana.jpg","header_koreana.jpg","library_header.jpg","header.jpg"]
        let folders = (try? fm.contentsOfDirectory(at:dir,includingPropertiesForKeys:[.contentModificationDateKey,.isDirectoryKey,.isSymbolicLinkKey])) ?? []
        let subfolders = folders.compactMap { url -> (URL,Date)? in
            guard let info = try? url.resourceValues(forKeys:[.contentModificationDateKey,.isDirectoryKey,.isSymbolicLinkKey]),
                  info.isDirectory == true, info.isSymbolicLink != true else { return nil }
            return (url,info.contentModificationDate ?? .distantPast)
        }.sorted { $0.1 > $1.1 }.prefix(24).map { $0.0 }
        for folder in [dir] + subfolders {
            for name in names {
                if let data = file(folder.appendingPathComponent(name,isDirectory:false),wide:wide) { return data }
            }
        }
        return nil
    }
    private func fetch(_ url:URL, limit:Int) async throws -> Data {
        let (bytes, response) = try await session.data(from:url)
        guard (response as? HTTPURLResponse)?.statusCode == 200, bytes.count < limit,
              let host = response.url?.host, response.url?.scheme == "https",
              host == "store.steampowered.com" || host.hasSuffix(".steamstatic.com") else {
            throw URLError(.badServerResponse)
        }
        return bytes
    }
    static func remoteURL(_ data:Data, id:UInt32) -> URL? {
        guard let root = try? JSONSerialization.jsonObject(with:data) as? [String:Any],
              let game = root[String(id)] as? [String:Any], game["success"] as? Bool == true,
              let info = game["data"] as? [String:Any], let image = info["header_image"] as? String,
              let url = URL(string:image), url.scheme == "https", url.host?.hasSuffix(".steamstatic.com") == true,
              url.path.contains("/apps/\(id)/"), url.user == nil, url.password == nil else { return nil }
        return url
    }
    func load(_ id:UInt32, offline:Bool = false) async -> Data? {
        guard id != 0 else { return nil }
        let fileURL = cache.appendingPathComponent("\(id).jpg")
        let saved = file(fileURL)
        if let banner = local(id) {
            if banner != saved { save(banner,to:fileURL) }
            return banner
        }
        if offline { return saved }
        if let saved, let date = try? fileURL.resourceValues(forKeys:[.contentModificationDateKey]).contentModificationDate,
           date.timeIntervalSinceNow > -604800 { return saved }
        if let request = requests[id] { return await request.value }
        let request = Task<Data?,Never> {
            let address = URL(string:"https://store.steampowered.com/api/appdetails?appids=\(id)&l=koreana&filters=basic")!
            guard let data = try? await fetch(address,limit:1_000_000),
                  let url = Self.remoteURL(data,id:id),
                  let image = try? await fetch(url,limit:4_000_000), Self.valid(image) else { return saved }
            save(image,to:fileURL)
            return image
        }
        requests[id] = request
        defer { requests[id] = nil }
        return await request.value
    }
    private func save(_ data:Data,to url:URL) {
        try? FileManager.default.createDirectory(at:cache,withIntermediateDirectories:true)
        try? data.write(to:url,options:.atomic)
    }
}
