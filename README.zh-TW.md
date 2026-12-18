<div align="center">

<img src="docs/assets/icon.png" width="104" height="104" alt="諾達畫板 Noda App Icon" />

# 諾達畫板 · Noda

### 讓 Claude Code 與 Codex 幫你畫架構圖，你在 Mac 原生白板接著微調

*Excalidraw 手繪溫度 × Draw.io 架構精度 · 內建 `noda` CLI 與 Agent Skill · 純 Swift 零 Electron*

<p>
  <a href="https://woodui.com/noda/zh-tw/"><img src="https://img.shields.io/badge/Website-woodui.com%2Fnoda-4263EB?style=flat-square" alt="官方網站" /></a>
  <a href="https://woodui.com/noda/zh-tw/templates/"><img src="https://img.shields.io/badge/Templates-10%E5%A5%97%E5%85%8D%E8%B2%BB%E7%AF%84%E6%9C%AC-0EA5E9?style=flat-square" alt="範本中心" /></a>
  <a href="https://github.com/woodti/noda/releases/latest"><img src="https://img.shields.io/github/v/release/woodti/noda?style=flat-square&color=4263EB&label=Release" alt="Latest Release" /></a>
  <img src="https://img.shields.io/badge/macOS-26%2B%20Apple%20Silicon-111827?style=flat-square&logo=apple&logoColor=white" alt="macOS 26+ Apple Silicon" />
  <img src="https://img.shields.io/badge/Swift-Pure%20Native-F05138?style=flat-square&logo=swift&logoColor=white" alt="Pure Swift" />
  <img src="https://img.shields.io/badge/Apple-Notarized-0CA678?style=flat-square&logo=apple&logoColor=white" alt="Apple Notarized" />
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-7950F2?style=flat-square" alt="MIT License" /></a>
  <a href="https://linux.do/"><img src="https://img.shields.io/badge/LINUX%20DO-Community-f8c12c?style=flat-square" alt="LINUX DO" /></a>
  <a href="https://t.me/noda_mac"><img src="https://img.shields.io/badge/Telegram-%E4%BA%A4%E6%B5%81%E7%BE%A4-26A5E4?style=flat-square&logo=telegram&logoColor=white" alt="Telegram 交流群" /></a>
  <a href="#community"><img src="https://img.shields.io/badge/WeChat-%E5%BE%AE%E4%BF%A1%E4%BA%A4%E6%B5%81%E7%BE%A4-07C160?style=flat-square&logo=wechat&logoColor=white" alt="微信交流群" /></a>
</p>

<p>
  <a href="README.md">简体中文</a> ·
  <a href="README.en.md">English</a> ·
  <b>繁體中文</b> ·
  <a href="README.ja.md">日本語</a> ·
  <a href="README.ko.md">한국어</a> ·
  <a href="README.de.md">Deutsch</a> ·
  <a href="README.es.md">Español</a> ·
  <a href="README.fr.md">Français</a>
</p>

<p>
  <a href="#搭配-claude-code-與-codex-使用">Claude Code &amp; Codex</a> ·
  <a href="#雙風格與主題工作室">雙風格引擎</a> ·
  <a href="#心智圖互動表格與流暢排版">心智圖與表格</a> ·
  <a href="#為什麼選擇諾達畫板">工具比較</a> ·
  <a href="#安裝方式">安裝方式</a> ·
  <a href="https://woodui.com/noda/zh-tw/download/">下載頁面</a>
</p>

<br />

<img src="docs/assets/hero-showcase.gif" alt="諾達畫板 Noda 實機示範：雙風格切換、工程藍圖、心智圖與互動表格" width="100%" />

</div>

---

