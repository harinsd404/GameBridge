import SwiftUI

struct ProfilePanel:View {
    @ObservedObject var model:Model
    @ObservedObject var profiles:GameProfiles
    let game:Game
    let id:UInt32
    @State var profile:GameProfile
    private var renderer:String { profiles.renderers[id] ?? "auto" }
    private var numeric:Bool { ["dxmt","auto"].contains(renderer) && !(id == 3241660 && model.customMetal) }
    var body:some View {
        VStack(alignment:.leading,spacing:18) {
            HStack(spacing:14) {
                Cover(game:game).frame(width:118,height:55).clipShape(RoundedRectangle(cornerRadius:9))
                VStack(alignment:.leading,spacing:5) {
                    Text(game.title).font(.title2.bold()).lineLimit(1)
                    Text("게임별 성능 설정   ·   Highball  /  \(renderer.uppercased())").foregroundStyle(muted)
                }
            }
            Divider()
            Picker("프레임 상한",selection:$profile.mode) {
                ForEach(GameProfile.Mode.allCases,id:\.self) { mode in Text(mode.rawValue).tag(mode) }
            }.pickerStyle(.segmented).labelsHidden()
            VStack(alignment:.leading,spacing:6) {
                let cap = profiles.cap(profile,id:id,global:model.highball?.settings.limit.rawValue ?? 0)
                Text(cap.map { "최대 \($0) FPS" } ?? "전역 프레임 설정 사용").font(.headline).foregroundStyle(mint)
                Text(profile.mode == .auto ? "실행할 때 화면 주사율, 저전력 모드, 그래픽 엔진과 전역 상한을 확인해요." : "전역 설정을 고르면 게임별 프레임 상한을 해제해요.").foregroundStyle(muted)
            }
            Divider()
            Toggle("실시간 성능 측정",isOn:$profile.meter).toggleStyle(.switch)
            Text(numeric ? "게임에 Metal 성능 정보를 표시해요. DXMT로 실행하면 성능 탭에서 실제 FPS와 프레임 시간도 확인할 수 있어요." : "이 구성은 게임 안에서 Metal 성능 표시를 요청해요. 성능 탭의 프레임 측정은 기본 DXMT에서 지원해요.")
                .foregroundStyle(muted).fixedSize(horizontal:false,vertical:true)
            HStack {
                Text("다음 실행부터 적용").font(.caption).foregroundStyle(muted)
                Spacer()
                Button("취소") { model.profileGame = nil }.keyboardShortcut(.cancelAction)
                Button("저장") {
                    model.profileGame = nil
                    if model.applyProfile(profile,to:game) { model.message("\(game.title) 성능 설정을 저장했어요.") }
                }.keyboardShortcut(.defaultAction).disabled(!model.canProfile || model.installingMetal)
            }.controlSize(.large)
        }.padding(26).frame(width:475)
    }
}

struct UpdatePanel:View {
    @ObservedObject var updates:UpdateCenter
    @Environment(\.dismiss) private var dismiss
    var body:some View {
        VStack(alignment:.leading,spacing:18) {
            HStack(spacing:14) {
                Image(nsImage:Artwork.brand).resizable().frame(width:56,height:56)
                VStack(alignment:.leading,spacing:5) {
                    Text("GameBridge 업데이트").font(.title2.bold())
                    Text("설치된 버전  \(UpdateCenter.version)   ·   Apple Silicon").foregroundStyle(muted)
                }
            }
            Divider()
            Toggle("매일 새 버전 확인",isOn:Binding(get:{updates.automatic},set:updates.schedule))
            Toggle("업데이트 자동 다운로드 및 설치",isOn:Binding(get:{updates.downloads},set:updates.download))
                .disabled(!updates.automatic)
            Text(updates.message.isEmpty ? "GitHub에 공개된 업데이트의 서명을 확인해요. 자동 설치를 끄면 업데이트할 때마다 먼저 물어봐요." : updates.message)
                .fixedSize(horizontal:false,vertical:true).frame(minHeight:38,alignment:.topLeading).foregroundStyle(muted)
            HStack {
                Button("지금 확인") { Task { await updates.check() } }.disabled(updates.checking)
                if updates.checking { ProgressView().controlSize(.small) }
                Spacer()
                Button("닫기") { dismiss() }.keyboardShortcut(.defaultAction)
            }.controlSize(.large)
        }.toggleStyle(.switch).padding(26).frame(width:436)
    }
}

