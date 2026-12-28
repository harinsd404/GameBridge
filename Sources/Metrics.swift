import Foundation
import IOKit
import Darwin

struct FrameSample:Equatable {
    static let directory = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Caches/local.gamebridge.launcher/Frames")
    let pid:Int32
    let average:Double
    let p95:Double
    let time:Date
    var fps:Double { 1000 / average }
    static func latest(_ id:UInt32, at root:URL = directory, now:Date = Date()) -> FrameSample? {
        let file = root.appendingPathComponent("\(id).txt")
        guard let values = try? file.resourceValues(forKeys:[.isRegularFileKey,.isSymbolicLinkKey,.fileSizeKey,.contentModificationDateKey]),
              values.isRegularFile == true, values.isSymbolicLink != true, (values.fileSize ?? 1000) < 128,
              let date = values.contentModificationDate, (0...4).contains(now.timeIntervalSince(date)),
              let raw = try? String(contentsOf:file,encoding:.utf8) else { return nil }
        let parts = raw.split(whereSeparator:\.isWhitespace)
        guard parts.count == 3, let pid = Int32(parts[0]), pid > 0,
              let mean = Int(parts[1]), let high = Int(parts[2]),
              (1...3_000_000).contains(mean), (1...3_000_000).contains(high) else { return nil }
        return FrameSample(pid:pid,average:Double(mean)/1000,p95:Double(high)/1000,time:date)
    }
}

struct HardwareReading {
    var gpu:Double?
    var ram:Double?
    var cpu:Double?
    var thermal = ""
    var frames = [UInt32:FrameSample]()
}

actor HardwareSampler {
    private var last:(UInt64,UInt64)?
    func read(_ ids:[UInt32]) -> HardwareReading {
        var value = HardwareReading()
        let host = mach_host_self()
        defer { mach_port_deallocate(mach_task_self_,host) }
        var stats = host_cpu_load_info_data_t()
        var n = mach_msg_type_number_t(MemoryLayout.size(ofValue:stats)/4)
        let result = withUnsafeMutablePointer(to:&stats) { ptr in
            ptr.withMemoryRebound(to:integer_t.self,capacity:Int(n)) { host_statistics(host,HOST_CPU_LOAD_INFO,$0,&n) }
        }
        if result == KERN_SUCCESS {
            let ticks = stats.cpu_ticks
            let busy = UInt64(ticks.0) + UInt64(ticks.1) + UInt64(ticks.3)
            let total = busy + UInt64(ticks.2)
            if let (b,t) = last, total > t, busy >= b { value.cpu = min(100,100 * Double(busy-b)/Double(total-t)) }
            last = (busy,total)
        }
        var vm = vm_statistics64_data_t()
        n = mach_msg_type_number_t(MemoryLayout.size(ofValue:vm)/4)
        let status = withUnsafeMutablePointer(to:&vm) { ptr in
            ptr.withMemoryRebound(to:integer_t.self,capacity:Int(n)) { host_statistics64(host,HOST_VM_INFO64,$0,&n) }
        }
        if status == KERN_SUCCESS {
            let pages = UInt64(vm.active_count) + UInt64(vm.wire_count) + UInt64(vm.compressor_page_count)
            value.ram = Double(pages) * Double(vm_kernel_page_size) / 1_073_741_824
        }
        let service = IOServiceGetMatchingService(kIOMainPortDefault,IOServiceMatching("IOAccelerator"))
        if service != 0 {
            defer { IOObjectRelease(service) }
            if let dict = IORegistryEntryCreateCFProperty(service,"PerformanceStatistics" as CFString,kCFAllocatorDefault,0)?.takeRetainedValue() as? [String:Any],
               let number = dict["Device Utilization %"] as? NSNumber, (0...100).contains(number.doubleValue) {
                value.gpu = number.doubleValue
            }
        }
        switch ProcessInfo.processInfo.thermalState {
        case .nominal: value.thermal = "정상"
        case .fair: value.thermal = "따뜻함"
        case .serious: value.thermal = "높음"
        case .critical: value.thermal = "매우 높음"
        @unknown default: value.thermal = "확인 불가"
        }
        for id in ids { value.frames[id] = FrameSample.latest(id) }
        return value
    }
}
