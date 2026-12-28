import AppKit
import SwiftUI
import ProtonKit

@MainActor final class SetupSession: ObservableObject {
    enum State: Equatable { case ready, working, waiting(String), failed(String), done }
    @Published private(set) var state: State = .ready
    @Published private(set) var step = 0
    @Published private(set) var detail = ""
    private var process: Process?
    private var input: FileHandle?
    private var pending = Data()
    private var issue: String?
    private var runtimeResources:URL?
    private var installedApp:URL?
    static let steps = ["Rosetta", "Mac용 Steam", "Highball과 Wine", "Steam 연결", "설치 확인"]
    static var bundled: Bool {
        Bundle.main.url(forResource:"Steam",withExtension:"dmg",subdirectory:"Payload") != nil
    }
    var busy: Bool { state == .working || waiting }
    var waiting: Bool { if case .waiting = state { return true }; return false }

    func start() {
        guard !busy else { return }
        state = .working
        step = 0
        installedApp = nil
        detail = "앱 서명과 설치 파일을 확인하고 있어요."
        let source = Bundle.main.bundleURL
        Task {
            do {
                let app = try await Task.detached(priority:.userInitiated) {
                    try AppLocation.prepareForSetup(from:source)
                }.value
                runInstaller(at:app)
            } catch { state = .failed(error.localizedDescription) }
        }
    }

    private func runInstaller(at app:URL) {
        installedApp = app
        let file = app.appendingPathComponent("Contents/Resources/desktop.zsh")
        let task = Process(), output = Pipe(), answers = Pipe()
        task.executableURL = URL(fileURLWithPath:"/bin/zsh")
        task.arguments = ["-f", file.path, "--install"]
        var environment = ProcessInfo.processInfo.environment
        environment["HOME"] = FileManager.default.homeDirectoryForCurrentUser.path
        runtimeResources = nil
        if !Self.bundled {
            // The signed installer creates this private directory and removes it on exit.
            let root = FileManager.default.temporaryDirectory
            let name = "GameBridge." + UUID().uuidString.prefix(8)
            environment["TMPDIR"] = root.path
            task.arguments?.append(String(name))
            runtimeResources = root.appendingPathComponent(String(name)).appendingPathComponent("kit/Contents/Resources")
        }
        task.environment = environment
        task.standardOutput = output
        task.standardError = output
        task.standardInput = answers
        process = task
        input = answers.fileHandleForWriting
        pending.removeAll()
        issue = nil
        do { try task.run() }
        catch { state = .failed(error.localizedDescription); process = nil; input = nil; return }
        // One serial reader preserves line order across split and multibyte UTF-8 writes.
        DispatchQueue.global(qos:.userInitiated).async { [weak self] in
            let reader = output.fileHandleForReading
            while true {
                let chunk = reader.availableData
                if chunk.isEmpty { break }
                DispatchQueue.main.async { self?.consume(chunk) }
            }
            task.waitUntilExit()
            let status = task.terminationStatus
            DispatchQueue.main.async { self?.finish(status) }
        }
    }

    private func consume(_ data: Data) {
        pending.append(data)
        while let end = pending.firstIndex(of:10) {
            let line = String(decoding:pending[..<end],as:UTF8.self).trimmingCharacters(in:.whitespacesAndNewlines)
            pending.removeSubrange(...end)
            if line.hasPrefix("GB_LINK ") {
                let fields = line.split(separator:" ")
                guard fields.count == 3, step == 4, let installedApp,
                      AppLocation.installedCopy(of:Bundle.main.bundleURL)?.path == installedApp.path else {
                    issue = "설치 도중 GameBridge가 변경됐어요. 앱을 다시 열어 주세요."
                    try? input?.close()
                    return
                }
                detail = "내장 Proton-ish로 Steam 사본과 Highball을 연결하고 있어요."
                Task {
                    do {
                        try await ProtonKit.link(install:fields[1] == "1",register:fields[2] == "1",
                                                 resources:runtimeResources,installedApp:installedApp)
                        try input?.write(contentsOf:Data("linked\n".utf8))
                    } catch {
                        issue = error.localizedDescription
                        try? input?.close()
                    }
                }
            } else if line.hasPrefix("GB_NEXT ") {
                state = .waiting(String(line.dropFirst(8)))
            } else if line.hasPrefix("설치 중단") {
                if issue == nil { issue = line }
            } else if let index = (1...5).first(where:{ line.hasPrefix("[\($0)/5]") }) {
                step = index
                detail = String(line.dropFirst(6))
            } else if line.hasPrefix("✓ 설치 완료") {
                detail = "GameBridge에서 플레이할 게임을 선택하세요."
            } else if line.hasPrefix("progress ") {
                let fields = line.split(separator:" ")
                if fields.count == 4, let have = Double(fields[2]), let total = Double(fields[3]), total > 0 {
                    detail = "\(fields[1]) 준비 중 · \(Int(have / total * 100))%"
                }
            } else if !line.isEmpty && line.first?.isASCII == false && !line.hasPrefix("✓") {
                detail = line
            }
        }
    }
    private func finish(_ code:Int32) {
        input = nil
        process = nil
        if code == 0 && step == 5 && MacSteam.enabled && MacSteam.engineInstalled {
            state = .done
        } else {
            state = .failed(issue ?? "설치를 마치지 못했어요. \(detail) 디스크 공간과 인터넷 연결을 확인한 후 다시 시도하세요.")
        }
    }
    func proceed() {
        guard waiting else { return }
        state = .working
        do { try input?.write(contentsOf:Data("continue\n".utf8)) }
        catch { try? input?.close() }
    }
    func cancelWait() {
        guard waiting else { return }
        try? input?.close()
        state = .working
    }
}

