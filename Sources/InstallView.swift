import SwiftUI

struct InstallView: View {
    @StateObject private var session = SetupSession()
    private var oldProton: Bool {
        FileManager.default.fileExists(atPath:MacSteam.applications.appendingPathComponent("Proton-ish.app").path)
    }
    private var update: Bool {
        FileManager.default.fileExists(atPath:MacSteam.applications.appendingPathComponent("GameBridge.app").path)
    }
    var body: some View {
        VStack(spacing:14) {
            Image(nsImage:NSApplication.shared.applicationIconImage).resizable().frame(width:108,height:108)
            Text("GameBridge \(update ? "업데이트" : "설치")").font(.system(size:25,weight:.bold,design:.rounded))
            Text("\(Bundle.main.object(forInfoDictionaryKey:"CFBundleShortVersionString") as? String ?? "")   ·   Apple Silicon").foregroundStyle(mint).font(.callout.weight(.medium))
            Group {
                switch session.state {
                case .ready:
                    Text(oldProton && update
                        ? "기존 GameBridge와 연결된 Proton-ish 1.0.87을 백업합니다.\n게임과 저장 데이터는 그대로 유지됩니다."
                        : "사용자 응용 프로그램 폴더에 GameBridge를 설치합니다.\nProton-ish와 Highball은 앱 안에서 관리할 수 있어요.")
                case .working, .done: Text(session.detail)
                case .waiting(let prompt): Text(prompt)
                case .failed(let reason): Text(reason).foregroundStyle(.orange).textSelection(.enabled)
                }
            }.lineSpacing(4).multilineTextAlignment(.center).foregroundStyle(.secondary)
                .fixedSize(horizontal:false,vertical:true).frame(minHeight:48)
            HStack {
                if session.busy && !session.waiting {
                    ProgressView().controlSize(.small)
                } else if session.waiting {
                    Button("중단") { session.cancelWait() }.buttonStyle(ActionStyle())
                    Button("계속") { session.proceed() }.buttonStyle(ActionStyle(prominent:true)).keyboardShortcut(.defaultAction)
                } else {
                    Button { session.start() } label: {
                        Text(session.state == .ready ? (update ? "업데이트하고 열기" : "설치하고 열기") : "다시 시도").frame(width:168)
                    }.buttonStyle(ActionStyle(prominent:true)).keyboardShortcut(.defaultAction)
                }
            }.frame(height:40)
        }.padding(30).frame(width:470)
        .background(LinearGradient(colors:[Color(red:0.085,green:0.15,blue:0.20),Color(red:0.065,green:0.075,blue:0.11)],startPoint:.top,endPoint:.bottom).ignoresSafeArea())
        .preferredColorScheme(.dark)
    }
}
