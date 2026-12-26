import Foundation
import Darwin

public struct AIProcess: Identifiable, Sendable, Equatable {
    public let id: Int32
    public let name: String
    public let kind: String
    public let memoryMB: Double
    public let elapsed: String
    public let commandSummary: String

    public init(id: Int32, name: String, kind: String, memoryMB: Double, elapsed: String, commandSummary: String) {
        self.id = id
        self.name = name
        self.kind = kind
        self.memoryMB = memoryMB
        self.elapsed = elapsed
        self.commandSummary = commandSummary
    }
}

public enum ProcessMonitor {
    private static let patterns: [(token: String, label: String)] = [
        ("ollama", "Local LLM"),
        ("lmstudio", "Local LLM"),
        ("mlx_lm", "MLX Model"),
        ("lexkurionai", "MCP Bridge"),
        ("mcp-safeproxy", "MCP Proxy"),
        ("mcp-server", "MCP Server"),
        ("mcp_server", "MCP Server"),
        ("claude", "AI Agent"),
        ("codex", "AI Agent"),
    ]

    public static func parseProcessList(_ output: String) -> [AIProcess] {
        var found: [AIProcess] = []
        for rawLine in output.split(whereSeparator: \.isNewline) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            if line.isEmpty { continue }
            let parts = line.split(maxSplits: 4, omittingEmptySubsequences: true, whereSeparator: { $0.isWhitespace })
            guard parts.count >= 4,
                  let pid = Int32(parts[0]),
                  let rssKB = Double(parts[1]) else { continue }
            let elapsed = String(parts[2])
            let comm = String(parts[3])
            let args = parts.count >= 5 ? String(parts[4]) : comm
            let haystack = "\(comm) \(args)".lowercased()

            guard let matched = patterns.first(where: { haystack.contains($0.token) }) else { continue }
            if haystack.contains("localtray") { continue }

            let displayName = URL(fileURLWithPath: comm).lastPathComponent
            let summary = args.count > 72 ? String(args.prefix(72)) + "…" : args
            found.append(AIProcess(
                id: pid,
                name: displayName,
                kind: matched.label,
                memoryMB: rssKB / 1024.0,
                elapsed: elapsed,
                commandSummary: summary
            ))
        }
        return found.sorted { $0.memoryMB > $1.memoryMB }
    }

    public static func snapshot() -> [AIProcess] {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/bin/ps")
        task.arguments = ["-axo", "pid=,rss=,etime=,comm=,args="]
        let pipe = Pipe()
        task.standardOutput = pipe
        task.standardError = Pipe()
        do {
            try task.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            task.waitUntilExit()
            guard let text = String(data: data, encoding: .utf8) else { return [] }
            return parseProcessList(text)
        } catch {
            return []
        }
    }

    @discardableResult
    public static func stopProcess(pid: Int32) -> Bool {
        guard pid > 1 else { return false }
        return Darwin.kill(pid, SIGTERM) == 0
    }
}
