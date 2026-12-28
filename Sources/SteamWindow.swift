import AppKit

enum SteamWindow {
    // Wine labels all processes "wine". Restrict matching to this launcher's runtime.
    @MainActor
    static func bringForward() {
        let clients = NSWorkspace.shared.runningApplications.filter {
            $0.executableURL?.standardizedFileURL == Runtime.wine.standardizedFileURL && !$0.isTerminated
        }
        guard !clients.isEmpty else { return }
        let ps = Process()
        let pipe = Pipe()
        ps.executableURL = URL(fileURLWithPath: "/bin/ps")
        ps.arguments = ["-p",clients.map { String($0.processIdentifier) }.joined(separator:","), "-o","pid=,comm="]
        ps.standardOutput = pipe
        ps.standardError = FileHandle.nullDevice
        guard (try? ps.run()) != nil else { return }
        let text = String(decoding:pipe.fileHandleForReading.readDataToEndOfFile(), as:UTF8.self)
        for line in text.split(separator:"\n") {
            let parts = line.split(maxSplits:1,whereSeparator:{ $0.isWhitespace })
            guard parts.count == 2, let pid = Int32(parts[0]),
                  let client = clients.first(where:{ $0.processIdentifier == pid }) else { continue }
            let command = parts[1].trimmingCharacters(in:.whitespaces).lowercased()
            if command == "c:\\program files (x86)\\steam\\steam.exe" || command == Runtime.steam.appendingPathComponent("steam.exe").path.lowercased() {
                _ = client.activate(options:[.activateAllWindows])
                break
            }
        }
    }
}
