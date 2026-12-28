import SwiftUI
import Sparkle

struct PublicRelease: Decodable {
    struct Asset: Decodable { let name:String }
    let tag_name:String
    let draft:Bool
    let prerelease:Bool
    let assets:[Asset]
    enum Availability { case current, signedFeed, unavailable }
    func compare(with installed:String) -> Availability {
        let version = tag_name.hasPrefix("v") ? String(tag_name.dropFirst()) : tag_name
        func parts(_ version:String)->[UInt32]? {
            let items = version.components(separatedBy:".")
            let nums = items.compactMap{ UInt32($0) }
            guard nums.count == 3, nums.map(String.init) == items else { return nil }
            return nums
        }
        guard !draft, !prerelease, let local = parts(installed), let remote = parts(version) else { return .unavailable }
        guard local.lexicographicallyPrecedes(remote) else { return .current }
        return assets.contains(where:{$0.name == "appcast.xml"}) ? .signedFeed : .unavailable
    }
}

@MainActor final class UpdateCenter:ObservableObject {
    static let version = Bundle.main.object(forInfoDictionaryKey:"CFBundleShortVersionString") as? String ?? "0.0.0"
    static let address = URL(string:"https://api.github.com/repos/somonox/GameBridge/releases/latest")!
    @Published var message = ""
    @Published var checking = false
    @Published var automatic = false
    @Published var downloads = false
    private var updater: SPUUpdater?
    func start() async {
        guard updater == nil else { return }
        let source = Bundle.main.bundleURL
        let path = await Task.detached { AppLocation.installedCopy(of:source) }.value
        guard updater == nil else { return }
        guard let path, let host = Bundle(url:path) else {
            message = "업데이트하려면 게임 실행 환경 설치를 마치거나 최신 DMG에서 GameBridge를 설치해 주세요."
            return
        }
        let driver = SPUStandardUserDriver(hostBundle:host,delegate:nil)
        let control = SPUUpdater(hostBundle:host,applicationBundle:host,userDriver:driver,delegate:nil)
        do {
            try control.start()
            updater = control
            automatic = control.automaticallyChecksForUpdates
            downloads = control.automaticallyDownloadsUpdates
            message = ""
        } catch { message = "업데이트를 시작하지 못했어요. " + error.localizedDescription }
    }
    func schedule(_ value:Bool) {
        guard let updater else { return }
        updater.automaticallyChecksForUpdates = value
        automatic = updater.automaticallyChecksForUpdates
    }
    func download(_ value:Bool) {
        guard let updater else { return }
        updater.automaticallyDownloadsUpdates = value
        downloads = updater.automaticallyDownloadsUpdates
    }
    func check() async {
        guard !checking else { return }
        checking = true
        defer { checking = false }
        if updater == nil { await start() }
        guard let updater else { return }
        message = "GitHub 공개 버전을 확인하고 있어요."
        do {
            var req = URLRequest(url:Self.address,cachePolicy:.reloadIgnoringLocalCacheData,timeoutInterval:15)
            req.setValue("application/vnd.github+json",forHTTPHeaderField:"Accept")
            let (data,response) = try await URLSession.shared.data(for:req)
            guard (response as? HTTPURLResponse)?.statusCode == 200, data.count < 1_000_000 else { throw URLError(.badServerResponse) }
            let release = try JSONDecoder().decode(PublicRelease.self,from:data)
            switch release.compare(with:Self.version) {
            case .current: message = "새 버전이 없어요. GitHub 최신 공개 버전은 \(release.tag_name)입니다."
            case .unavailable: message = "공개 버전의 업데이트 파일이 아직 준비되지 않았어요."
            case .signedFeed:
                message = "새 버전의 서명을 확인합니다."
                updater.checkForUpdates()
            }
        } catch { message = "GitHub에 연결하지 못했어요. 잠시 후 다시 시도하세요." }
    }
}
