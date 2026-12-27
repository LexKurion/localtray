import XCTest
@testable import LocalTrayCore

final class LocalTrayCoreTests: XCTestCase {
    func testParseProcessListDetectsAIAndMCPWorkloads() {
        let sample = """
          101   4096 01:12 /usr/libexec/logd
          202 204800 00:45 /opt/homebrew/bin/ollama
          303  51200 00:10 /usr/local/bin/node
          404  24576 00:05 /Applications/LocalTray.app/LocalTray
        """
        let args = """
          101 /usr/libexec/logd
          202 ollama serve
          303 node /app/mcp-safeproxy.js
          404 LocalTray
        """
        let procs = ProcessMonitor.parseProcessList(sample, arguments: args)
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

    func testMatchesExecutableOrScriptNameOnly() {
        let rows: [(comm: String, args: String)] = [
            ("/usr/bin/vim", "vim /Users/a/.claude/CLAUDE.md"),
            ("/usr/local/bin/node", "node /app/index.js --root /Users/a/.claude"),
            ("/Applications/LM Studio.app/Contents/MacOS/LM Studio", "/Applications/LM Studio.app/Contents/MacOS/LM Studio"),
            ("/usr/local/bin/node", "node /n/node_modules/@modelcontextprotocol/server-filesystem/dist/index.js /tmp"),
            ("npm exec @modelcontextprotocol/server-memory", "npm exec @modelcontextprotocol/server-memory"),
            ("/Users/a/.local/share/claude/versions/2.1.0", "claude --resume"),
            ("/usr/local/bin/node", "node /Volumes/D/My Code/mcp-server.js"),
            ("/opt/homebrew/bin/python3.12", "python3.12 -m mlx_lm.server"),
            ("/Apps/Codex Helper Tools/MacOS/Updater", "/Apps/Codex Helper Tools/MacOS/Updater"),
        ]
        let comms = rows.enumerated().map { "\($0.offset + 10) 100 00:01 \($0.element.comm)" }.joined(separator: "\n")
        let args = rows.enumerated().map { "\($0.offset + 10) \($0.element.args)" }.joined(separator: "\n")
        let found = ProcessMonitor.parseProcessList(comms, arguments: args)
        XCTAssertEqual(found.map(\.id).sorted(), [12, 13, 14, 15, 16, 17])
        XCTAssertEqual(found.first { $0.id == 12 }?.name, "LM Studio")
    }

    func testStopRequiresTheSameProcess() {
        func proc(_ command: String, _ elapsed: String) -> AIProcess {
            AIProcess(id: 50, name: "node", kind: "MCP Server", memoryMB: 1, elapsed: elapsed, commandSummary: command)
        }
        let listed = proc("node mcp-server.js", "59:00")
        XCTAssertTrue(ProcessMonitor.isSameProcess(listed, proc("node mcp-server.js", "01:00:05")))
        XCTAssertFalse(ProcessMonitor.isSameProcess(listed, proc("node other.js", "01:00:05")))
        XCTAssertFalse(ProcessMonitor.isSameProcess(listed, proc("node mcp-server.js", "00:03")))
    }

    func testMCPConfigAuditCountsClaudeCodeProjectServers() throws {
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("localtray-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmp) }

        let json = "{\"projects\": {\"/a\": {\"mcpServers\": {\"docs\": {}, \"db\": {}}}, \"/b\": {}}}"
        try json.data(using: .utf8)!.write(to: tmp.appendingPathComponent(".claude.json"))

        XCTAssertEqual(MCPConfigAudit.discover(homeDirectory: tmp).map(\.count), [2])
    }
}