> **別再屈就於終端機裡改不動的靜態 ASCII 或 Mermaid 程式碼區塊。**
> **諾達畫板（Noda）** 是專為 Apple Silicon 打造的純 Swift 原生 **macOS 無限白板與架構繪圖工具**（零 Electron、MIT 免費開源），內建 **`noda` CLI** 與 **Agent Skill**，讓 **Claude Code**、**Codex**、**Cursor** 直接讀專案程式碼新建與局部修改 `.noda` 畫板並即時熱重載，你再於 120Hz 原生畫布上微調排版、切換手繪或工程藍圖風格。
>
> 🌐 **官網**：[woodui.com/noda/zh-tw](https://woodui.com/noda/zh-tw/) · 🧩 **範本中心**：[10 套免費範本](https://woodui.com/noda/zh-tw/templates/)

---

## 搭配 Claude Code 與 Codex 使用

### 1. 安裝諾達畫板與 `noda` CLI

```bash
brew install --cask woodti/tap/noda
```

*（若手動下載 DMG 安裝，執行 `ln -sf /Applications/Noda.app/Contents/Helpers/noda /opt/homebrew/bin/noda` 即可加入 PATH。）*

### 2. 安裝官方外掛或 Agent Skill

| 工具 | 安裝指令 |
| :--- | :--- |
| **Claude Code**（官方外掛） | `/plugin install noda --marketplace woodti/noda` |
| **Codex / Cursor / OpenCode / Claude Code** | `npx skills add woodti/noda` |

### 3. 直接在對話中請 AI 畫圖

- 「掃描這個專案的服務呼叫關係，用工程藍圖風格在 Noda 畫出系統架構圖並開啟」
- 「讀取 Noda 的《訂單服務架構》，補上 Redis 快取與 Kafka 死信佇列，別動既有排版」
- 「把 `docs/rfc-auth.md` 轉成一頁心智圖 + 一頁 SLA 比較表」
- 「匯出 2× 高解析 PNG 到 `./docs/architecture.png` 放進 PR」

當 AI 透過 `noda patch` 修改已開啟的畫板時，**Noda.app 會原地熱重載並自動記錄單步 `⌘Z` 復原快照**，隨時可一鍵還原。

---

## 雙風格與主題工作室

同一張圖可於底部一鍵切換 **Excalidraw 手繪質感** 與 **Draw.io 精準架構風**，內建 **7 套畫布主題**（暖紙白、純淨白、護眼青、晴空藍、工程藍圖、暗夜深空、跟隨系統）與 **5 種底紋**，支援 `⌘T` 多分頁工作簿與智慧錨點正交連線。

<table>
  <tr>
    <td align="center" width="50%">
      <img src="docs/assets/style-sketchy.png" alt="Excalidraw 手繪質感" />
      <br />
      <sub><b>手繪質感 · 暖紙白</b> — 腦力激盪與 RFC 討論自然親和</sub>
    </td>
    <td align="center" width="50%">
      <img src="docs/assets/style-blueprint.png" alt="Draw.io 精準架構工程藍圖" />
      <br />
      <sub><b>精準架構 · 工程藍圖</b> — 銳利向量與正交路由，評審簡報直接可用</sub>
    </td>
  </tr>
</table>

---

## 心智圖、互動表格與流暢排版

<div align="center">
  <img src="docs/assets/canvas-workflow.gif" alt="Liquid Glass 排版條與多版面心智圖示範" width="100%" />
</div>

<br />

- **原生互動心智圖（`M`）**：`Tab` 新增子節點、`⌘↩` 新增同層節點，支援左右平衡 / 右側展開 / 向下組織三種自動版面與分支收合。
- **可編輯結構表格（`G`）**：雙擊儲存格直編、拖曳調欄寬，複製任意 **Markdown 表格** 按 `⌘V` 直接貼成互動表格。
- **本地畫廊與跨板秒搜（`⇧⌘O` / `⌘F`）**：所有 `.noda` 檔案存於 `~/Documents/Noda/` 真實資料夾，支援 `#標籤`、`@角色`、Spotlight 與雙向 `.excalidraw` / Mermaid 互通。

---

## 為什麼選擇諾達畫板

| 功能 | 諾達畫板（Noda） | Excalidraw | Draw.io | Apple 無邊記 |
| :--- | :---: | :---: | :---: | :---: |
| **Claude Code & Codex CLI + Agent Skill** | ✅ 內建 + 熱重載 | ❌ | ❌ | ❌ |
| **純原生 macOS（零 Electron）** | ✅ 純 Swift | ❌ Web / PWA | ❌ Electron / Web | ✅ 原生 |
| **手繪 ↔ 精準架構一鍵切換** | ✅ 雙引擎 | 僅手繪 | 僅架構 | ❌ |
| **原生心智圖 & 可編輯表格** | ✅ 深度內建 | ❌ | 部分支援 | ❌ |
| **本地資料夾 + 縮圖畫廊 + Spotlight** | ✅ 本地優先 | 手動管理 | 手動管理 | 僅 iCloud |
| **Mermaid & `.excalidraw` 雙向互通** | ✅ 均支援 | 單向匯入 | 部分支援 | ❌ |
| **開源免費** | ✅ MIT | ✅ MIT | ✅ Apache-2.0 | 免費閉源 |

---

## 安裝方式

> **系統需求**：macOS 26.0+ · Apple Silicon（M 系列晶片）· 已通過 Apple Developer ID 簽章與公證

```bash
# 推薦：Homebrew 一次安裝 App 與 noda CLI
brew install --cask woodti/tap/noda
```

或至 [GitHub Releases](https://github.com/woodti/noda/releases/latest) 與 [官方下載頁](https://woodui.com/noda/zh-tw/download/) 下載公證版 DMG。

---

## 致謝與授權

分享於 [LINUX DO](https://linux.do/) 技術社群，靈感與格式相容致謝 [Excalidraw](https://github.com/excalidraw/excalidraw)、[Rough.js](https://github.com/rough-stuff/rough)、[Draw.io](https://github.com/jgraph/drawio)、[tldraw](https://github.com/tldraw/tldraw)、[Mermaid](https://github.com/mermaid-js/mermaid) 與 [Homebrew](https://github.com/Homebrew/brew)。採用 [MIT License](LICENSE) 開源。

<a id="community"></a>

<div align="center">
  <br />
  <table>
    <tr>
      <td align="center" width="220">
        <img src="docs/assets/wechat-qr.png" width="160" alt="掃碼加入 Noda 諾達畫板微信交流群" />
        <br />
        <sub><b>Noda 諾達畫板微信交流群</b><br />微信掃碼進群交流</sub>
      </td>
      <td align="center" width="220">
        <a href="https://t.me/noda_mac">
          <img src="docs/assets/telegram-qr.png" width="160" height="160" alt="加入諾達畫板 Telegram 交流群" />
        </a>
        <br />
        <sub><b>Telegram 交流群</b><br /><a href="https://t.me/noda_mac">t.me/noda_mac</a></sub>
      </td>
    </tr>
  </table>
</div>
