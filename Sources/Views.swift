import SwiftUI

let mint = Color(red:0.43, green:0.93, blue:0.78)
private let muted = Color(red:0.64, green:0.68, blue:0.75)
private let canvasColor = Color(red:0.066,green:0.076,blue:0.103)
private let panel = Color(red:0.113,green:0.127,blue:0.161)

struct ActionStyle: ButtonStyle {
    var prominent = false
    var compact = false
    @State private var hover = false
    func makeBody(configuration:Configuration) -> some View {
        configuration.label
            .font(.system(size:13,weight:.semibold))
            .foregroundStyle(prominent ? Color(red:0.03,green:0.13,blue:0.13) : Color.white)
            .padding(.horizontal, compact ? 14 : 16)
            .frame(height:compact ? 32 : 36)
            .background(prominent ? mint : Color.white.opacity(0.08), in:RoundedRectangle(cornerRadius:10))
            .overlay(RoundedRectangle(cornerRadius:10).strokeBorder(.white.opacity(prominent ? 0 : 0.09)))
            .brightness(hover ? 0.055 : 0)
            .opacity(configuration.isPressed ? 0.65 : 1)
            .onHover { hover = $0 }
            .contentShape(Rectangle())
    }
}
private enum Artwork {
    static func resource(_ name: String) -> NSImage {
        guard let path = Bundle.main.url(forResource:name, withExtension:"png"),
              let image = NSImage(contentsOf:path) else { return NSImage(size:.zero) }
        return image
    }
    static let repo = resource("Repo")
    static let peak = resource("Peak")
    static let brand = resource("Brand")
}

private struct Cover: View {
    let game:Game
    var body: some View {
        GeometryReader { geo in
            ZStack(alignment:.bottomLeading) {
                if game.featured {
                    Image(nsImage: game.steam == 3241660 ? Artwork.repo : Artwork.peak)
                        .resizable().scaledToFill()
                        .frame(width:geo.size.width, height:geo.size.height).clipped()
                } else {
                    let colors = game.file == nil ? [Color.indigo,Color(red:0.12,green:0.25,blue:0.39)] :
                        [Color(red:0.04,green:0.38,blue:0.4),Color(red:0.09,green:0.21,blue:0.31)]
                    LinearGradient(colors:colors,startPoint:.topTrailing,endPoint:.bottomLeading)
                    Image(systemName:game.isMSI ? "shippingbox.fill" : "gamecontroller.fill")
                        .resizable().scaledToFit().frame(height:geo.size.height*0.83)
                        .rotationEffect(.degrees(-14)).foregroundStyle(.white.opacity(0.14))
                        .frame(width:geo.size.width,height:geo.size.height,alignment:.trailing).offset(x:12,y:-12)
                }
                LinearGradient(stops:[.init(color:.clear,location:0.42),.init(color:.black.opacity(0.68),location:1)], startPoint:.top,endPoint:.bottom)
                Text(game.title).font(.system(size:game.featured ? 34 : 27,weight:.heavy,design:.rounded))
                    .tracking(game.featured ? 0.7 : 0).lineLimit(2).minimumScaleFactor(0.62)
                    .shadow(color:.black.opacity(0.36),radius:5,y:2)
                    .padding(.horizontal,20).padding(.bottom,15)
            }.clipped()
        }
    }
}
struct GameCard: View {
    @ObservedObject var model:Model
    let game:Game
    @State private var hover = false
    private var state:GameState { model.states[game.id] ?? .available }
    private var starting:Bool { model.useMac && game.steam == 3241660 && !model.repoStatus.isEmpty }
    private var source:String {
        guard game.steam != nil else { return state == .missing ? "파일 없음" : (game.isMSI ? "Windows 설치 파일" : "Windows 실행 파일") }
        switch state {
        case .ready: return "Steam  ·  설치됨"
        case .installing: return "Steam  ·  설치 중"
        default: return "Steam  ·  설치 전"
        }
    }
    private var options: some View {
        Menu {
            if let id = game.steam {
                Button("Steam 상점에서 보기") { model.storePage(id) }
                Button("Steam 라이브러리 열기") { model.details(id) }
            }
            if let file = game.file {
                Button("Finder에서 보기") { NSWorkspace.shared.activateFileViewerSelecting([file]) }
                Button("파일 다시 지정…") { model.pickFile(replacing:game) }
            }
            Divider()
            Button("목록에서 삭제…", role:.destructive) { model.toRemove = game }
        } label: {
            Image(systemName:"ellipsis").font(.system(size:15,weight:.bold)).frame(width:30,height:30)
                .background(.black.opacity(0.42),in:Circle()).contentShape(Circle())
        }.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().padding(12)
        .accessibilityLabel("\(game.title) 메뉴")
    }
    var body: some View {
        VStack(spacing:0) {
            Cover(game:game).aspectRatio(1.96,contentMode:.fit)
                .overlay(alignment:.topTrailing) { options }
            HStack(spacing:8) {
                if starting {
                    ProgressView().controlSize(.small).tint(mint)
                    Text(model.repoStatus).monospacedDigit().lineLimit(1).minimumScaleFactor(0.8).foregroundStyle(mint)
                    Spacer()
                    Button("Steam 보기") { model.details(3241660) }.buttonStyle(ActionStyle(compact:true))
                } else {
                    Image(systemName:game.steam == nil ? "doc" : "gamecontroller").font(.system(size:15))
                    Text(source).font(.system(size:13,weight:.medium)).lineLimit(1)
                    Spacer()
                    Button { model.play(game) } label: {
                        Label(game.isMSI && state == .ready ? "설치" : state.action, systemImage:state.symbol)
                            .labelStyle(.titleAndIcon).frame(minWidth:51)
                    }.buttonStyle(ActionStyle(prominent:true,compact:true)).accessibilityLabel(game.title + " " + state.action)
                }
            }.foregroundStyle(muted).padding(.horizontal,18).frame(height:61)
        }
        .background(panel).clipShape(RoundedRectangle(cornerRadius:17))
        .overlay(RoundedRectangle(cornerRadius:17).strokeBorder(.white.opacity(hover ? 0.23 : 0.09)))
        .onHover { hover = $0 }
    }
}

