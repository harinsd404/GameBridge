import SwiftUI
@main struct GameBridgeApp: App {
    @StateObject private var model = Model()
    var body: some Scene {
        Window("GameBridge",id:"library") {
            LibraryView(model:model)
                .onAppear { NSApplication.shared.activate(ignoringOtherApps:true) }
        }
        .defaultSize(width:878,height:546).windowStyle(.hiddenTitleBar)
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
