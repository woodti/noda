<div align="center">

<img src="docs/assets/icon.png" width="104" height="104" alt="Noda App Icon" />

# Noda

### Lass Claude Code & Codex Architekturdiagramme zeichnen — und verfeinere sie nativ auf macOS.

*Excalidraw-Skizzenstil × Draw.io-Architekturpräzision · Integrierte `noda`-CLI &amp; Agent Skill · Reines Swift, kein Electron*

<p>
  <a href="https://woodui.com/noda/de/"><img src="https://img.shields.io/badge/Website-woodui.com%2Fnoda-4263EB?style=flat-square" alt="Offizielle Website" /></a>
  <a href="https://woodui.com/noda/de/templates/"><img src="https://img.shields.io/badge/Templates-10%20Kostenlose%20Vorlagen-0EA5E9?style=flat-square" alt="Vorlagen" /></a>
  <a href="https://github.com/woodti/noda/releases/latest"><img src="https://img.shields.io/github/v/release/woodti/noda?style=flat-square&color=4263EB&label=Release" alt="Latest Release" /></a>
  <img src="https://img.shields.io/badge/macOS-26%2B%20Apple%20Silicon-111827?style=flat-square&logo=apple&logoColor=white" alt="macOS 26+ Apple Silicon" />
  <img src="https://img.shields.io/badge/Swift-Pure%20Native-F05138?style=flat-square&logo=swift&logoColor=white" alt="Pure Swift" />
  <img src="https://img.shields.io/badge/Apple-Notarized-0CA678?style=flat-square&logo=apple&logoColor=white" alt="Apple Notarized" />
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-7950F2?style=flat-square" alt="MIT License" /></a>
  <a href="https://linux.do/"><img src="https://img.shields.io/badge/LINUX%20DO-Community-f8c12c?style=flat-square" alt="LINUX DO" /></a>
  <a href="https://t.me/noda_mac"><img src="https://img.shields.io/badge/Telegram-Community-26A5E4?style=flat-square&logo=telegram&logoColor=white" alt="Telegram" /></a>
  <a href="#community"><img src="https://img.shields.io/badge/WeChat-Group-07C160?style=flat-square&logo=wechat&logoColor=white" alt="WeChat Group" /></a>
</p>

<p>
  <a href="README.md">简体中文</a> ·
  <a href="README.en.md">English</a> ·
  <a href="README.zh-TW.md">繁體中文</a> ·
  <a href="README.ja.md">日本語</a> ·
  <a href="README.ko.md">한국어</a> ·
  <b>Deutsch</b> ·
  <a href="README.es.md">Español</a> ·
  <a href="README.fr.md">Français</a>
</p>

<p>
  <a href="#mit-claude-code--codex-nutzen">Claude Code &amp; Codex</a> ·
  <a href="#zwei-zeichenstile">Zwei Stile</a> ·
  <a href="#mindmaps--editierbare-tabellen">Mindmaps &amp; Tabellen</a> ·
  <a href="#vergleich">Vergleich</a> ·
  <a href="#installation">Installation</a> ·
  <a href="https://woodui.com/noda/de/download/">Download</a>
</p>

<br />

<img src="docs/assets/hero-showcase.gif" alt="Noda macOS Whiteboard Demo: Skizzen- und Blueprint-Stil, Architekturdiagramme, Mindmaps und Tabellen" width="100%" />

</div>

---

