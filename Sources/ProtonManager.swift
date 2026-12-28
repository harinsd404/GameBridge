import SwiftUI
import ProtonKit

struct ProtonManager: View {
    @ObservedObject var model: Model
    @Environment(\.dismiss) private var dismiss
    @State private var tab = 0
    @State private var isDefault = ProtonKit.isDefault
    @State private var rumble = ProtonKit.rumble
    @State private var input = ProtonKit.input
    @State private var issue: String?
    private func setting(_ binding:Binding<Bool>,_ apply:@escaping (Bool) throws -> Void) -> Binding<Bool> {
        Binding(get:{ binding.wrappedValue },set:{ value in
            do { try apply(value); binding.wrappedValue = value; issue = nil }
            catch { issue = error.localizedDescription }
        })
    }
    private func status(_ label:String,_ icon:String,_ on:Bool) -> some View {
        HStack {
            Label(label,systemImage:icon)
            Spacer()
            Label(on ? "연결됨" : "설정 필요",systemImage:on ? "checkmark.circle.fill" : "exclamationmark.circle")
                .foregroundStyle(on ? mint : Color.orange).font(.callout)
        }
    }
    private var overview: some View {
        VStack(alignment:.leading,spacing:16) {
            VStack(spacing:14) {
                status("Mac용 Steam 사본","macwindow",model.connected)
                Divider()
                status("Highball Wine","gamecontroller",model.macReady)
            }.padding(18).background(.white.opacity(0.05),in:RoundedRectangle(cornerRadius:14))
            VStack(alignment:.leading,spacing:12) {
                Toggle("Windows 게임에 Highball 기본 사용",isOn:setting($isDefault,ProtonKit.setDefault))
                Toggle("Steam 입력에서 여러 컨트롤러 동시 사용",isOn:setting($input,ProtonKit.setInput))
                Toggle("컨트롤러 진동",isOn:setting($rumble,ProtonKit.setRumble))
            }.toggleStyle(.switch).tint(mint).disabled(!model.macReady)
            if let issue { Text(issue).foregroundStyle(.orange) }
            else { Text("기본 실행 도구 변경은 Steam을 종료하고 다시 열면 적용돼요.").foregroundStyle(.secondary) }
            Spacer(minLength:0)
            HStack {
                Button("실행 환경 점검 및 설치") {
                    dismiss()
                    DispatchQueue.main.asyncAfter(deadline:.now()+0.3) { model.showSetup = true }
                }.buttonStyle(ActionStyle())
                Spacer()
                Link("원본 프로젝트", destination:URL(string:"https://github.com/MagnusPladsen/Proton-ish/tree/v1.0.87")!)
                Button("라이선스") {
                    if let url = Bundle.main.url(forResource:"LICENSE",withExtension:nil,subdirectory:"ProtonSource") {
                        NSWorkspace.shared.activateFileViewerSelecting([url])
                    }
                }.buttonStyle(.link)
            }
        }.padding(.top,4)
    }
    var body: some View {
        VStack(spacing:16) {
            HStack(spacing:12) {
                Image(nsImage:NSApp.applicationIconImage).resizable().frame(width:48,height:48)
                VStack(alignment:.leading,spacing:3) {
                    Text("Proton-ish 관리").font(.title2.bold())
                    Text("GameBridge 내장  ·  \(ProtonKit.version)").font(.callout).foregroundStyle(mint)
                }
                Spacer()
                Button("완료") { dismiss() }.buttonStyle(ActionStyle(prominent:true,compact:true)).keyboardShortcut(.cancelAction)
            }
            Picker("관리 항목",selection:$tab) {
                Text("실행 환경").tag(0)
                Text("게임별 Windows 환경").tag(1)
                Text("백업").tag(2)
                Text("플러그인").tag(3)
            }.labelsHidden().pickerStyle(.segmented)
            if tab == 0 { overview }
            else { ProtonTools(selection:tab) }
        }.padding(24).frame(width:750,height:496)
        .background(Color(red:0.075,green:0.085,blue:0.115)).preferredColorScheme(.dark)
        .task { model.refresh(force:true) }
    }
}
