import SwiftUI
import ProtonKit

@main enum Launcher {
    @MainActor static func main() {
        ProtonKit.handleRebuild()
        if CommandLine.arguments.dropFirst().first == "--check-proton-components" {
            do {
                try ProtonKit.validate()
                if CommandLine.arguments.count == 3 {
                    try ProtonKit.checkSetup(at:URL(fileURLWithPath:CommandLine.arguments[2]))
                }
                print("Proton-ish \(ProtonKit.version) · GameBridge 내장 구성 요소 확인 완료")
            }
            catch { print(error.localizedDescription); exit(1) }
            return
        }
        GameBridgeApp.main()
    }
}
// The DMG installer has its own bundle ID and entry point. This process always
// owns the library, regardless of which path Launch Services reports for it.
@MainActor final class LibraryDelegate:NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification:Notification) {
        DistributedNotificationCenter.default().addObserver(self,selector:#selector(showLibrary(_:)),
            name:AppLocation.request,object:String(ProcessInfo.processInfo.processIdentifier))
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender:NSApplication) -> Bool { true }
    func applicationShouldHandleReopen(_ sender:NSApplication,hasVisibleWindows:Bool) -> Bool {
        if let window = libraryWindow { reveal(window); return false }
        return true
    }
    private var libraryWindow:NSWindow? {
        NSApp.windows.first { $0.canBecomeMain && $0.title == "GameBridge" }
    }
    private func reveal(_ window:NSWindow) {
        if NSApp.isHidden { NSApp.unhide(nil) }
        if window.isMiniaturized { window.deminiaturize(nil) }
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps:true)
    }
    @objc private func showLibrary(_ note:Notification) {
        guard let window = libraryWindow else { return }
        reveal(window)
        if window.isVisible && !window.isMiniaturized && !NSApp.isHidden {
            DistributedNotificationCenter.default().postNotificationName(AppLocation.ready,
                object:String(ProcessInfo.processInfo.processIdentifier),userInfo:nil,deliverImmediately:true)
        }
    }
}

struct GameBridgeApp: App {
    @NSApplicationDelegateAdaptor(LibraryDelegate.self) private var delegate
    @StateObject private var model = Model()
    var body: some Scene {
        Window("GameBridge",id:"library") {
            LibraryView(model:model)
                .onAppear { NSApplication.shared.activate(ignoringOtherApps:true) }
        }
        .defaultSize(width:1080,height:720).windowStyle(.hiddenTitleBar)
        .windowResizability(.contentMinSize)
        .commands {
            CommandGroup(replacing:.newItem) {
                Button("Steam 게임 추가…") { model.showAdd = true }.keyboardShortcut("n")
                Button("Windows 파일 추가…") { model.pickFile() }.keyboardShortcut("o")
                Button("게임 목록 새로고침") { model.refresh(force:true) }.keyboardShortcut("r")
            }
        }
    }
}
