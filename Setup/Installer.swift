import SwiftUI

@main
struct GameBridgeInstaller:App {
    @NSApplicationDelegateAdaptor(InstallDelegate.self) private var delegate
    @StateObject private var session = InstallSession()
    var body:some Scene {
        Window("GameBridge 설치",id:"installer") {
            InstallView(session:session)
                .onAppear { NSApp.activate(ignoringOtherApps:true) }
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentSize)
        .commands { CommandGroup(replacing:.newItem) {} }
    }
}

final class InstallDelegate:NSObject,NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ app:NSApplication) -> Bool { true }
}

@MainActor final class InstallSession:NSObject,ObservableObject {
    private let source = Bundle.main.bundleURL.appendingPathComponent("Contents/Resources/GameBridge.app")
    let target = AppLocation.destination()
    @Published private(set) var busy = false
    @Published private(set) var failed = false
    @Published private(set) var status = ""
    private var visible = false
    private var openingPID:pid_t?
    private var installed:(build:Int,version:String)? { AppLocation.metadata(target) }
    private var packaged:(build:Int,version:String)? { AppLocation.metadata(source) }
    private var running:NSRunningApplication? {
        NSRunningApplication.runningApplications(withBundleIdentifier:AppLocation.id).first {
            guard !$0.isTerminated, let url = $0.bundleURL else { return false }
            if url.resolvingSymlinksInPath().path == target.resolvingSymlinksInPath().path { return true }
            return url.pathComponents.contains("AppTranslocation") &&
                AppLocation.installedCopy(of:url)?.path == target.path
        }
    }
    var opensExisting:Bool {
        guard let installed, let packaged else { return false }
        return installed.build >= packaged.build
    }
    var title:String {
        if opensExisting { return "GameBridge가 설치되어 있어요" }
        return installed == nil ? "GameBridge 설치" : "GameBridge 업데이트"
    }
    var version:String {
        guard let packaged else { return "" }
        if let installed {
            return opensExisting ? "설치된 버전 \(installed.version)" : "\(installed.version)  →  \(packaged.version)"
        }
        return packaged.version + "   ·   Apple Silicon"
    }
    var button:String {
        if opensExisting { return "설치된 앱 열기" }
        if installed == nil { return "설치하고 열기" }
        return running == nil ? "업데이트하고 열기" : "GameBridge 종료 후 업데이트"
    }
    var descriptionText:String {
        if failed || busy { return status }
        if opensExisting { return "기존 앱에서 라이브러리를 엽니다.\n새로 설치할 필요가 없어요." }
        if installed != nil { return "기존 GameBridge를 업데이트하고 라이브러리를 엽니다.\n게임과 저장 데이터는 유지됩니다." }
        return "사용자 응용 프로그램 폴더에 설치합니다.\nSteam과 Highball은 GameBridge에서 설정할 수 있어요."
    }
    func showFile() {
        NSWorkspace.shared.activateFileViewerSelecting([FileManager.default.fileExists(atPath:target.path) ? target : source])
    }
    private func fail(_ text:String) { status = text; failed = true; busy = false }
    private func pause() async { try? await Task.sleep(for:.milliseconds(200)) }

