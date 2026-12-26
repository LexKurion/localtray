import Foundation
import Darwin

public struct SystemMetrics: Sendable, Equatable {
    public let totalMemoryBytes: UInt64
    public let usedMemoryBytes: UInt64
    public let cpuCount: Int

    public init(totalMemoryBytes: UInt64, usedMemoryBytes: UInt64, cpuCount: Int) {
        self.totalMemoryBytes = totalMemoryBytes
        self.usedMemoryBytes = usedMemoryBytes
        self.cpuCount = cpuCount
    }

    public var usedFraction: Double {
        guard totalMemoryBytes > 0 else { return 0 }
        return min(1.0, max(0.0, Double(usedMemoryBytes) / Double(totalMemoryBytes)))
    }

    public var totalGB: Double { Double(totalMemoryBytes) / 1_073_741_824.0 }
    public var usedGB: Double { Double(usedMemoryBytes) / 1_073_741_824.0 }

    public var pressureLabel: String {
        switch usedFraction {
        case ..<0.65: return "Healthy"
        case ..<0.85: return "Elevated"
        default: return "High"
        }
    }

    public static func current() -> SystemMetrics {
        let info = ProcessInfo.processInfo
        let total = info.physicalMemory
        let cpus = info.activeProcessorCount

        var stats = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64_data_t>.stride / MemoryLayout<integer_t>.stride)
        let host = mach_host_self()
        var pageSize: vm_size_t = 0
        host_page_size(host, &pageSize)

        let kr = withUnsafeMutablePointer(to: &stats) { ptr in
            ptr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { intPtr in
                host_statistics64(host, HOST_VM_INFO64, intPtr, &count)
            }
        }
        let used: UInt64
        if kr == KERN_SUCCESS {
            let active = UInt64(stats.active_count) + UInt64(stats.wire_count) + UInt64(stats.compressor_page_count)
            used = min(total, active * UInt64(pageSize))
        } else {
            used = 0
        }
        return SystemMetrics(totalMemoryBytes: total, usedMemoryBytes: used, cpuCount: cpus)
    }
}
