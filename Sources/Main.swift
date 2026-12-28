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
struct GameBridgeApp: App {
    @StateObject private var model = Model()
    var body: some Scene {
        Window("GameBridge",id:SetupSession.local ? "library" : "installer") {
            Group {
                if SetupSession.local { LibraryView(model:model) }
                else { InstallView() }
            }
            .onAppear { NSApplication.shared.activate(ignoringOtherApps:true) }
        }
        .defaultSize(width:SetupSession.local ? 1080 : 440,height:SetupSession.local ? 720 : 360).windowStyle(.hiddenTitleBar)
        .windowResizability(SetupSession.local ? .contentMinSize : .contentSize)
        .commands {
            CommandGroup(replacing:.newItem) {
              if SetupSession.local {
                Button("Steam 게임 추가…") { model.showAdd = true }.keyboardShortcut("n")
                Button("Windows 파일 추가…") { model.pickFile() }.keyboardShortcut("o")
                Button("게임 목록 새로고침") { model.refresh(force:true) }.keyboardShortcut("r")
              }
            }
        }
    }
}
