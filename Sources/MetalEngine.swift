import CryptoKit
import Foundation

/// Proton-ish plugin for a single engine build and a single title. Never edits
/// a Steam launch option or the original Highball installation.
struct MetalEngine {
    let home: URL
    let module: URL?
    let meter: Bool
    init(home:URL = FileManager.default.homeDirectoryForCurrentUser,
         meter:Bool = false,
         module:URL? = Bundle.main.url(forResource:"winemetal",withExtension:"so",subdirectory:"Metal")) {
        self.home = home
        self.meter = meter
        self.module = meter ? Bundle.main.url(forResource:"FrameMeter",withExtension:"so",subdirectory:"Metal") : module
    }
    private let fm = FileManager.default
    static let build = "x64-crossover26.3-r29"
    private let key = "windows NOTPROTON_GAMEBRIDGE_REPO"
    private var support: URL { home.appendingPathComponent("Library/Application Support") }
    private var directory:URL { support.appendingPathComponent(meter ? "GameBridge/Meter-r29" : "GameBridge/Metal-r29") }
    private var original:URL { support.appendingPathComponent("Highball/engines/\(Self.build)/renderers/dxmt/wine") }
    private var defaults:URL { support.appendingPathComponent("protonish/plugin-defaults") }
    private var config:URL { home.appendingPathComponent(".config/protonish/plugins/90-gamebridge-repo.conf") }
    private let body = """
    [NOTPROTON_GAMEBRIDGE_REPO]
    label = GameBridge Metal (R.E.P.O.)
    apps = 3241660
    tools = protonish-highball-x64-crossover26.3-r29
    graphics_backends = auto dxmt
    requires = Library/Application Support/GameBridge/Metal-r29/wine/x86_64-unix/winemetal.so
    env = WINEDLLPATH_PREPEND=~/Library/Application Support/GameBridge/Metal-r29/wine

    """
    private func read(_ url: URL) throws -> String? {
        do {
            let attributes = try fm.attributesOfItem(atPath:url.path)
            guard attributes[.type] as? FileAttributeType == .typeRegular,
                  let size = attributes[.size] as? NSNumber, size.intValue < 65536 else {
                throw CocoaError(.fileReadNoPermission)
            }
            return try String(contentsOf:url,encoding:.utf8)
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile || error.code == .fileNoSuchFile {
            return nil
        }
    }
    var enabled: Bool {
        (try? read(config)) == body &&
        (try? read(defaults))?.components(separatedBy:"\n").contains(key) == true &&
        fm.fileExists(atPath:directory.appendingPathComponent("wine/x86_64-unix/winemetal.so").path)
    }
    var supported: Bool {
        module != nil && fm.fileExists(atPath:original.appendingPathComponent("x86_64-unix/winemetal.so").path)
    }
    private func verify(_ url: URL, _ hash:String) throws {
        let data = try Data(contentsOf:url,options:.mappedIfSafe)
        guard SHA256.hash(data:data).map({String(format:"%02x",$0)}).joined() == hash else {
            throw CocoaError(.fileReadCorruptFile)
        }
    }
    func stageMeter() throws {
        guard meter, let module else { throw CocoaError(.fileReadNoSuchFile) }
        let current = directory.appendingPathComponent("wine/x86_64-unix/winemetal.so")
        if try read(directory.appendingPathComponent(".gamebridge")) == body,
           fm.contentsEqual(atPath:module.path,andPath:current.path) { return }
        try stage()
    }
    private func stage() throws {
        guard let module else { throw CocoaError(.fileReadNoSuchFile) }
        let parent = directory.deletingLastPathComponent()
        try fm.createDirectory(at:parent,withIntermediateDirectories:true)
        let tmp = parent.appendingPathComponent(UUID().uuidString)
        try fm.createDirectory(at:tmp,withIntermediateDirectories:false)
        defer { try? fm.removeItem(at:tmp) }
        let wine = tmp.appendingPathComponent("wine")
        try fm.copyItem(at:original,to:wine)
        let unix = wine.appendingPathComponent("x86_64-unix")
        let lib = unix.appendingPathComponent("winemetal.so")
        try verify(lib,"3d5cc9c4b8e5c9f5c12407d4726c5d93fc70535a43590a9c4799d7e00849fd5d")
        try verify(wine.appendingPathComponent("x86_64-windows/winemetal.dll"),"79b5fda6a25223729c5b6a41f3e9c2320550bd040fe1ed730a89f84426cc75e8")
        try verify(wine.appendingPathComponent("x86_64-windows/d3d11.dll"),"3d9452127d7cccf29f4dc80fac636e84aeccaa9a7936368b81292bf68c836b87")
        try fm.moveItem(at:lib,to:unix.appendingPathComponent("HighballMetal.dylib"))
        try fm.copyItem(at:module,to:lib)
        try Data(body.utf8).write(to:tmp.appendingPathComponent(".gamebridge"))
        if fm.fileExists(atPath:directory.path) {
            guard try read(directory.appendingPathComponent(".gamebridge")) == body,
                  try fm.attributesOfItem(atPath:directory.path)[.type] as? FileAttributeType == .typeDirectory
            else { throw CocoaError(.fileWriteFileExists) }
            _ = try fm.replaceItemAt(directory,withItemAt:tmp)
        } else { try fm.moveItem(at:tmp,to:directory) }
    }

    func setEnabled(_ on:Bool) throws {
        guard !meter else { throw CocoaError(.fileWriteNoPermission) }
        let prior = try read(config)
        let old = try read(defaults)
        guard prior == nil || prior == body else { throw CocoaError(.fileWriteFileExists) }
        let existing = old ?? ""
        if on {
            try stage()
            try fm.createDirectory(at:config.deletingLastPathComponent(),withIntermediateDirectories:true)
        }
        guard try read(config) == prior, try read(defaults) == old else { throw CocoaError(.fileWriteFileExists) }
        if on && prior == nil {
            try Data(body.utf8).write(to:config,options:.withoutOverwriting)
        }
        var lines = existing.components(separatedBy:"\n").filter { $0 != key }
        if on { lines.insert(key,at:0) }
        let next = lines.joined(separator:"\n")
        if next != existing {
            if next.isEmpty { try fm.removeItem(at:defaults) }
            else { try Data(next.utf8).write(to:defaults,options:old == nil ? .withoutOverwriting : .atomic) }
        }
        if !on && prior == body { try fm.removeItem(at:config) }
    }
}
