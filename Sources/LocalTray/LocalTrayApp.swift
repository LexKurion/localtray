import SwiftUI
import AppKit
import LocalTrayCore

@MainActor
final class TrayState: ObservableObject {
    @Published var metrics = SystemMetrics.current()
    @Published var processes: [AIProcess] = []
    @Published var configs: [MCPServerSummary] = []

    init() {
        refresh()
    }

    func refresh() {
        metrics = SystemMetrics.current()
        processes = ProcessMonitor.snapshot()
        configs = MCPConfigAudit.discover()
    }

    func stop(_ proc: AIProcess) {
        _ = ProcessMonitor.stopProcess(proc)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in
            self?.refresh()
        }
    }

    func copyDiagnostics() {
        let report = DiagnosticsReport.format(metrics: metrics, processes: processes, configs: configs)
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(report, forType: .string)
    }
}

@main
struct LocalTrayApp: App {
    @StateObject private var state = TrayState()

    var body: some Scene {
        MenuBarExtra("LocalTray", systemImage: "cpu.fill") {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("LocalTray")
                            .font(.headline)
                        Text("Apple Silicon AI & MCP Monitor")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("Refresh") { state.refresh() }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                }

                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Unified Memory")
                            .font(.caption.weight(.semibold))
                        Spacer()
                        Text(String(format: "%.1f / %.1f GB (%@)", state.metrics.usedGB, state.metrics.totalGB, state.metrics.pressureLabel))
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    ProgressView(value: state.metrics.usedFraction)
                }
                .padding(10)
                .background(.quaternary.opacity(0.45), in: RoundedRectangle(cornerRadius: 10))

                let totalMCP = state.configs.reduce(0) { $0 + $1.count }
                HStack {
                    Label("\(state.processes.count) active AI/MCP", systemImage: "waveform.path.ecg")
                    Spacer()
                    Label("\(totalMCP) MCP configured", systemImage: "square.grid.2x2")
                }
                .font(.caption)
                .foregroundStyle(.secondary)

                Divider()

                if state.processes.isEmpty {
                    Text("No active Ollama, MLX, Claude, Codex, or MCP processes detected.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    ScrollView {
                        VStack(spacing: 6) {
                            ForEach(state.processes.prefix(8)) { proc in
                                HStack(spacing: 8) {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(proc.name)
                                            .font(.caption.weight(.semibold))
                                        Text(String(format: "%@ · PID %d · %.0f MB", proc.kind, proc.id, proc.memoryMB))
                                            .font(.caption2.monospacedDigit())
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Button("Stop") { state.stop(proc) }
                                        .buttonStyle(.bordered)
                                        .controlSize(.mini)
                                        .tint(.red)
                                }
                                .padding(8)
                                .background(.quaternary.opacity(0.35), in: RoundedRectangle(cornerRadius: 8))
                            }
                        }
                    }
                    .frame(maxHeight: 200)
                }

                Divider()

                HStack {
                    Button("Copy Diagnostics") { state.copyDiagnostics() }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                    Spacer()
                    Button("Quit") { NSApplication.shared.terminate(nil) }
                        .buttonStyle(.plain)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(14)
            .frame(width: 320)
            .onAppear { state.refresh() }
            .onReceive(Timer.publish(every: 5, on: .main, in: .common).autoconnect()) { _ in state.refresh() }
        }
        .menuBarExtraStyle(.window)
    }
}
