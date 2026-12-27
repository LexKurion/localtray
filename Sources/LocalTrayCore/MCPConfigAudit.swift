import Foundation

public struct MCPServerSummary: Sendable, Equatable {
    public let client: String
    public let count: Int
    public let path: String

    public init(client: String, count: Int, path: String) {
        self.client = client
        self.count = count
        self.path = path
    }
}

public enum MCPConfigAudit {
    public static func discover(homeDirectory: URL = FileManager.default.homeDirectoryForCurrentUser) -> [MCPServerSummary] {
        let candidates: [(String, String)] = [
            ("Claude Code", ".claude.json"),
            ("Cursor", ".cursor/mcp.json"),
            ("Windsurf", ".codeium/windsurf/mcp_config.json"),
            ("Antigravity", ".gemini/config/mcp_config.json"),
        ]
        var out: [MCPServerSummary] = []
        for (client, rel) in candidates {
            let url = homeDirectory.appendingPathComponent(rel)
            guard let data = try? Data(contentsOf: url),
                  let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { continue }
            let servers = (obj["mcpServers"] as? [String: Any]) ?? (obj["servers"] as? [String: Any]) ?? [:]
            // Claude Code also keeps servers per project, under projects.<path>.mcpServers.
            let projects = (obj["projects"] as? [String: Any])?.values.compactMap { $0 as? [String: Any] } ?? []
            let count = projects.reduce(servers.count) { $0 + (($1["mcpServers"] as? [String: Any])?.count ?? 0) }
            if count > 0 {
                out.append(MCPServerSummary(client: client, count: count, path: url.lastPathComponent))
            }
        }
        return out
    }
}
