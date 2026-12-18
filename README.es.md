<div align="center">

<img src="docs/assets/icon.png" width="104" height="104" alt="Noda App Icon" />

# Noda

### Deja que Claude Code y Codex dibujen tus diagramas de arquitectura — y refínalos de forma nativa en macOS.

*Estilo boceto de Excalidraw × precisión arquitectónica de Draw.io · CLI `noda` y Agent Skill integrados · Swift puro, cero Electron*

<p>
  <a href="https://woodui.com/noda/es/"><img src="https://img.shields.io/badge/Website-woodui.com%2Fnoda-4263EB?style=flat-square" alt="Sitio oficial" /></a>
  <a href="https://woodui.com/noda/es/templates/"><img src="https://img.shields.io/badge/Templates-10%20Plantillas%20Gratis-0EA5E9?style=flat-square" alt="Plantillas" /></a>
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
  <a href="README.de.md">Deutsch</a> ·
  <b>Español</b> ·
  <a href="README.fr.md">Français</a>
</p>

<p>
  <a href="#usar-con-claude-code-y-codex">Claude Code &amp; Codex</a> ·
  <a href="#doble-motor-visual">Doble estilo</a> ·
  <a href="#mapas-mentales-y-tablas-editables">Mapas mentales y tablas</a> ·
  <a href="#comparativa">Comparativa</a> ·
  <a href="#instalación">Instalación</a> ·
  <a href="https://woodui.com/noda/es/download/">Descargar</a>
</p>

<br />

<img src="docs/assets/hero-showcase.gif" alt="Demo de Noda en macOS: estilo boceto y plano arquitectónico, mapas mentales y tablas interactivas" width="100%" />

</div>

---