struct SetupView: View {
    @ObservedObject var model: Model
    @StateObject private var session = SetupSession()
    @Environment(\.dismiss) private var dismiss
    private var complete: Bool { session.state == .done }
    private var heading: String {
        switch session.state {
        case .ready: return "게임 실행 환경 설치"
        case .working: return "설치 중"
        case .waiting: return "확인이 필요해요"
        case .failed: return "설치를 마치지 못했어요"
        case .done: return "플레이할 준비가 됐어요"
        }
    }
    var body: some View {
        VStack(alignment:.leading,spacing:18) {
            HStack(spacing:14) {
                Image(nsImage:NSApp.applicationIconImage).resizable().frame(width:54,height:54)
                VStack(alignment:.leading,spacing:3) {
                    Text("GameBridge").font(.callout.bold()).foregroundStyle(mint)
                    Text(heading).font(.title2.bold())
                }
                Spacer()
                if session.state == .working { ProgressView().controlSize(.small) }
            }
            VStack(spacing:0) {
                ForEach(SetupSession.steps.indices,id:\.self) { i in
                    let done = complete || i+1 < session.step
                    let current = !complete && i+1 == session.step
                    HStack(spacing:12) {
                        Image(systemName:done ? "checkmark.circle.fill" : "\(i+1).circle")
                            .font(.system(size:17)).foregroundStyle(done || current ? mint : .secondary)
                        Text(SetupSession.steps[i]).fontWeight(current ? .bold : .medium)
                        Spacer()
                        if current { Text(session.waiting ? "확인 대기" : "진행 중").font(.caption).foregroundStyle(mint) }
                    }.padding(.horizontal,16).frame(height:34)
                     .background(current ? mint.opacity(0.08) : .clear)
                }
            }.background(.white.opacity(0.055),in:RoundedRectangle(cornerRadius:12))
            Group {
                switch session.state {
                case .ready:
                    if !FileManager.default.fileExists(atPath:AppLocation.destination().path) {
                        Text("먼저 사용자 응용 프로그램 폴더에 GameBridge를 복사합니다.")
                    }
                    Text(SetupSession.bundled
                         ? "내장 Proton-ish가 Steam 사본과 Highball Wine 11을 연결합니다. Steam 업데이트와 로그인에는 인터넷이 필요해요."
                         : "내장 Proton-ish가 Steam과 Highball을 확인하고 필요한 파일만 내려받아요.")
                    Text("Steam 사본을 연결하면 마이크, 화면 녹화, 손쉬운 사용, 입력 권한이 초기화될 수 있어요. 설치 전 게임을 저장하고 Steam을 종료하세요.")
                        .foregroundStyle(.secondary)
                case .waiting(let prompt):
                    Text(prompt).fontWeight(.semibold)
                case .failed(let message):
                    Text(message).foregroundStyle(.orange).textSelection(.enabled)
                case .working:
                    if session.step == 4 {
                        Text("전용 Steam 사본을 설정합니다. macOS가 앱 관리 권한을 요청할 수 있어요.")
                    } else if session.step == 2 {
                        Text("Steam이 열리면 업데이트와 로그인을 마치고 ⌘Q로 종료하세요.")
                    }
                    Text(session.detail).foregroundStyle(.secondary)
                case .done:
                    Text(session.detail)
                }
            }.fixedSize(horizontal:false,vertical:true).font(.callout).lineSpacing(3)
            HStack {
                if session.waiting { Button("중단") { session.cancelWait() } }
                if !session.busy && !complete { Button("나중에") { dismiss() }.keyboardShortcut(.cancelAction) }
                Spacer()
                switch session.state {
                case .ready, .failed:
                    Button(session.state == .ready ? "설치 시작" : "다시 시도") { session.start() }
                        .buttonStyle(ActionStyle(prominent:true))
                case .waiting:
                    Button("계속") { session.proceed() }.buttonStyle(ActionStyle(prominent:true))
                case .working: EmptyView()
                case .done:
                    Button("내 게임 열기") { model.useMac = true; model.refresh(force:true); dismiss() }
                        .buttonStyle(ActionStyle(prominent:true))
                }
            }
        }
        .padding(26).frame(width:482)
        .background(Color(red:0.085,green:0.097,blue:0.123))
        .interactiveDismissDisabled(session.busy)
    }
}
