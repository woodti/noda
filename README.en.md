<div align="center">

<img src="docs/assets/icon.png" width="104" height="104" alt="Noda App Icon" />

# Noda

### Pure Swift, zero-Electron, local-first lightweight native macOS whiteboard — built with AI Agent support.

*Excalidraw sketchy warmth × Draw.io architectural precision · Lightweight (~5 MB) · Built-in `noda` CLI &amp; Claude Code / Codex Skill*

<p>
  <a href="https://woodui.com/noda/en/"><img src="https://img.shields.io/badge/Website-woodui.com%2Fnoda-4263EB?style=flat-square" alt="Official Website" /></a>
  <a href="https://woodui.com/noda/en/templates/"><img src="https://img.shields.io/badge/Templates-10%20Free%20Boards-0EA5E9?style=flat-square" alt="Template Center" /></a>
  <a href="https://github.com/woodti/noda/releases/latest"><img src="https://img.shields.io/github/v/release/woodti/noda?style=flat-square&color=4263EB&label=Release" alt="Latest Release" /></a>
  <img src="https://img.shields.io/badge/macOS-26%2B%20Apple%20Silicon-111827?style=flat-square&logo=apple&logoColor=white" alt="macOS 26+ Apple Silicon" />
  <img src="https://img.shields.io/badge/Swift-Pure%20Native-F05138?style=flat-square&logo=swift&logoColor=white" alt="Pure Swift" />
  <img src="https://img.shields.io/badge/Apple-Notarized-0CA678?style=flat-square&logo=apple&logoColor=white" alt="Apple Notarized" />
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-7950F2?style=flat-square" alt="MIT License" /></a>
  <a href="https://linux.do/"><img src="https://img.shields.io/badge/LINUX%20DO-Community-f8c12c?style=flat-square" alt="LINUX DO" /></a>
  <a href="https://t.me/noda_mac"><img src="https://img.shields.io/badge/Telegram-Community-26A5E4?style=flat-square&logo=telegram&logoColor=white" alt="Telegram Group" /></a>
  <a href="#community"><img src="https://img.shields.io/badge/WeChat-Group-07C160?style=flat-square&logo=wechat&logoColor=white" alt="WeChat Group" /></a>
</p>

<p>
  <a href="README.md">简体中文</a> ·
  <b>English</b> ·
  <a href="README.zh-TW.md">繁體中文</a> ·
  <a href="README.ja.md">日本語</a> ·
  <a href="README.ko.md">한국어</a> ·
  <a href="README.de.md">Deutsch</a> ·
  <a href="README.es.md">Español</a> ·
  <a href="README.fr.md">Français</a>
</p>

<p>
  <a href="#use-with-claude-code--codex">Claude Code &amp; Codex</a> ·
  <a href="#two-visual-engines">Dual Styles</a> ·
  <a href="#mind-maps-tables--fluid-editing">Mind Maps &amp; Tables</a> ·
  <a href="#why-noda">Comparison</a> ·
  <a href="#installation">Install</a> ·
  <a href="#community">Community</a> ·
  <a href="https://woodui.com/noda/en/docs/cli-and-agent-skill/">CLI Docs</a>
</p>

<br />

<img src="docs/assets/hero-showcase.gif" alt="Noda native macOS whiteboard demo: Sketchy and Engineering Blueprint styles, architecture diagrams, mind maps, and interactive tables" width="100%" />

</div>

---