> **Deja de conformarte con diagramas ASCII estáticos o bloques Mermaid desechables en la terminal.**
> **Noda** es una pizarra infinita y herramienta de diagramación **100 % nativa en Swift para macOS 26+ (Apple Silicon)** (código abierto MIT, sin Electron ni dependencias externas). Su CLI **`noda`** y su **Agent Skill** permiten que **Claude Code**, **Codex**, **Cursor** y **OpenCode** creen, inspeccionen y modifiquen parcialmente tableros `.noda` con recarga en vivo y deshacer en un solo paso (`⌘Z`).
>
> 🌐 **Sitio web**: [woodui.com/noda/es](https://woodui.com/noda/es/) · 🧩 **Plantillas**: [10 plantillas gratis](https://woodui.com/noda/es/templates/)

---

## Usar con Claude Code y Codex

### 1. Instala Noda y la CLI `noda`

```bash
brew install --cask woodti/tap/noda
```

*(Si instalaste el DMG manualmente: `ln -sf /Applications/Noda.app/Contents/Helpers/noda /opt/homebrew/bin/noda`.)*

### 2. Añade el plugin oficial o el Agent Skill

| Herramienta | Comando |
| :--- | :--- |
| **Claude Code** (Plugin oficial) | `/plugin install noda --marketplace woodti/noda` |
| **Codex / Cursor / OpenCode / Claude Code** | `npx skills add woodti/noda` |

### 3. Pide diagramas en lenguaje natural

- *"Analiza este repositorio y dibuja la arquitectura de servicios en Noda con estilo Blueprint."*
- *"Lee el tablero `Order Service` y añade caché Redis y una cola DLQ de Kafka sin mover los nodos existentes."*
- *"Exporta `Order Service` en PNG 2× a `./docs/architecture.png` para el PR."*

---

## Doble motor visual

Alterna el mismo diagrama con un clic entre el **estilo boceto tipo Excalidraw** y la **precisión arquitectónica tipo Draw.io**, con **7 temas** (incluidos Engineering Blueprint y Midnight), **5 cuadrículas infinitas** y libros multipágina (`⌘T`).

<table>
  <tr>
    <td align="center" width="50%">
      <img src="docs/assets/style-sketchy.png" alt="Estilo boceto sobre papel cálido" />
      <br />
      <sub><b>Boceto · Warm Paper</b> — ideal para lluvia de ideas y RFCs</sub>
    </td>
    <td align="center" width="50%">
      <img src="docs/assets/style-blueprint.png" alt="Estilo arquitectónico Blueprint" />
      <br />
      <sub><b>Arquitectura · Blueprint</b> — vectores nítidos y conectores ortogonales listos para revisión</sub>
    </td>
  </tr>
</table>

---

## Mapas mentales y tablas editables

- **Mapas mentales nativos (`M`)**: `Tab` para nodos hijos, `⌘↩` para hermanos, 3 diseños automáticos (equilibrado, árbol derecho y organigrama) y ramas plegables.
- **Tablas Markdown interactivas (`G`)**: Pega cualquier tabla Markdown con `⌘V`, edita celdas en línea y ajusta anchos de columna arrastrando.
- **Carpetas locales y búsqueda instantánea (`⇧⌘O` / `⌘F`)**: Archivos JSON abiertos en `~/Documents/Noda/`, compatibilidad bidireccional con `.excalidraw` y Mermaid, y sincronización con macOS Spotlight.

---

## Comparativa

| Característica | Noda | Excalidraw | Draw.io | Apple Freeform |
| :--- | :---: | :---: | :---: | :---: |
| **CLI + Agent Skill para Claude Code / Codex** | ✅ Integrado + recarga en vivo | ❌ | ❌ | ❌ |
| **Rendimiento nativo Swift (sin Electron)** | ✅ Swift puro | ❌ Web / PWA | ❌ Electron / Web | ✅ Nativo |
| **Cambio Boceto ↔ Arquitectura en 1 clic** | ✅ Doble motor | Solo boceto | Solo arquitectura | ❌ |
| **Mapas mentales y tablas Markdown nativos** | ✅ Integrado | ❌ | Parcial | ❌ |
| **Carpetas locales + galería + Spotlight** | ✅ Local-first | Manual | Manual | Solo iCloud |
| **Mermaid y `.excalidraw` bidireccional** | ✅ Ambos | Solo importar | Parcial | ❌ |
| **Código abierto y gratis para siempre** | ✅ MIT | ✅ MIT | ✅ Apache-2.0 | Cerrado |

---

## Instalación

> **Requisitos**: macOS 26.0+ · Apple Silicon (serie M) · Firmado con Apple Developer ID y notarizado

```bash
brew install --cask woodti/tap/noda
```

También disponible como DMG notarizado en [GitHub Releases](https://github.com/woodti/noda/releases/latest) o [woodui.com/noda/es/download](https://woodui.com/noda/es/download/).

---

## Agradecimientos y licencia

Compartido con la comunidad [LINUX DO](https://linux.do/). Inspirado en [Excalidraw](https://github.com/excalidraw/excalidraw), [Rough.js](https://github.com/rough-stuff/rough), [Draw.io](https://github.com/jgraph/drawio), [tldraw](https://github.com/tldraw/tldraw), [Mermaid](https://github.com/mermaid-js/mermaid) y [Homebrew](https://github.com/Homebrew/brew). Bajo licencia [MIT License](LICENSE).

<a id="community"></a>

<div align="center">
  <br />
  <table>
    <tr>
      <td align="center" width="220">
        <img src="docs/assets/wechat-qr.png" width="160" alt="Grupo de WeChat de Noda" />
        <br />
        <sub><b>Grupo de WeChat · Noda</b><br />Escanea con WeChat</sub>
      </td>
      <td align="center" width="220">
        <a href="https://t.me/noda_mac">
          <img src="docs/assets/telegram-qr.png" width="160" height="160" alt="Grupo de Telegram de Noda" />
        </a>
        <br />
        <sub><b>Comunidad de Telegram</b><br /><a href="https://t.me/noda_mac">t.me/noda_mac</a></sub>
      </td>
    </tr>
  </table>
</div>
