<p align="center">
  <img src="https://raw.githubusercontent.com/LexKurion/.github/main/assets/icons/localtray.svg" width="76" height="76" alt="LocalTray icon" />
</p>

<h1 align="center">LocalTray</h1>

<p align="center">Native Swift 6 / SwiftUI macOS menu-bar monitor for Apple Silicon unified memory, local LLMs (Ollama / MLX), and MCP servers.</p>

<p align="center">
  <a href="https://github.com/LexKurion/localtray/actions/workflows/ci.yml"><img src="https://github.com/LexKurion/localtray/actions/workflows/ci.yml/badge.svg" alt="CI" /></a>
  <a href="./LICENSE"><img src="https://img.shields.io/badge/License-MIT-10b981?style=flat-square" alt="MIT License" /></a>
  <img src="https://img.shields.io/badge/macOS-14%2B%20Swift%206-0284c7?style=flat-square&logo=apple&logoColor=white" alt="macOS 14+ Swift 6" />
  <img src="https://img.shields.io/badge/Dependencies-0%20packages-0f172a?style=flat-square" alt="Zero Dependencies" />
  <a href="https://github.com/sponsors/lexkurion"><img src="https://img.shields.io/badge/Sponsor-LexKurion-ea4aaa?style=flat-square&logo=githubsponsors&logoColor=white" alt="Sponsor LexKurion" /></a>
</p>

---

## Features

- **Live Unified Memory Meter** via native Darwin/Mach `host_statistics64`
- **Local AI & MCP Process Radar** detecting Ollama, LM Studio, MLX, Claude, Codex, `lexkurionai`, and `mcp-safeproxy` with RAM usage and 1-click **Stop**
- **Installed MCP Server Counter** across Claude Code, Cursor, Windsurf, and Antigravity
- **Copy Diagnostics** to grab a clean, privacy-safe Markdown snapshot in one click
- **Zero third-party Swift packages** — pure Swift 6 & SwiftUI (`MenuBarExtra`)

## Build & Run

Requires **macOS 14+** and **Swift 6+**.

```bash
swift test
swift build -c release
swift run LocalTray
```

---

## Part of the LexKurion Open-Source Suite

Built by **[LexKurion Technology](https://lexkurion.com)** — zero-dependency, MIT-licensed production infrastructure.

- Browse all 18 tools: **[github.com/LexKurion](https://github.com/LexKurion)** · **[lexkurion.com/open-source.html](https://lexkurion.com/open-source.html)**
- Live zero-server workbench: **[lexkurion.com/lab.html](https://lexkurion.com/lab.html)**
- Back ongoing maintenance: **[GitHub Sponsors](https://github.com/sponsors/lexkurion)**
