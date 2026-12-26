import Foundation

public enum DiagnosticsReport {
    public static func format(metrics: SystemMetrics, processes: [AIProcess], configs: [MCPServerSummary]) -> String {
        var lines: [String] = []
        lines.append("# LocalTray Diagnostics")
        lines.append(String(format: "- Memory: %.1f / %.1f GB (%@)", metrics.usedGB, metrics.totalGB, metrics.pressureLabel))
        lines.append("- CPU Cores: \(metrics.cpuCount)")
        lines.append("- Active AI/MCP Processes: \(processes.count)")
        for p in processes.prefix(12) {
            lines.append(String(format: "  - [%@] %@ (PID %d · %.0f MB · %@)", p.kind, p.name, p.id, p.memoryMB, p.elapsed))
        }
        let totalConfigured = configs.reduce(0) { $0 + $1.count }
        lines.append("- Configured MCP Servers: \(totalConfigured) across \(configs.count) client(s)")
        for c in configs {
            lines.append("  - \(c.client): \(c.count)")
        }
        return lines.joined(separator: "\n") + "\n"
    }
}