    func start() {
        guard !busy else { return }
        let mustReplace = !opensExisting
        busy = true
        failed = false
        Task {
            guard let bundled = packaged else { fail("설치 파일이 손상됐습니다. 최신 DMG를 다시 받아 주세요.");return }
            if mustReplace, let app = running {
                status = "기존 GameBridge가 종료되기를 기다리고 있어요."
                _ = app.terminate()
                for _ in 0..<50 where !app.isTerminated { await pause() }
                guard app.isTerminated else {
                    fail("기존 GameBridge의 작업을 마친 뒤 ⌘Q로 종료하고 다시 시도해 주세요.")
                    return
                }
            }
            status = opensExisting ? "설치된 앱의 서명을 확인하고 있어요." : "설치 파일을 확인하고 앱을 복사하고 있어요."
            let path = source.appendingPathComponent("Contents/Resources/desktop.zsh").path
            let result = await Task.detached(priority:.userInitiated) { Self.copyApp(script:path) }.value
            if let result { fail(result); return }
            guard let installed, installed.build >= bundled.build else {
                fail("복사한 앱의 버전을 확인하지 못했어요. Finder에서 설치 위치를 확인하세요.")
                return
            }
            await open()
        }
    }
    nonisolated private static func copyApp(script:String) -> String? {
        let task = Process(), pipe = Pipe()
        task.executableURL = URL(fileURLWithPath:"/bin/zsh")
        task.arguments = ["-f",script,"--copy"]
        task.standardOutput = pipe
        task.standardError = pipe
        task.standardInput = FileHandle.nullDevice
        do { try task.run() } catch { return error.localizedDescription }
        let output = pipe.fileHandleForReading.readDataToEndOfFile()
        task.waitUntilExit()
        let lines = String(decoding:output,as:UTF8.self).split(whereSeparator:\.isNewline)
        guard task.terminationStatus == 0, lines.contains("✓ 앱 복사 완료") else {
            if let reason = lines.last(where:{ $0.hasPrefix("설치 중단") }) { return String(reason) }
            return "설치에 실패했어요. " + String((lines.last ?? "폴더 권한과 디스크 공간을 확인하세요.").prefix(160))
        }
        return nil
    }

    private func open() async {
        status = "설치한 GameBridge의 라이브러리를 여는 중이에요."
        let app:NSRunningApplication
        if let existing = running { app = existing }
        else {
            let options = NSWorkspace.OpenConfiguration()
            options.activates = true
            options.createsNewApplicationInstance = true
            do { app = try await NSWorkspace.shared.openApplication(at:target,configuration:options) }
            catch {
                fail("앱은 설치됐지만 열지 못했어요. " + error.localizedDescription)
                return
            }
        }
        guard app.bundleIdentifier == AppLocation.id, app.processIdentifier != ProcessInfo.processInfo.processIdentifier else {
            fail("설치된 GameBridge를 찾지 못했어요. Finder에서 열어 주세요.");return
        }
        visible = false
        let center = DistributedNotificationCenter.default()
        openingPID = app.processIdentifier
        let pid = String(app.processIdentifier)
        center.addObserver(self,selector:#selector(didShow(_:)),name:AppLocation.ready,object:pid)
        defer { center.removeObserver(self,name:AppLocation.ready,object:pid);openingPID = nil }
        app.unhide()
        _ = app.activate(options:[.activateAllWindows])
        for _ in 0..<60 {
            if app.isTerminated { break }
            center.postNotificationName(AppLocation.request,object:pid,userInfo:nil,deliverImmediately:true)
            await pause()
            if visible && !app.isTerminated {
                NSApp.terminate(nil)
                return
            }
        }
        fail("설치는 완료됐지만 라이브러리 창을 확인하지 못했어요. Finder에서 GameBridge를 열어 주세요.")
    }
    @objc private func didShow(_ notification:Notification) {
        guard let openingPID, notification.object as? String == String(openingPID) else { return }
        visible = true
    }
}

struct InstallView:View {
    @ObservedObject var session:InstallSession
    var body:some View {
        VStack(spacing:14) {
            Image(nsImage:NSApp.applicationIconImage).resizable().frame(width:104,height:104)
            Text(session.title).font(.system(size:24,weight:.bold,design:.rounded))
            Text(session.version).font(.callout.bold()).foregroundStyle(Color.mint)
            Text(session.descriptionText).lineSpacing(4).multilineTextAlignment(.center)
                .foregroundStyle(session.failed ? .orange : .secondary).textSelection(.enabled)
                .fixedSize(horizontal:false,vertical:true).frame(minHeight:48)
            HStack(spacing:12) {
                if session.busy { ProgressView().controlSize(.small) }
                else {
                    if session.failed || session.opensExisting {
                        Button("Finder에서 보기") { session.showFile() }
                    }
                    Button(session.button) { session.start() }
                        .keyboardShortcut(.defaultAction).buttonStyle(.borderedProminent).tint(.mint)
                }
            }.controlSize(.large).frame(height:42)
        }.padding(30).frame(width:480)
            .background(LinearGradient(colors:[Color(red:0.085,green:0.15,blue:0.20),Color(red:0.065,green:0.075,blue:0.11)],startPoint:.top,endPoint:.bottom).ignoresSafeArea())
            .preferredColorScheme(.dark)
    }
}