struct AddSteam: View {
    @ObservedObject var model:Model
    @State private var address = ""
    @State private var name = ""
    @FocusState private var focus:Bool
    var body: some View {
        VStack(alignment:.leading, spacing:17) {
            Text("Steam 게임 추가").font(.title2.bold())
            VStack(alignment:.leading,spacing:7) {
                Text("상점 주소 또는 앱 ID").fontWeight(.medium)
                TextField("https://store.steampowered.com/app/…",text:$address).focused($focus)
                if !address.isEmpty && Game.appID(address) == nil {
                    Text("Steam 상점에서 복사한 링크나 숫자로 된 앱 ID를 넣으세요.").font(.caption).foregroundStyle(.orange)
                }
            }
            VStack(alignment:.leading,spacing:7) {
                Text("표시할 이름 (선택)").fontWeight(.medium)
                TextField("게임 이름",text:$name)
            }
            Text("바로가기만 추가합니다. 게임을 구매하거나 다운로드하지 않습니다.").font(.callout).foregroundStyle(muted)
            HStack {
                Spacer()
                Button("취소") { model.showAdd = false }.keyboardShortcut(.cancelAction)
                Button("추가") {
                    guard let id = Game.appID(address) else { return }
                    model.addSteam(id, name)
                    model.showAdd = false
                }.keyboardShortcut(.defaultAction).disabled(Game.appID(address) == nil)
            }
        }.textFieldStyle(.roundedBorder).controlSize(.large).padding(26).frame(width:440)
        .onAppear { focus = true }
    }
}

