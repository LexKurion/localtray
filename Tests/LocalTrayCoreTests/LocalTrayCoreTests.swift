import XCTest
@testable import LocalTrayCore

final class LocalTrayCoreTests: XCTestCase {
    func testParseProcessListDetectsAIAndMCPWorkloads() {
        let sample = """
          101   4096 01:12 /usr/libexec/logd /usr/libexec/logd
          202 204800 00:45 /opt/homebrew/bin/ollama ollama serve
          303  51200 00:10 /usr/local/bin/node node /app/mcp-safeproxy.js
          404  24576 00:05 /Applications/LocalTray.app/LocalTray LocalTray
        """
        let procs = ProcessMonitor.parseProcessList(sample)
        XCTAssertEqual(procs.count, 2)
        XCTAssertEqual(procs[0].id, 202)
        XCTAssertEqual(procs[0].kind, "Local LLM")
        XCTAssertEqual(procs[1].id, 303)
        XCTAssertEqual(procs[1].kind, "MCP Proxy")
    }

    func testSystemMetricsReturnsPositiveHardwareValues() {
        let m = SystemMetrics.current()
        XCTAssertGreaterThan(m.totalMemoryBytes, 0)
        XCTAssertGreaterThan(m.cpuCount, 0)
        XCTAssertTrue((0.0...1.0).contains(m.usedFraction))
    }

    func testMCPConfigAuditDiscoversServersFromTempHome() throws {
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("localtray-\(UUID().uuidString)")
        let cursorDir = tmp.appendingPathComponent(".cursor")
        try FileManager.default.createDirectory(at: cursorDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmp) }

        let json = "{\"mcpServers\": {\"docs\": {\"command\": \"npx\"}, \"db\": {\"command\": \"node\"}}}"
        try json.data(using: .utf8)!.write(to: cursorDir.appendingPathComponent("mcp.json"))

        let configs = MCPConfigAudit.discover(homeDirectory: tmp)
        XCTAssertEqual(configs.count, 1)
        XCTAssertEqual(configs[0].client, "Cursor")
        XCTAssertEqual(configs[0].count, 2)
    }

    func testDiagnosticsReportFormatsSummary() {
        let m = SystemMetrics(totalMemoryBytes: 17_179_869_184, usedMemoryBytes: 8_589_934_592, cpuCount: 10)
        let p = [AIProcess(id: 99, name: "ollama", kind: "Local LLM", memoryMB: 512, elapsed: "02:00", commandSummary: "ollama serve")]
        let c = [MCPServerSummary(client: "Cursor", count: 3, path: "mcp.json")]
        let text = DiagnosticsReport.format(metrics: m, processes: p, configs: c)
        XCTAssertTrue(text.contains("# LocalTray Diagnostics"))
        XCTAssertTrue(text.contains("ollama"))
        XCTAssertTrue(text.contains("Cursor: 3"))
    }
}
