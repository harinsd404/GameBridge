// Adapter for Proton-ish v1.0.87. Built with its Swift sources under GPLv3.
import Foundation
import SwiftUI
import os

// Detached upstream setup tasks resolve resources through Bundle.module too.
// Only the installer uses this short-lived, verified resource bundle.
private let installationResources = OSAllocatedUnfairLock<Bundle?>(initialState:nil)

extension Bundle {
    static var module: Bundle {
        if let kit = installationResources.withLock({ $0 }) { return kit }
        guard let url = Bundle.main.url(forResource:"NotProtonApp_NotProtonApp",withExtension:"bundle"),
              let bundle = Bundle(url:url) else { return .main }
        return bundle
    }
}
public enum ProtonKit {
    public static var version: String { AppVersion.bundled }
    private static var target: URL { SupportPaths.applicationSupport.appending(path:"GameBridge/Client/Steam.app") }
    public static func validate(requireRuntime:Bool = false) throws {
        guard AppVersion.bundled == "1.0.87", SupportPaths.Steam.app == target,
              Bundle.module != Bundle.main else { throw problem("내장 구성 요소를 확인할 수 없습니다.") }
        if requireRuntime || Bundle.module.url(forResource:"payload",withExtension:nil) != nil {
            _ = try InstallPayload.locate()
            _ = try BridgePayload.locate()
        }
        _ = try PayloadManifest.bundled()
        _ = try ValvePackageManifest.bundled()
    }
    private static func useResources(_ root:URL) throws {
        let url = root.appendingPathComponent("NotProtonApp_NotProtonApp.bundle")
        guard let bundle = Bundle(url:url) else { throw problem("Proton-ish 구성 요소가 없습니다.") }
        installationResources.withLock { $0 = bundle }
    }
    public static func checkSetup(at root:URL) throws {
        try useResources(root)
        defer { installationResources.withLock { $0 = nil } }
        try validate(requireRuntime:true)
    }
    private static func problem(_ text: String) -> StepFailure { StepFailure(step:"Proton-ish",detail:text) }

    // Only pass through the recovery entry point used by Steam.
    public static func handleRebuild() {
        guard CommandLine.arguments.dropFirst().first == RebuildPrefixCommand.flag else { return }
        _ = setsid()
        let args = Array(CommandLine.arguments.dropFirst(2))
        if RebuildProgressCommand.requested { RebuildProgressCommand.run(args) }
        do { try RebuildPrefixCommand.run(args); exit(0) }
        catch { FileHandle.standardError.write(Data((error.localizedDescription + "\n").utf8)); exit(1) }
    }
    @MainActor public static func link(install: Bool, register: Bool, resources:URL?, installedApp:URL) async throws {
        guard install || register else { return }
        if let resources { try useResources(resources) }
        defer { installationResources.withLock { $0 = nil } }
        try validate(requireRuntime:true)
        let fm = FileManager.default
        guard target.standardizedFileURL.path == target.resolvingSymlinksInPath().path,
              Bundle(url:target)?.bundleIdentifier == "com.valvesoftware.steam",
              !SteamBundle.isRunning else { throw problem("Steam을 완전히 종료하고 전용 사본을 확인하세요.") }
        let engine = await Task.detached { HighballSource.discover().first { $0.id == "x64-crossover26.3-r29" && $0.isUsable } }.value
        guard !register || engine != nil else { throw problem("Highball Wine 11 r29를 찾지 못했습니다.") }
        let state = SystemStatus()
        // Do not trigger the standalone UI's housekeeping or automatic CrossOver setup.
        state.refreshAfterRun = { _ in }
        if install {
            guard fm.fileExists(atPath:target.appending(path:"Contents/Info.plist").path) else {
                throw problem("Steam 사본을 먼저 준비하세요.")
            }
            await state.requestInstall()
            if let error = state.failure { throw problem(error) }
            guard state.pendingConfirmation == nil, state.outcome != nil else {
                throw problem("Steam 연결을 완료하지 못했습니다.")
            }
            // Steam must be able to find the rebuild command after the launch
            // volume disappears. The upstream installer only knows Bundle.main.
            if Bundle.main.bundleURL.standardizedFileURL.path != installedApp.standardizedFileURL.path {
                try RebuildPrefixCommand.recordExecutable(installedApp.appending(path:"Contents/MacOS/GameBridge"),
                                                         in:SupportPaths.support)
            }
        }
        if register, let engine {
            await state.setUpHighball(engine)
            if let error = state.failure { throw problem(error) }
            guard state.outcome != nil else { throw problem("Highball을 등록하지 못했습니다.") }
        }
    }

    public static var isDefault: Bool { DefaultTool.request()?.hasPrefix("protonish-highball-") == true }
    public static var rumble: Bool { OffSwitch.isEnabled(marker:SupportPaths.rumbleOff) }
    public static var input: Bool { OffSwitch.isEnabled(marker:SupportPaths.inputgenOff) }
    public static func setRumble(_ on:Bool) throws { try OffSwitch.set(on,marker:SupportPaths.rumbleOff) }
    public static func setInput(_ on:Bool) throws { try OffSwitch.set(on,marker:SupportPaths.inputgenOff) }
    public static func setDefault(_ on:Bool) throws {
        guard let tool = DefaultTool.highballTool(installed:RunnerStore.installedBuilds()) else {
            throw problem("Highball 등록 상태를 확인하세요.")
        }
        if on { try DefaultTool.set(tool) } else if isDefault { try DefaultTool.clear() }
    }
}

public struct ProtonTools: View {
    @State private var prefixes = PrefixesModel()
    @State private var plugins = PluginsModel(config:SupportPaths.configPlugins)
    public let selection: Int
    public init(selection:Int) { self.selection = selection }
    public var body: some View {
        NavigationStack {
            switch selection {
            case 1: PrefixesView()
            case 2: BackupsView()
            default: PluginsView()
            }
        }
        .environment(prefixes).environment(plugins)
        .interactiveDismissDisabled(prefixes.isBusy || plugins.isLoading)
    }
}