> **A pure Swift, zero-dependency, zero-Electron, local-first lightweight native macOS infinite whiteboard and diagramming app (MIT open source).**
> Combines **Excalidraw sketchy warmth** with **Draw.io architectural precision**, native mind maps, editable Markdown tables, real local folders, and instant search — plus first-class **AI Agent support** via the bundled **`noda` CLI** and **Agent Skill** so **Claude Code**, **Codex**, **Cursor**, and **OpenCode** can create, surgically patch, and live-reload real `.noda` boards on your Mac.
>
> 🌐 **Website**: [woodui.com/noda/en](https://woodui.com/noda/en/) · 🧩 **Free Templates**: [Template Center](https://woodui.com/noda/en/templates/) · 📖 **CLI Guide**: [CLI & Agent Skill Docs](https://woodui.com/noda/en/docs/cli-and-agent-skill/)

---

## Use with Claude Code & Codex

Get AI coding agents drawing directly onto your native macOS canvas in 30 seconds:

### 1. Install Noda & the `noda` CLI

```bash
brew install --cask woodti/tap/noda
```

*(Installed from DMG instead? Expose the bundled CLI with `ln -sf /Applications/Noda.app/Contents/Helpers/noda /opt/homebrew/bin/noda`.)*

### 2. Add the Official Plugin or Agent Skill

| Tool | Install Command |
| :--- | :--- |
| **Claude Code** (Official Plugin) | `/plugin install noda --marketplace woodti/noda` |
| **Codex / Cursor / OpenCode / Claude Code** | `npx skills add woodti/noda` |

### 3. Ask Your Coding Agent to Draw

- *"Scan this repo and draw the service architecture in Noda using blueprint style."*
- *"Read the `Order Service` board in Noda, add a Redis cache and Kafka DLQ without moving existing nodes, and open it."*
- *"Turn `docs/rfc-auth.md` into a balanced mind map and an SLA comparison table on a second page."*
- *"Export `Order Service` as a 2× PNG to `./docs/architecture.png` for the PR."*

### Live Canvas Reload + Single-Step `⌘Z` Undo

When an agent runs `noda patch` or `noda mermaid` against a board open in **Noda.app**, the canvas **hot-reloads in place** while preserving your viewport and recording an Undo snapshot — press `⌘Z` anytime to revert an agent edit, or keep refining the layout by hand.

<details>
<summary><b>Peek at the <code>noda</code> CLI commands your agent uses</b></summary>

```bash
# Create a board from Mermaid and open it immediately in Noda.app
noda create "Order Service" --style architectural --theme blueprint --bg grid --mermaid - --open <<'EOF'
flowchart LR
  Client[Web & iOS] --> GW[API Gateway]
  GW --> Order[Order Service]
  Order --> DB[(PostgreSQL)]
  Order --> Cache[(Redis)]
EOF

# Inspect an existing board as token-efficient semantic JSON (node refs n1, n2, e1...)
noda list
noda read "Order Service" --format json

# Surgically add/update/delete/connect/group nodes without redrawing the whole board
noda patch "Order Service" --open <<'EOF'
{
  "summary": "Add Kafka event bus",
  "operations": [
    { "op": "createNode", "ref": "mq", "kind": "database", "role": "queue", "text": "Kafka", "near": "n3", "placement": "below", "stroke": "purple", "fill": "fillPurple" },
    { "op": "connect", "from": "n3", "to": "mq", "label": "OrderCreated", "routing": "orthogonal" }
  ]
}
EOF

# Generate native mind maps, Markdown tables, multi-page workbooks, and headless exports
noda mindmap "Roadmap" --outline @roadmap.md --layout balanced --open
noda table "Order Service" --new-page "SLAs" --markdown @slas.md
noda export "Order Service" --to ./docs/architecture.png --scale 2
noda schema   # Print full CanvasPatchBatch JSON schema for AI agents
```

</details>

---

## Two Visual Engines

Switch the exact same diagram between **Excalidraw-style hand-drawn warmth** (for brainstorming & RFCs) and **Draw.io-style crisp architectural precision** (for design docs & reviews) in one click. Includes **7 curated themes** (*Warm Paper, Pure White, Sage, Mist, Blueprint, Midnight, Adaptive*) and **5 infinite grid backgrounds**.

<table>
  <tr>
    <td align="center" width="50%">
      <img src="docs/assets/style-sketchy.png" alt="Noda Sketchy style on Warm Paper" />
      <br />
      <sub><b>Sketchy · Warm Paper</b> — approachable hand-drawn clarity for exploration</sub>
    </td>
    <td align="center" width="50%">
      <img src="docs/assets/style-blueprint.png" alt="Noda Architectural style on Engineering Blueprint" />
      <br />
      <sub><b>Architectural · Blueprint</b> — sharp vectors &amp; orthogonal routing ready for reviews</sub>
    </td>
  </tr>
</table>

- **Multi-Page Workbooks (`⌘T`)**: Keep high-level architecture, request flows, mind maps, and SLA tables together inside one `.noda` document.
- **Smart Anchor Connectors**: Drag from any edge port to snap connectors; moving nodes automatically re-routes curved, straight, or 90° orthogonal arrows.

---

## Mind Maps, Tables & Fluid Editing

Beyond boxes and arrows — Noda brings the three highest-frequency engineering visuals (**architecture diagrams, mind maps, and structured tables**) onto one infinite native canvas.

<div align="center">
  <img src="docs/assets/canvas-workflow.gif" alt="Noda floating Liquid Glass typography bar, Inspector, and multi-layout mind maps" width="100%" />
</div>

<br />

- **Native Interactive Mind Maps (`M`)**: Press `Tab` for child nodes and `⌘↩` for siblings; switch between **Balanced / Right Tree / Top-Down Org** auto-layouts, collapse branches (`+N` badge), and import/export Markdown outlines.
- **Editable Structured Tables (`G`)**: Double-click cells inline, `Tab` / `⇧Tab` across cells, drag column dividers, paste any **Markdown table** (`⌘V`) directly onto the canvas, and export back to Markdown.
- **Liquid Glass Typography**: Drag text boxes directly or double-click any shape; a floating macOS 26 Liquid Glass bar gives instant font size, weight, family, alignment, and color controls.

---

## Local Gallery, Instant Search & In-App AI Studio

Everything lives as portable, versioned local JSON files under `~/Documents/Noda/` — ready for Finder, Git, or iCloud with zero cloud lock-in.

<div align="center">
  <img src="docs/assets/ai-search-gallery.gif" alt="Noda visual gallery, real folders, instant search, AI & Skills Studio, Mermaid Studio, and Command Palette" width="100%" />
</div>

<br />

- **Visual Gallery & Real Folders (`⇧⌘O`)**: Live thumbnail gallery mapped 1:1 to real nested folders on disk, with pinning, duplication, and instant folder filtering.
- **Sub-Millisecond Full-Text Search (`⌘F`) & macOS Spotlight**: Search across every board and page by text, `#tag`, `@role`, or Chinese Pinyin initials — plus automatic macOS CoreSpotlight indexing.
- **Built-In AI & Skills Studio (`⇧⌘A`)**: Generate diagrams, mind maps, tables, or surgical patches inside the app using **DeepSeek**, **Apple Intelligence**, any **OpenAI-compatible endpoint**, or local **Ollama**, guided by stackable `SKILL.md` prompts.
- **Open Formats, Zero Lock-In**: Bidirectional **Mermaid Studio (`⇧⌘M`)**, native `.excalidraw` import/export, vector **SVG**, and **2× Retina PNG** (`⇧⌘C` copies directly to clipboard).
- **8 Native UI Languages**: English, 简体中文, 繁體中文, 日本語, 한국어, Deutsch, Español, and Français.

---

## Why Noda

| Capability | Noda | Excalidraw | Draw.io | Obsidian Canvas | Apple Freeform |
| :--- | :---: | :---: | :---: | :---: | :---: |
| **Claude Code & Codex CLI + Agent Skill** | ✅ Built-in + Live Reload | ❌ | ❌ | Manual JSON | ❌ |
| **Pure Swift Native macOS (Zero Electron)** | ✅ Pure Swift | ❌ Web / PWA | ❌ Electron / Web | ❌ Electron | ✅ Native |
| **Sketchy ↔ Architectural One-Click Toggle** | ✅ Dual Engine | Sketchy only | Architectural only | Note cards | ❌ |
| **Native Multi-Layout Mind Maps & Tables** | ✅ First-Class | ❌ | Partial | Markdown cards | ❌ |
| **Real Local Folders + Visual Gallery** | ✅ Local-First | Manual files | Manual files | ✅ Local vault | iCloud only |
| **Mermaid & `.excalidraw` Round-Trip** | ✅ Bidirectional | Import only | Partial | Via plugins | ❌ |
| **Open Source & Free Forever** | ✅ MIT | ✅ MIT | ✅ Apache-2.0 | Closed | Closed |

> Read the full guides: [2026 macOS Whiteboard Comparison (incl. Miro & Canva)](https://woodui.com/noda/en/blog/best-macos-whiteboard-diagram-tools-comparison/) · [Obsidian Canvas vs Noda](https://woodui.com/noda/en/blog/obsidian-canvas-vs-noda/)

---

## Installation

> **Requirements**: macOS 26.0+ · Apple Silicon (M-series) · Signed with Apple Developer ID & Notarized

### Option 1: Homebrew (Recommended — installs both `Noda.app` & `noda` CLI)

```bash
brew install --cask woodti/tap/noda
```

### Option 2: Signed & Notarized DMG

Download `Noda-x.y.z-arm64.dmg` from [GitHub Releases](https://github.com/woodti/noda/releases/latest) or [woodui.com/noda/en/download](https://woodui.com/noda/en/download/). Drag **Noda.app** to **Applications**. To add the CLI to `$PATH`:

```bash
ln -sf /Applications/Noda.app/Contents/Helpers/noda /opt/homebrew/bin/noda
```

### Option 3: Build from Source

```bash
git clone https://github.com/woodti/noda.git
cd noda
./scripts/build-app.sh
open dist/Noda.app
```

---

## FAQ & Keyboard Shortcuts

<details>
<summary><b>Frequently Asked Questions</b></summary>

- **Do I need an API key to use Noda or the `noda` CLI with Claude Code / Codex?**
  No. Every canvas feature and every `noda` CLI command runs 100% locally offline. Your coding agent invokes `noda` directly with zero extra API keys. In-app AI (`⇧⌘A`) is optional and supports DeepSeek, Apple Intelligence, OpenAI-compatible endpoints, and local Ollama.
- **How do I share boards with teammates on Windows or Linux?**
  Export to standard `.excalidraw`, SVG, 2× PNG, or Mermaid from the app or via `noda export`.
- **Does Noda support real-time multiplayer?**
  Not currently. Noda is built for local-first individual and Git-based workflows. If live browser multiplayer is your top priority, pair Noda with Excalidraw web (using `.excalidraw` export) or Miro.

</details>

<details>
<summary><b>Full Keyboard Shortcuts</b></summary>

| Category | Shortcut | Action |
| :--- | :--- | :--- |
| **Navigation** | `Space + Drag` / Two-finger scroll | Pan infinite canvas |
| | `⌘0` / `⌘1` | Reset zoom / Zoom to fit |
| | `⌘T` | New page in workbook |
| **Tools** | `V` / `H` | Select / Hand tool |
| | `R` / `U` / `O` / `D` / `B` | Rectangle / Rounded Card / Ellipse / Diamond / Database |
| | `A` / `L` / `P` / `T` | Arrow / Line / Freehand / Text |
| | `N` / `M` / `G` / `F` | Sticky Note / Mind Map / Table / Frame |
| **Mind Map & Table** | `Tab` / `⌘↩` | Add child / sibling node (or navigate table cells) |
| **Productivity** | `⌘F` | Full-text search (`#tag`, `@role`, Pinyin) |
| | `⌘K` | Spotlight-style Command Palette |
| | `⇧⌘O` | Visual Gallery & Folders |
| | `⇧⌘A` / `⇧⌘M` | AI & Skills Studio / Mermaid Studio |
| **Export** | `⇧⌘C` | Copy 2× Retina PNG to clipboard |
| | `⌘,` | Settings |

</details>

---

## Acknowledgements & Community

Shared with the [LINUX DO](https://linux.do/) community.

Noda is built in pure Swift with zero third-party dependencies, inspired by and interoperable with these great open-source projects:

- [Excalidraw](https://github.com/excalidraw/excalidraw) & [Rough.js](https://github.com/rough-stuff/rough) — hand-drawn aesthetic & `.excalidraw` bidirectional format support
- [Draw.io (diagrams.net)](https://github.com/jgraph/drawio) — architectural precision, orthogonal connectors & multi-page workbooks
- [tldraw](https://github.com/tldraw/tldraw) — fluid infinite canvas interaction & local-first ethos
- [Mermaid](https://github.com/mermaid-js/mermaid) — text-to-diagram & diagram-to-text workflows
- [Homebrew](https://github.com/Homebrew/brew) — effortless macOS installation

Join our [WeChat Group (Noda 诺达画板交流群)](#community) or [Telegram Community](https://t.me/noda_mac), or open an Issue / Pull Request. Licensed under the [MIT License](LICENSE).

<a id="community"></a>

<div align="center">
  <br />
  <table>
    <tr>
      <td align="center" width="220">
        <img src="docs/assets/wechat-qr.png" width="160" alt="Noda WeChat Group QR" />
        <br />
        <sub><b>WeChat Group · Noda 诺达画板交流群</b><br />Scan with WeChat to join</sub>
      </td>
      <td align="center" width="220">
        <a href="https://t.me/noda_mac">
          <img src="docs/assets/telegram-qr.png" width="160" height="160" alt="Join Noda Telegram Group" />
        </a>
        <br />
        <sub><b>Telegram Group</b><br /><a href="https://t.me/noda_mac">t.me/noda_mac</a></sub>
      </td>
    </tr>
  </table>
  <br />
  <sub>Made with Swift for macOS · Built for humans and AI coding agents</sub>
</div>