struct LibraryView: View {
    @ObservedObject var model:Model
    @State private var dragging = false
    @Environment(\.scenePhase) private var phase
    private var watchingLibrary: Bool { phase == .active && model.repoStatus.isEmpty }
    private func performance(_ settings: HighballSettings) -> some View {
        let selection = Binding(get:{ settings },set:model.setPerformance)
        return Menu {
            Text("이 Highball 버전의 모든 게임에 적용")
            Divider()
            Picker("DXMT 프레임 상한",selection:selection.limit) {
                Text("게임 기본값").tag(HighballSettings.Limit.automatic)
                Text("최대 120 FPS").tag(HighballSettings.Limit.fps120)
                Text("최대 60 FPS").tag(HighballSettings.Limit.fps60)
            }.pickerStyle(.inline)
            Divider()
            Toggle("MSync 사용",isOn:selection.msync)
            Toggle("Metal 성능 표시",isOn:selection.hud)
            Divider()
            Button("기본 설정으로 복원") { model.setPerformance(HighballSettings()) }
                .disabled(settings == HighballSettings())
        } label: {
            HStack(spacing:6) {
                Image(systemName:"speedometer")
                Text(settings.limit == .automatic ? "성능" : "성능 · \(settings.limit.rawValue) FPS")
                Image(systemName:"chevron.down").font(.system(size:9,weight:.bold))
            }
            .font(.system(size:13,weight:.semibold)).padding(.horizontal,12).frame(height:36)
            .foregroundStyle(settings == HighballSettings() ? Color.white : mint)
            .background(.white.opacity(0.075),in:RoundedRectangle(cornerRadius:10))
        }
        .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
        .disabled(!model.repoStatus.isEmpty)
        .help("다음에 실행하는 Highball 게임부터 적용됩니다.")
    }
    private var tools: some View {
        Menu {
            Picker("Steam 실행 방식", selection:$model.useMac) {
                Text("Mac용 Steam · Proton-ish").tag(true)
                Text("Windows용 Steam · Wine").tag(false)
            }
            Button("설치 안내 열기") { NSWorkspace.shared.open(URL(string:"https://github.com/somonox/GameBridge#readme")!) }
            if model.useMac {
                Button("Proton-ish 열기") {
                    if !NSWorkspace.shared.open(MacSteam.proton) { model.failure = "Proton-ish를 찾을 수 없습니다. 설치 안내를 확인하세요." }
                }
                Button("Mac용 Steam 게임 폴더 열기") { NSWorkspace.shared.open(MacSteam.library.appendingPathComponent("common")) }
            }
            Divider()
            Button("일반 EXE용 DirectX 11 테스트") { model.test() }.disabled(model.checking)
            Button("게임 목록 새로고침") { model.refresh(force:true); model.message("설치된 게임을 확인했습니다.") }
            Divider()
            Button("Windows C 드라이브 열기") { NSWorkspace.shared.open(Runtime.drive) }
            Button("로그 폴더 열기") { NSWorkspace.shared.open(Runtime.logs) }
            Button("Wine 설정…") { model.run(.init(["winecfg"]),label:"Wine 설정을 여는 중입니다.",steam:false) }
            Divider()
            if !model.useMac {
                Button("Windows용 Steam 종료") { model.run(.client(["-shutdown"]),label:"Windows용 Steam에 종료를 요청했습니다.") }
            }
        } label: {
            Image(systemName:"gearshape").font(.system(size:17,weight:.medium)).frame(width:36,height:36)
                .background(.white.opacity(0.065),in:RoundedRectangle(cornerRadius:10))
        }.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().accessibilityLabel("실행 환경 설정")
    }
    private var header: some View {
        HStack(spacing:10) {
            Image(nsImage:Artwork.brand).resizable().frame(width:46,height:46).padding(.leading,-4)
            Text("GameBridge").font(.system(size:22,weight:.bold,design:.rounded)).tracking(-0.4)
            Spacer()
            if let store = model.highball { performance(store.settings) }
            Button { model.openSteam() } label: {
                Label(model.clientTitle + " 열기",systemImage:"arrow.up.forward.app").labelStyle(.titleAndIcon)
            }.buttonStyle(ActionStyle()).keyboardShortcut("s",modifiers:[.command,.shift])
            tools
        }
        .padding(.top,6).padding(.bottom,18).padding(.horizontal,30)
    }
    private var heading: some View {
        HStack(spacing:10) {
            Text("내 게임").font(.system(size:25,weight:.bold))
            Text("\(model.library.games.count)").font(.system(size:14,weight:.bold,design:.rounded))
                .foregroundStyle(mint).padding(.horizontal,8).padding(.vertical,3).background(mint.opacity(0.1),in:Capsule())
            Spacer()
            if model.library.games.count > 2 || !model.filter.isEmpty {
                HStack(spacing:7) {
                    Image(systemName:"magnifyingglass").foregroundStyle(muted)
                    TextField("게임 검색",text:$model.filter).textFieldStyle(.plain)
                    if !model.filter.isEmpty { Button { model.filter = "" } label: { Image(systemName:"xmark.circle.fill") }.buttonStyle(.plain) }
                }.padding(.horizontal,10).frame(width:164,height:32).background(panel,in:RoundedRectangle(cornerRadius:9))
            }
            Menu {
                Button("Steam 게임 추가…") { model.showAdd = true }
                Button("Windows 파일 추가…") { model.pickFile() }
                Divider()
                Button("기본 게임 복원") {
                    for game in Game.featuredGames where !model.library.games.contains(where: { $0.id == game.id }) {
                        model.library.insert(game)
                    }
                    model.save()
                    model.filter = ""
                    model.refresh()
                }
            } label: {
                HStack(spacing:6) {
                    Image(systemName:"plus").fontWeight(.semibold)
                    Text("게임 추가").font(.system(size:13,weight:.semibold))
                    Image(systemName:"chevron.down").font(.system(size:9,weight:.bold))
                }.padding(.horizontal,12).frame(height:32)
                    .background(.white.opacity(0.075),in:RoundedRectangle(cornerRadius:9))
            }.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
        }.padding(.horizontal,30).padding(.top,23).padding(.bottom,16)
    }
    private var footer:some View {
        HStack(spacing:9) {
            Circle().fill((model.useMac ? model.macReady : Runtime.installed) ? mint : Color.orange).frame(width:7,height:7)
            Text(model.useMac ? (model.macReady ? "Proton-ish" : "Proton-ish 확인 필요") : (Runtime.installed ? "Wine 10.0" : "Wine 없음")).fontWeight(.medium)
            Text("·")
            Text(model.useMac ? "Highball" : "DXMT")
            Text("·")
            Text(model.useMac ? "Mac용 Steam" : "DirectX 11")
            Spacer()
            if !model.free.isEmpty { Image(systemName:"internaldrive"); Text("\(model.free) 여유") }
            Divider().frame(height:13).padding(.horizontal,6)
            Button { NSWorkspace.shared.open(model.useMac ? MacSteam.library.appendingPathComponent("common") : Runtime.drive) } label: {
                Label(model.useMac ? "게임 폴더" : "C 드라이브",systemImage:"folder").labelStyle(.titleAndIcon)
            }.buttonStyle(.plain)
        }.font(.system(size:12)).foregroundStyle(muted).padding(.horizontal,30).frame(height:48)
    }
    var body: some View {
        VStack(spacing:0) {
            header
            Divider().opacity(0.65)
            heading
            ScrollView {
                let items = model.items
                if items.isEmpty {
                    VStack(spacing:12) {
                        Image(systemName:"gamecontroller").font(.system(size:35)).foregroundStyle(mint)
                        Text(model.filter.isEmpty ? "게임 추가에서 Steam 게임이나 Windows 파일을 선택하세요." : "검색 결과가 없습니다.")
                    }.foregroundStyle(muted).frame(maxWidth:.infinity,minHeight:215)
                } else {
                    LazyVGrid(columns:[GridItem(.adaptive(minimum:304,maximum:480),spacing:18)],spacing:18) {
                        ForEach(items) { game in GameCard(model:model, game:game) }
                    }.padding(.horizontal,30)
                }
                HStack(spacing:9) {
                    Image(systemName:model.notice.isEmpty ? "info.circle" : "checkmark.circle").foregroundStyle(model.notice.isEmpty ? muted : mint)
                    Text(model.prompt).font(.system(size:13)).foregroundStyle(muted).lineLimit(2)
                    Spacer(minLength:0)
                }.padding(.horizontal,32).padding(.top,14).padding(.bottom,18)
            }.scrollBounceBehavior(.basedOnSize)
            Divider().opacity(0.65)
            footer
        }
        .frame(minWidth:700,minHeight:510)
        .background(canvasColor.ignoresSafeArea()).foregroundStyle(.white)
        .overlay { if dragging { RoundedRectangle(cornerRadius:19).strokeBorder(mint,lineWidth:3).allowsHitTesting(false) } }
        .dropDestination(for: URL.self) { files,_ in model.addFiles(files); return true } isTargeted: { dragging = $0 }
        .task(id:watchingLibrary) {
            guard watchingLibrary else { return }
            while !Task.isCancelled {
                let transferring = model.states.values.contains(.installing)
                do { try await Task.sleep(for:.seconds(transferring ? 6 : 20),tolerance:.seconds(1)) }
                catch { return }
                guard !Task.isCancelled else { return }
                model.refresh()
            }
        }
        .onChange(of:phase) { _,value in if value == .active { model.refresh() } }
        .sheet(isPresented:$model.showAdd) { AddSteam(model:model) }
        .alert("실행기 알림", isPresented:Binding(get:{model.failure != nil},set:{ if !$0 {model.failure = nil} })) {
            Button("확인") { model.failure = nil }
            Button("로그 보기") { NSWorkspace.shared.open(Runtime.logs) }
        } message: { Text(model.failure ?? "") }
        .alert("목록에서 삭제할까요?",isPresented:Binding(get:{model.toRemove != nil},set:{if !$0 {model.toRemove = nil}}),presenting:model.toRemove) { game in
            Button("취소",role:.cancel) {}
            Button("목록에서 삭제",role:.destructive) { model.remove(game) }
        } message: { game in Text("\(game.title) 바로가기만 삭제합니다. 설치 파일과 저장 데이터는 유지됩니다.") }
        .preferredColorScheme(.dark)
    }
}
