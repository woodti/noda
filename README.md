<div align="center">

<img src="docs/assets/icon.png" width="104" height="104" alt="诺达画板 Noda App Icon" />

# 诺达画板 · Noda

### 纯 Swift 零依赖、零 Electron、本地优先的轻量 macOS 原生无限白板，支持 AI Agent

*Excalidraw 手绘温度 × Draw.io 架构精度 · 约 5 MB 轻量化体积 · 内置 `noda` CLI &amp; Claude Code / Codex Skill*

<p>
  <a href="https://woodui.com/noda/"><img src="https://img.shields.io/badge/Website-woodui.com%2Fnoda-4263EB?style=flat-square" alt="官方网站" /></a>
  <a href="https://woodui.com/noda/templates/"><img src="https://img.shields.io/badge/Templates-10%E5%A5%97%E5%85%8D%E8%B4%B9%E6%A8%A1%E6%9D%BF-0EA5E9?style=flat-square" alt="模板中心" /></a>
  <a href="https://github.com/woodti/noda/releases/latest"><img src="https://img.shields.io/github/v/release/woodti/noda?style=flat-square&color=4263EB&label=Release" alt="Latest Release" /></a>
  <img src="https://img.shields.io/badge/macOS-26%2B%20Apple%20Silicon-111827?style=flat-square&logo=apple&logoColor=white" alt="macOS 26+ Apple Silicon" />
  <img src="https://img.shields.io/badge/Swift-Pure%20Native-F05138?style=flat-square&logo=swift&logoColor=white" alt="Pure Swift" />
  <img src="https://img.shields.io/badge/Apple-Notarized-0CA678?style=flat-square&logo=apple&logoColor=white" alt="Apple Notarized" />
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-7950F2?style=flat-square" alt="MIT License" /></a>
  <a href="https://linux.do/"><img src="https://img.shields.io/badge/LINUX%20DO-%E6%96%B0%E7%9A%84%E7%90%86%E6%83%B3%E5%9E%8B%E7%A4%BE%E5%8C%BA-f8c12c?style=flat-square" alt="LINUX DO" /></a>
  <a href="https://t.me/noda_mac"><img src="https://img.shields.io/badge/Telegram-%E4%BA%A4%E6%B5%81%E7%BE%A4-26A5E4?style=flat-square&logo=telegram&logoColor=white" alt="Telegram 交流群" /></a>
  <a href="#community"><img src="https://img.shields.io/badge/WeChat-%E5%BE%AE%E4%BF%A1%E4%BA%A4%E6%B5%81%E7%BE%A4-07C160?style=flat-square&logo=wechat&logoColor=white" alt="微信交流群" /></a>
</p>

<p>
  <b>简体中文</b> ·
  <a href="README.en.md">English</a> ·
  <a href="README.zh-TW.md">繁體中文</a> ·
  <a href="README.ja.md">日本語</a> ·
  <a href="README.ko.md">한국어</a> ·
  <a href="README.de.md">Deutsch</a> ·
  <a href="README.es.md">Español</a> ·
  <a href="README.fr.md">Français</a>
</p>

<p>
  <a href="#接入-claude-code-与-codex">Claude Code &amp; Codex</a> ·
  <a href="#双风格与主题工作室">双风格引擎</a> ·
  <a href="#丝滑创作思维导图表格与排版">导图与表格</a> ·
  <a href="#为什么选择诺达画板">横向对比</a> ·
  <a href="#安装与使用">安装方式</a> ·
  <a href="#community">微信 / TG 交流群</a> ·
  <a href="https://woodui.com/noda/docs/cli-and-agent-skill/">CLI 文档</a>
</p>

<br />

<img src="docs/assets/hero-showcase.gif" alt="诺达画板 Noda 实机演示：双风格切换、工程蓝图、思维导图与交互表格" width="100%" />

</div>

---

