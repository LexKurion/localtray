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
        ("lm studio", "Local LLM"),
        ("mlx_lm", "MLX Model"),
        ("lexkurionai", "MCP Bridge"),
        ("mcp-safeproxy", "MCP Proxy"),
        ("mcp-server", "MCP Server"),
        ("mcp_server", "MCP Server"),
        ("@modelcontextprotocol/server-", "MCP Server"),
        ("claude", "AI Agent"),
        ("codex", "AI Agent"),
    ]

    /// Runtimes whose own name says nothing: the script or package they run identifies the workload.
    private static let runtimes: Set<String> = [
        "node", "bun", "deno", "npm", "npx", "pnpm", "yarn", "uv", "uvx", "ruby", "sh", "bash", "zsh",
    ]

    /// The executable's name and, under a runtime, the script (plus its npm package). Other arguments are ignored,
    /// so `vim ~/.claude/CLAUDE.md` is not an agent.
    private static func names(comm: String, args: String) -> [String] {
        // An executable path may contain spaces, so keep it whole instead of splitting it.
        let path = comm.hasPrefix("/") && args.hasPrefix(comm) ? comm : ""
        let words = (path.isEmpty ? [] : [path.lowercased()])
            + args.dropFirst(path.count).lowercased().split(separator: " ").map(String.init)
        let executables = [comm.lowercased(), words.first ?? ""].map { ($0 as NSString).lastPathComponent }
        guard executables.contains(where: { runtimes.contains($0) || $0.hasPrefix("python") }) else {
            return executables
        }
        var rest = words.dropFirst().drop(while: { $0.hasPrefix("-") || ["exec", "run", "x", "tool"].contains($0) })
        guard var script = rest.popFirst(), !words.contains("-c"), !words.contains("-e") else { return executables }
        // Rejoin a script path that contains spaces.
        let isScript = { (word: String) in [".js", ".mjs", ".cjs", ".ts", ".py"].contains(where: word.hasSuffix) }
        if script.hasPrefix("/"), !isScript(script),
           let end = rest.firstIndex(where: { isScript($0) || $0.hasPrefix("-") || $0.hasPrefix("/") }),
           isScript(rest[end]), !rest[end].hasPrefix("/") {
            script = ([script] + rest[...end]).joined(separator: " ")
        }
        let package = script.components(separatedBy: "node_modules/").last ?? script
        let packageName = package.hasPrefix("@")
            ? package.split(separator: "/").prefix(2).joined(separator: "/")
            : String(package.prefix(while: { $0 != "/" }))
        return executables + [(script as NSString).lastPathComponent, packageName]
    }

    /// `processes` is `ps -o pid=,rss=,etime=,comm=` and `arguments` is `ps -o pid=,args=`.
    /// They are read separately because ps cuts `comm` to 16 characters unless it is the last column.
    public static func parseProcessList(_ processes: String, arguments: String) -> [AIProcess] {
        var argsByPID: [Int32: String] = [:]
        for line in arguments.split(whereSeparator: \.isNewline) {
            let parts = line.split(maxSplits: 1, whereSeparator: { $0.isWhitespace })
            if parts.count == 2, let pid = Int32(parts[0]) {
                argsByPID[pid] = parts[1].trimmingCharacters(in: .whitespaces)
            }
        }
        var found: [AIProcess] = []
        for rawLine in processes.split(whereSeparator: \.isNewline) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            if line.isEmpty { continue }
            let parts = line.split(maxSplits: 3, omittingEmptySubsequences: true, whereSeparator: { $0.isWhitespace })
            guard parts.count == 4,
                  let pid = Int32(parts[0]),
                  let rssKB = Double(parts[1]) else { continue }
            let elapsed = String(parts[2])
            let comm = parts[3].trimmingCharacters(in: .whitespaces)
            let args = argsByPID[pid] ?? comm
            let candidates = names(comm: comm, args: args)

            guard let matched = patterns.first(where: { p in candidates.contains { $0.contains(p.token) } }) else { continue }
            if candidates.contains(where: { $0.contains("localtray") }) { continue }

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
        guard let processes = ps("pid=,rss=,etime=,comm="), let arguments = ps("pid=,args=") else { return [] }
        return parseProcessList(processes, arguments: arguments)
    }

    private static func ps(_ columns: String) -> String? {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/bin/ps")
        task.arguments = ["-axo", columns]
        let pipe = Pipe()
        task.standardOutput = pipe
        task.standardError = Pipe()
        do {
            try task.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            task.waitUntilExit()
            return String(data: data, encoding: .utf8)
        } catch {
            return nil
        }
    }

    /// True if `now` is still the process that was listed as `listed`, not another one that reused its PID.
    static func isSameProcess(_ listed: AIProcess, _ now: AIProcess) -> Bool {
        // ps prints elapsed time as [[dd-]hh:]mm:ss.
        func seconds(_ elapsed: String) -> Int {
            let parts = elapsed.split(whereSeparator: { $0 == "-" || $0 == ":" }).compactMap { Int($0) }
            return zip(parts.reversed(), [1, 60, 3600, 86400]).reduce(0) { $0 + $1.0 * $1.1 }
        }
        return listed.id == now.id && listed.name == now.name && listed.commandSummary == now.commandSummary
            && seconds(now.elapsed) >= seconds(listed.elapsed)
    }

    @discardableResult
    public static func stopProcess(_ proc: AIProcess) -> Bool {
        guard proc.id > 1, snapshot().contains(where: { isSameProcess(proc, $0) }) else { return false }
        return Darwin.kill(proc.id, SIGTERM) == 0
    }
}