> **Schluss mit statischer ASCII-Kunst und wegwerfbaren Mermaid-Blöcken im Terminal-Chat.**
> **Noda** ist ein lokal gespeichertes **natives Swift-Whiteboard & Diagramm-Tool für macOS 26+ (Apple Silicon)** (MIT Open Source, kein Electron, null Drittanbieter-Abhängigkeiten). Über die integrierte **`noda`-CLI** und den **Agent Skill** können **Claude Code**, **Codex**, **Cursor** und **OpenCode** direkt `.noda`-Boards erstellen, gezielt patchen und exportieren — geöffnete Boards in Noda.app laden live neu mit einstufigem `⌘Z`-Undo.
>
> 🌐 **Website**: [woodui.com/noda/de](https://woodui.com/noda/de/) · 🧩 **Vorlagen**: [10 kostenlose Vorlagen](https://woodui.com/noda/de/templates/)

---

## Mit Claude Code & Codex nutzen

### 1. Noda & `noda`-CLI installieren

```bash
brew install --cask woodti/tap/noda
```

*(Bei DMG-Installation: `ln -sf /Applications/Noda.app/Contents/Helpers/noda /opt/homebrew/bin/noda`.)*

### 2. Plugin oder Agent Skill hinzufügen

| Tool | Befehl |
| :--- | :--- |
| **Claude Code** (Offizielles Plugin) | `/plugin install noda --marketplace woodti/noda` |
| **Codex / Cursor / OpenCode / Claude Code** | `npx skills add woodti/noda` |

### 3. Einfach per Prompt zeichnen lassen

- *„Analysiere dieses Repo und zeichne die Service-Architektur im Blueprint-Stil in Noda.“*
- *„Lies das Board `Order Service`, ergänze Redis-Cache und Kafka-DLQ ohne bestehende Elemente zu verschieben.“*
- *„Exportiere `Order Service` als 2× PNG nach `./docs/architecture.png` für den Pull Request.“*

---

## Zwei Zeichenstile

Wechsle dasselbe Diagramm mit einem Klick zwischen **Excalidraw-Handzeichnung** und **präzisem Draw.io-Architekturstil** — mit **7 Themes** (inkl. Engineering Blueprint & Midnight), **5 Raster-Hintergründen** und mehrseitigen Arbeitsmappen (`⌘T`).

<table>
  <tr>
    <td align="center" width="50%">
      <img src="docs/assets/style-sketchy.png" alt="Skizzenstil auf Warm Paper" />
      <br />
      <sub><b>Skizzenstil · Warm Paper</b> — locker für Brainstorming &amp; RFCs</sub>
    </td>
    <td align="center" width="50%">
      <img src="docs/assets/style-blueprint.png" alt="Architekturstil auf Engineering Blueprint" />
      <br />
      <sub><b>Architektur · Blueprint</b> — gestochen scharfe Vektoren für Design-Reviews</sub>
    </td>
  </tr>
</table>

---

## Mindmaps & editierbare Tabellen

- **Native Mindmaps (`M`)**: `Tab` für Kindknoten, `⌘↩` für Geschwisterknoten, 3 Auto-Layouts (Ausgewogen, Rechtsbaum, Organigramm) und Einklappen von Zweigen.
- **Markdown-Tabellen (`G`)**: Direkt per `⌘V` aus Markdown einfügen, Zellen inline bearbeiten und Spaltenbreiten ziehen.
- **Lokale Ordner & Sofortsuche (`⇧⌘O` / `⌘F`)**: Gespeichert als offene JSON-Dateien in `~/Documents/Noda/`, inklusive bidirektionalem `.excalidraw`- & Mermaid-Support sowie macOS Spotlight.

---

## Vergleich

| Funktion | Noda | Excalidraw | Draw.io | Apple Freeform |
| :--- | :---: | :---: | :---: | :---: |
| **Claude Code & Codex CLI + Agent Skill** | ✅ Integriert + Live-Reload | ❌ | ❌ | ❌ |
| **Reines Swift nativ (kein Electron)** | ✅ Pure Swift | ❌ Web / PWA | ❌ Electron / Web | ✅ Nativ |
| **Skizze ↔ Architektur per Klick** | ✅ Dual-Engine | Nur Skizze | Nur Architektur | ❌ |
| **Native Mindmaps & Markdown-Tabellen** | ✅ Integriert | ❌ | Teilweise | ❌ |
| **Lokale Ordner + Galerie + Spotlight** | ✅ Local-First | Manuell | Manuell | Nur iCloud |
| **Mermaid & `.excalidraw` bidirektional** | ✅ Beide | Nur Import | Teilweise | ❌ |
| **Open Source & kostenlos** | ✅ MIT | ✅ MIT | ✅ Apache-2.0 | Geschlossen |

---

## Installation

> **Voraussetzungen**: macOS 26.0+ · Apple Silicon (M-Serie) · Apple Developer ID signiert & notarisiert

```bash
brew install --cask woodti/tap/noda
```

Alternativ direkt als DMG über [GitHub Releases](https://github.com/woodti/noda/releases/latest) oder [woodui.com/noda/de/download](https://woodui.com/noda/de/download/).

---

## Danksagung & Lizenz

Geteilt in der [LINUX DO](https://linux.do/)-Community. Inspiriert von [Excalidraw](https://github.com/excalidraw/excalidraw), [Rough.js](https://github.com/rough-stuff/rough), [Draw.io](https://github.com/jgraph/drawio), [tldraw](https://github.com/tldraw/tldraw), [Mermaid](https://github.com/mermaid-js/mermaid) und [Homebrew](https://github.com/Homebrew/brew). Lizenziert unter [MIT License](LICENSE).

<a id="community"></a>

<div align="center">
  <br />
  <table>
    <tr>
      <td align="center" width="220">
        <img src="docs/assets/wechat-qr.png" width="160" alt="Noda WeChat-Gruppe QR" />
        <br />
        <sub><b>WeChat-Gruppe · Noda</b><br />Mit WeChat scannen</sub>
      </td>
      <td align="center" width="220">
        <a href="https://t.me/noda_mac">
          <img src="docs/assets/telegram-qr.png" width="160" height="160" alt="Noda Telegram-Gruppe" />
        </a>
        <br />
        <sub><b>Telegram-Community</b><br /><a href="https://t.me/noda_mac">t.me/noda_mac</a></sub>
      </td>
    </tr>
  </table>
</div>