> **纯 Swift 零第三方依赖、零 Electron、本地优先、体积小巧的 macOS 原生无限白板与架构画图工具（MIT 永久免费开源）。**
> 融合 **Excalidraw 手绘质感** 与 **Draw.io 精准架构风**，自带多布局思维导图、可编辑表格、本地文件夹画廊与毫秒级拼音搜索；同时原生支持 **AI Agent**（内置 `noda` CLI 与 Agent Skill，支持 **Claude Code**、**Codex**、**Cursor**、**OpenCode** 直接建图、局部补丁改图与实时热重载，也可在应用内接入 DeepSeek / Ollama / Apple Intelligence）。
>
> 🌐 **官网**：[woodui.com/noda](https://woodui.com/noda/) · 🧩 **免费模板中心**：[10 套开源模板](https://woodui.com/noda/templates/) · 📖 **CLI 文档**：[CLI 与 Agent Skill 指南](https://woodui.com/noda/docs/cli-and-agent-skill/)

---

## 接入 Claude Code 与 Codex

30 秒让你的 AI 编程助手直接调用诺达画板画图、改图、出图：

### 1. 安装诺达画板与 `noda` 命令行

```bash
brew install --cask woodti/tap/noda
```

*（通过 DMG 手动安装时，运行 `ln -sf /Applications/Noda.app/Contents/Helpers/noda /opt/homebrew/bin/noda` 即可将内置 CLI 加入 PATH。）*

### 2. 安装官方插件或 Agent Skill

| 工具 | 安装命令 |
| :--- | :--- |
| **Claude Code**（官方插件） | `/plugin install noda --marketplace woodti/noda` |
| **Codex / Cursor / OpenCode / Claude Code** | `npx skills add woodti/noda` |

### 3. 直接在对话里让 AI 画图

- 「读一下这个仓库的服务调用链路，用工程蓝图风格在 Noda 里画出系统架构图并打开」
- 「读取 Noda 里的《订单服务架构》，加上 Redis 缓存和 Kafka 死信队列，不要打乱现有排版」
- 「把 `docs/rfc-auth.md` 做成一页思维导图 + 一页 SLA 对比表格」
- 「把这张架构图导出 2× 高清 PNG 到 `./docs/architecture.png` 放进 PR」

### 实时热重载 + 单步 `⌘Z` 撤销

当 Claude Code / Codex 通过 `noda patch` 修改你正在 **Noda.app** 中打开的画板时，画布会保持视口**自动热重载**并压入一步 Undo 快照——不满意随时 `⌘Z` 一键还原，满意就直接手动拖排版。

<details>
<summary><b>展开查看 <code>noda</code> CLI 常用命令</b></summary>

```bash
# 用 Mermaid 直接创建架构图并在 Noda.app 中打开
noda create "订单服务架构" --style architectural --theme blueprint --bg grid --mermaid - --open <<'EOF'
flowchart LR
  Client[Web & iOS] --> GW[API Gateway]
  GW --> Order[订单服务]
  Order --> DB[(PostgreSQL)]
  Order --> Cache[(Redis)]
EOF

# 列出画板 & 读取 Token 优化语义 JSON（含节点引用 n1, n2, e1...）
noda list
noda read "订单服务架构" --format json

# 对已有画板做局部增量补丁（增/改/删节点、连线、分组、换肤，不重画整张图）
noda patch "订单服务架构" --open <<'EOF'
{
  "summary": "补充 Kafka 事件总线",
  "operations": [
    { "op": "createNode", "ref": "mq", "kind": "database", "role": "queue", "text": "Kafka", "near": "n3", "placement": "below", "stroke": "purple", "fill": "fillPurple" },
    { "op": "connect", "from": "n3", "to": "mq", "label": "OrderCreated", "routing": "orthogonal" }
  ]
}
EOF

# 原生思维导图、Markdown 表格、多分页工作簿与无头高清导出
noda mindmap "版本路线图" --outline @roadmap.md --layout balanced --open
noda table "订单服务架构" --new-page "服务 SLA" --markdown @slas.md
noda export "订单服务架构" --to ./docs/architecture.png --scale 2
noda schema   # 查看完整 CanvasPatchBatch JSON 协议定义
```

</details>

---

## 双风格与主题工作室

同一张图，既能用来头脑风暴，也能直接放进技术评审文档。底部一键切换 **Excalidraw 手绘质感** 与 **Draw.io 精准架构风**，配合 **7 套精选画布主题**（暖纸白、纯净白、护眼青、晴空蓝、工程蓝图、暗夜深空、跟随系统）与 **5 种无限底纹**（点阵、工程方格、30° 等距网格、横线、纯色）。

<table>
  <tr>
    <td align="center" width="50%">
      <img src="docs/assets/style-sketchy.png" alt="Excalidraw 手绘质感 + 暖纸白点阵" />
      <br />
      <sub><b>手绘质感 · 暖纸白</b> — 轻松表达构思，自带手绘温度</sub>
    </td>
    <td align="center" width="50%">
      <img src="docs/assets/style-blueprint.png" alt="Draw.io 精准架构风 + 工程蓝图主题" />
      <br />
      <sub><b>精准架构 · 工程蓝图</b> — 锐利矢量与正交路由，汇报直接可用</sub>
    </td>
  </tr>
</table>

- **多分页工作簿（`⌘T`）**：在同一份画板内自由组织「系统架构」「思维导图」「版本排期」等多张画布。
- **智能锚点连线**：悬停节点边缘直接拉出吸附箭头，移动节点自动跟随重路由，支持曲线、直线与 90° 正交线。

---

## 丝滑创作：思维导图、表格与排版

不止是画框框和箭头——诺达将工程师与产品经理最高频的 **架构图、思维导图、数据表格** 融于同一张无限画布，全键盘流畅操作。

<div align="center">
  <img src="docs/assets/canvas-workflow.gif" alt="悬浮文字排版条、属性检查器与思维导图三种自动布局演示" width="100%" />
</div>

<br />

- **原生交互式思维导图（`M`）**：`Tab` 新增子节点、`⌘↩` 新增同级节点，一键切换 **左右平衡 / 右侧展开 / 向下组织架构** 三种自动布局，支持分支折叠（`+N` 徽章）与 Markdown 大纲导入导出。
- **可编辑结构表格（`G`）**：双击单元格无边框直编，`Tab` / `⇧Tab` 连续跳转，拖拽竖线调列宽；直接 `⌘V` 粘贴任意 **Markdown 表格** 瞬间生成交互表格。
- **Liquid Glass 悬浮排版**：支持直接拖拽画文本框与双击图形编字；选中即浮现 macOS 26 Liquid Glass 排版条，拖动纯文本框四角可直接缩放字号。

---

## 本地画廊、拼音秒搜与内置 AI 工作室

所有画板以带 `schemaVersion` 的开放 JSON 保存在 `~/Documents/Noda/` 下，随时可用 Finder、Git 或 iCloud 管理备份。

<div align="center">
  <img src="docs/assets/ai-search-gallery.gif" alt="画廊文件夹、拼音首字母搜索、AI & Skills 工作室、Mermaid 双向编辑与 ⌘K 命令面板" width="100%" />
</div>

<br />

- **视觉画廊与本地文件夹（`⇧⌘O`）**：实时缩略图画廊，1:1 映射真实嵌套文件夹，支持置顶、移动分类与副本复制。
- **毫秒级全栈拼音搜索（`⌘F`）& 系统 Spotlight**：支持中文全拼与首字母（`jg` 秒中「架构」）、`#标签`、`@角色` 筛选与跨画板全文搜索，保存自动同步 CoreSpotlight。
- **应用内 AI & Skills 工作室（`⇧⌘A`）**：支持 DeepSeek（手动填 Key 或读取 `~/.env`）、Apple Intelligence 端侧模型、任意 OpenAI 兼容接口及本地 Ollama，可叠加 8 套内置与自定义 `SKILL.md`。
- **开放格式，拒绝锁定**：双向 **Mermaid 工作室（`⇧⌘M`）**、原生 `.excalidraw` 读写、矢量 **SVG** 与 **2× 高清 PNG**（`⇧⌘C` 一键复制）。
- **8 种原生界面语言**：简体中文、繁體中文、English、日本語、한국어、Deutsch、Español、Français。

---

## 为什么选择诺达画板

| 特性 | 诺达画板（Noda） | Excalidraw | Draw.io | Obsidian Canvas | Apple 无边记 |
| :--- | :---: | :---: | :---: | :---: | :---: |
| **Claude Code & Codex CLI + Agent Skill** | ✅ 内置 + 热重载 | ❌ | ❌ | 需手改 JSON | ❌ |
| **纯原生 macOS 性能（零 Electron）** | ✅ 纯 Swift 原生 | ❌ Web / PWA | ❌ Electron / Web | ❌ Electron | ✅ 原生 |
| **手绘质感 ↔ 精准架构一键切换** | ✅ 双引擎 | 仅手绘 | 仅架构 | 卡片连线 | ❌ |
| **原生思维导图（多布局）& 交互表格** | ✅ 深度原生 | ❌ | 部分支持 | Markdown 卡片 | ❌ |
| **真实本地文件夹 + 缩略图画廊** | ✅ 本地优先 | 需手动管理 | 需手动管理 | ✅ 本地 Vault | 仅 iCloud |
| **中文拼音全文秒搜 + Spotlight** | ✅ 毫秒跨画板 | ❌ | ❌ | 库内搜索 | 基础搜索 |
| **Mermaid & Excalidraw 双向互通** | ✅ 均支持 | 仅单向导入 | 部分支持 | 需插件 | ❌ |
| **开源 & 永久免费** | ✅ MIT 开源 | ✅ MIT | ✅ Apache-2.0 | 免费闭源 | 免费闭源 |

> 阅读完整选型指南：[2026 Mac 白板与画图工具对比（含 Miro / Canva 白板）](https://woodui.com/noda/blog/best-macos-whiteboard-diagram-tools-comparison/) · [Obsidian Canvas vs 诺达画板](https://woodui.com/noda/blog/obsidian-canvas-vs-noda/)

---

## 安装与使用

> **系统要求**：macOS 26.0+ · Apple Silicon（M 系列芯片）· 已通过 Apple Developer ID 签名与公证

### 方式一：Homebrew 安装（推荐，同时安装 App 与 `noda` CLI）

```bash
brew install --cask woodti/tap/noda
```

### 方式二：直接下载公证版 DMG

前往 [官网下载页](https://woodui.com/noda/download/) 或 [GitHub Releases](https://github.com/woodti/noda/releases/latest) 下载 `Noda-x.y.z-arm64.dmg`，拖入 **Applications** 即可使用；Spotlight 搜 `noda` 或 `诺达画板` 均可直接唤起。如需将内置 CLI 加入 PATH：

```bash
ln -sf /Applications/Noda.app/Contents/Helpers/noda /opt/homebrew/bin/noda
```

### 方式三：从源码编译

```bash
git clone https://github.com/woodti/noda.git
cd noda
./scripts/build-app.sh
open dist/Noda.app
```

---

## 常见问题与快捷键

<details>
<summary><b>常见问题（FAQ）</b></summary>

- **Claude Code / Codex 调用 `noda` 需要额外配置 AI API Key 吗？**
  不需要。`noda` CLI 完全本地离线运行，由你的编程 Agent 直接调用，不依赖应用内密钥。应用内 AI 工作室（`⇧⌘A`）为可选项。
- **画好的图怎么发给使用 Windows / Linux 的同事？**
  可在应用内或通过 `noda export` 导出标准 `.excalidraw`、矢量 SVG、2× PNG 或 Mermaid 代码。
- **是否支持多人浏览器实时同屏协作？**
  目前专注本地优先与 Git 文件协作；如果强依赖多人同屏协作，建议导出 `.excalidraw` 到网页版或使用 Miro。

</details>

<details>
<summary><b>完整键盘快捷键速查表</b></summary>

| 分类 | 快捷键 | 功能 |
| :--- | :--- | :--- |
| **画布导航** | `Space + 拖拽` / 双指滑动 | 平移无限画布 |
| | `⌘0` / `⌘1` | 重置缩放 / 适配全部内容 |
| | `⌘T` | 新建画布分页 |
| **核心工具** | `V` / `H` | 选择工具 / 抓手平移 |
| | `R` / `U` / `O` / `D` / `B` | 矩形 / 圆角卡片 / 椭圆 / 菱形 / 数据库 |
| | `A` / `L` / `P` / `T` | 箭头连线 / 直线 / 自由画笔 / 文本框 |
| | `N` / `M` / `G` / `F` | 便签 / 思维导图 / 可编辑表格 / 分组框 |
| **导图与表格** | `Tab` / `⌘↩` | 导图新增子节点 / 同级节点（表格内跳转单元格） |
| **搜索与效率** | `⌘F` | 毫秒级全栈搜索（支持拼音、`#标签`、`@角色`） |
| | `⌘K` | 聚焦风格命令面板 |
| | `⇧⌘O` | 打开画廊与文件夹总览 |
| | `⇧⌘A` / `⇧⌘M` | 打开 AI & Skills 工作室 / Mermaid 双向工作室 |
| **分享与导出** | `⇧⌘C` | 复制 2× 高清 PNG 到剪贴板 |
| | `⌘,` | 打开应用设置 |

</details>

---

## 致谢与交流群

本项目分享于 [LINUX DO](https://linux.do/) —— 真诚、友善、团结、专业的技术社区。

诺达画板（Noda）以纯 Swift 零第三方依赖原生构建，深受以下优秀开源项目启发与支持：

- [Excalidraw](https://github.com/excalidraw/excalidraw) & [Rough.js](https://github.com/rough-stuff/rough) — 手绘笔触质感与 `.excalidraw` 双向读写
- [Draw.io (diagrams.net)](https://github.com/jgraph/drawio) — 精准架构矢量风格、正交连线与多分页工作簿
- [tldraw](https://github.com/tldraw/tldraw) — 轻盈流畅的无限画布交互与本地优先理念
- [Mermaid](https://github.com/mermaid-js/mermaid) — 流程图与导图的文本 ↔ 画布双向转换
- [Homebrew](https://github.com/Homebrew/brew) — 顺滑的 macOS 一键安装体验

欢迎加入 **Noda 诺达画板微信交流群** 或 [Telegram 交流群](https://t.me/noda_mac)，也欢迎提交 [Issue](https://github.com/woodti/noda/issues) 或 Pull Request。本项目基于 [MIT License](LICENSE) 开源。

<a id="community"></a>

<div align="center">
  <br />
  <table>
    <tr>
      <td align="center" width="220">
        <img src="docs/assets/wechat-qr.png" width="160" alt="扫码加入 Noda 诺达画板微信交流群" />
        <br />
        <sub><b>Noda 诺达画板微信交流群</b><br />微信扫码进群交流（过期可提 Issue 更新）</sub>
      </td>
      <td align="center" width="220">
        <a href="https://t.me/noda_mac">
          <img src="docs/assets/telegram-qr.png" width="160" height="160" alt="扫码加入诺达画板 Telegram 交流群" />
        </a>
        <br />
        <sub><b>Telegram 交流群</b><br /><a href="https://t.me/noda_mac">t.me/noda_mac</a></sub>
      </td>
    </tr>
  </table>
  <br />
  <sub>用 Swift 为 macOS 原生打造 · 让人与 AI 编程工具并肩画图</sub>
</div>