struct StatTile:View {
    let label:String
    let value:String
    let samples:[Double]
    let ceiling:Double
    var body:some View {
        VStack(alignment:.leading,spacing:7) {
            Text(label).foregroundStyle(muted).font(.callout.weight(.medium))
            Text(value).font(.system(size:24,weight:.semibold,design:.rounded)).monospacedDigit()
            Canvas { context,size in
                guard samples.count > 1 else { return }
                var path = Path()
                for (index,y) in samples.enumerated() {
                    let point = CGPoint(x:Double(index+45-samples.count)*size.width/44,
                                        y:(1-min(1,y/ceiling))*size.height)
                    if index == 0 { path.move(to:point) } else { path.addLine(to:point) }
                }
                context.stroke(path,with:.color(mint),lineWidth:1.6)
                path.addLine(to:CGPoint(x:size.width,y:size.height))
                path.addLine(to:CGPoint(x:Double(45-samples.count)*size.width/44,y:size.height))
                path.closeSubpath()
                context.fill(path,with:.linearGradient(Gradient(colors:[mint.opacity(0.22),mint.opacity(0.02)]),startPoint:.zero,endPoint:CGPoint(x:0,y:size.height)))
            }.frame(height:30).clipped()
        }.padding(16).background(panel,in:RoundedRectangle(cornerRadius:14))
    }
}

struct PerformanceView:View {
    @ObservedObject var model:Model
    @ObservedObject var profiles:GameProfiles
    @State private var sampler = HardwareSampler()
    @State private var current = HardwareReading()
    @State private var history = [HardwareReading]()
    private var games:[Game] { model.library.games.filter { $0.steam != nil && model.states[$0.id] == .ready } }
    private var memory:Double { Double(ProcessInfo.processInfo.physicalMemory) / 1_073_741_824 }
    private func pct(_ value:Double?) -> String { value.map { String(format:"%.0f%%",$0) } ?? "—" }
    @ViewBuilder private func gameRow(_ game:Game,id:UInt32) -> some View {
        let profile = profiles.value(id)
        let sample = current.frames[id]
        VStack(alignment:.leading,spacing:14) {
            HStack(spacing:12) {
                Cover(game:game).frame(width:92,height:43).clipShape(RoundedRectangle(cornerRadius:7))
                VStack(alignment:.leading,spacing:4) {
                    Text(game.title).font(.headline).lineLimit(1)
                    Text(profile.mode.rawValue + "  ·  " + (profiles.renderers[id] ?? "auto").uppercased() + "  ·  " + (sample != nil ? "측정 중" : (profile.meter ? "측정 대기" : "측정 꺼짐")))
                        .font(.caption).foregroundStyle(sample != nil ? mint : muted)
                }
                Spacer()
                Button("프로필 편집") { model.profileGame = game }.buttonStyle(ActionStyle(compact:true))
                    .disabled(model.installingMetal)
            }
            if profile.meter || sample != nil {
                HStack(spacing:12) {
                    StatTile(label:"표시 FPS",value:sample.map{String(format:"%.1f",$0.fps)} ?? "—",samples:history.compactMap{$0.frames[id]?.fps},ceiling:120)
                    StatTile(label:"평균 프레임 시간",value:sample.map{String(format:"%.1f ms",$0.average)} ?? "—",samples:history.compactMap{$0.frames[id]?.average},ceiling:50)
                    StatTile(label:"P95 프레임 시간",value:sample.map{String(format:"%.1f ms",$0.p95)} ?? "—",samples:history.compactMap{$0.frames[id]?.p95},ceiling:50)
                }
            }
        }.padding(14).background(.white.opacity(0.04),in:RoundedRectangle(cornerRadius:15))
    }
    var body:some View {
        VStack(alignment:.leading,spacing:14) {
            HStack {
                Text("이 Mac").font(.title3.bold())
                Spacer()
                Text("발열 상태  " + current.thermal + "   ·   1초 간격").foregroundStyle(muted)
            }
            HStack(spacing:12) {
                StatTile(label:"GPU 사용률",value:pct(current.gpu),samples:history.compactMap(\.gpu),ceiling:100)
                StatTile(label:"CPU 사용률",value:pct(current.cpu),samples:history.compactMap(\.cpu),ceiling:100)
                StatTile(label:"메모리 사용량 추정",value:current.ram.map{String(format:"%.1f GiB",$0)} ?? "—",samples:history.compactMap(\.ram),ceiling:memory)
            }
            Text("게임별 프레임").font(.title3.bold()).padding(.top,10)
            if !model.canProfile {
                Text("Mac용 Steam에서 Highball x64 r29를 연결하면 게임별 설정을 쓸 수 있어요.").foregroundStyle(muted)
            } else if games.isEmpty {
                Text("설치한 Steam 게임이 여기에 표시돼요.").foregroundStyle(muted)
            } else {
                Text("프로필에서 실시간 성능 측정을 켠 뒤 게임을 다시 실행하세요. 기본 DXMT로 표시된 프레임만 집계해요.")
                    .foregroundStyle(muted).fixedSize(horizontal:false,vertical:true)
                ForEach(games) { game in if let id = game.steam { gameRow(game,id:id) } }
            }
        }.task {
            while !Task.isCancelled {
                let reading = await sampler.read(games.compactMap(\.steam))
                guard !Task.isCancelled else { return }
                current = reading
                history = Array(history.suffix(44)) + [reading]
                do { try await Task.sleep(for:.seconds(1),tolerance:.milliseconds(100)) } catch { return }
            }
        }
    }
}
