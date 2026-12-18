<div align="center">

<img src="docs/assets/icon.png" width="104" height="104" alt="Noda App Icon" />

# Noda

### Claude Code・Codex にアーキテクチャ図を描かせ、Mac ネイティブ白板で仕上げる

*Excalidraw 風手描き × Draw.io 風アーキテクチャ · `noda` CLI &amp; Agent Skill 内蔵 · Pure Swift（Electron 不使用）*

<p>
  <a href="https://woodui.com/noda/ja/"><img src="https://img.shields.io/badge/Website-woodui.com%2Fnoda-4263EB?style=flat-square" alt="公式サイト" /></a>
  <a href="https://woodui.com/noda/ja/templates/"><img src="https://img.shields.io/badge/Templates-10%20Free%20Templates-0EA5E9?style=flat-square" alt="テンプレート" /></a>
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
  <b>日本語</b> ·
  <a href="README.ko.md">한국어</a> ·
  <a href="README.de.md">Deutsch</a> ·
  <a href="README.es.md">Español</a> ·
  <a href="README.fr.md">Français</a>
</p>

<p>
  <a href="#claude-code--codex-と連携する">Claude Code &amp; Codex</a> ·
  <a href="#2つの描画エンジン">2つの描画スタイル</a> ·
  <a href="#マインドマップと編集可能なテーブル">マインドマップ &amp; 表</a> ·
  <a href="#他ツールとの比較">比較</a> ·
  <a href="#インストール">インストール</a> ·
  <a href="https://woodui.com/noda/ja/download/">ダウンロード</a>
</p>

<br />

<img src="docs/assets/hero-showcase.gif" alt="Noda macOS ホワイトボード デモ：手描きと設計図スタイル、マインドマップ、テーブル" width="100%" />

</div>

---

> **チャット内の静的な ASCII 図や使い捨ての Mermaid コードから卒業しましょう。**
> **Noda** は macOS 26+（Apple Silicon）向けの **Pure Swift ネイティブ無限ホワイトボード＆作図アプリ**（MIT オープンソース・外部依存ゼロ）です。内蔵の **`noda` CLI** と **Agent Skill** により、**Claude Code**・**Codex**・**Cursor**・**OpenCode** がコードベースから `.noda` 図面を直接作成・部分パッチ編集でき、開いている Noda ウィンドウがリアルタイムでホットリロードされます（`⌘Z` で 1 ステップ取り消し可能）。
>
> 🌐 **公式サイト**：[woodui.com/noda/ja](https://woodui.com/noda/ja/) · 🧩 **無料テンプレート**：[テンプレートセンター](https://woodui.com/noda/ja/templates/)

---

## Claude Code / Codex と連携する

### 1. Noda 本体と `noda` CLI をインストール

```bash
brew install --cask woodti/tap/noda
```

*(DMG から手動インストールした場合は `ln -sf /Applications/Noda.app/Contents/Helpers/noda /opt/homebrew/bin/noda` を実行してください。)*

### 2. 公式プラグイン / Agent Skill を追加

| AI コーディングツール | インストールコマンド |
| :--- | :--- |
| **Claude Code**（公式プラグイン） | `/plugin install noda --marketplace woodti/noda` |
| **Codex / Cursor / OpenCode / Claude Code** | `npx skills add woodti/noda` |

### 3. 自然言語でそのまま作図を依頼

- *「このリポジトリのサービス構成を読み取って、Noda でブループリント風のアーキテクチャ図を作って開いて」*
- *「Noda の `Order Service` ボードを読んで、既存レイアウトを崩さずに Redis キャッシュと Kafka DLQ を追加して」*
- *「`docs/rfc-auth.md` をマインドマップと SLA 比較表の 2 ページ構成で作って」*
- *「PR 用に `./docs/architecture.png` へ 2× PNG でエクスポートして」*

`noda patch` で既存のボードを更新すると、起動中の **Noda.app がビューポートを保ったまま自動ホットリロード**し、直前に Undo スナップショットを保存するため `⌘Z` でいつでも元に戻せます。

---

## 2つの描画エンジン

同じ図面をワンクリックで **Excalidraw 風の手描きテイスト** と **Draw.io 風のシャープなアーキテクチャ設計図** に切り替え可能。**7 種類のテーマ**（ウォームペーパー、ピュアホワイト、セージ、ミスト、ブループリント、ミッドナイト、システム連動）と **5 種類のグリッド背景**、マルチページワークブック（`⌘T`）に対応します。

<table>
  <tr>
    <td align="center" width="50%">
      <img src="docs/assets/style-sketchy.png" alt="手描きスタイル・ウォームペーパー" />
      <br />
      <sub><b>手描き · ウォームペーパー</b> — アイデア出しや RFC 検討に最適</sub>
    </td>
    <td align="center" width="50%">
      <img src="docs/assets/style-blueprint.png" alt="設計図スタイル・ブループリント" />
      <br />
      <sub><b>アーキテクチャ · ブループリント</b> — レビュー資料にそのまま使える精密ベクター</sub>
    </td>
  </tr>
</table>

---

## マインドマップと編集可能なテーブル

<div align="center">
  <img src="docs/assets/canvas-workflow.gif" alt="Liquid Glass ツールバー、インスペクター、マインドマップの自動レイアウト" width="100%" />
</div>

<br />

- **ネイティブ・マインドマップ（`M`）**：`Tab` で子ノード、`⌘↩` で兄弟ノードを素早く追加。左右バランス / 右展開 / 組織図の 3 レイアウトとブランチ折りたたみに対応。
- **編集可能な構造化テーブル（`G`）**：セルのインライン編集・列幅ドラッグに対応し、**Markdown テーブルを `⌘V` でそのまま貼り付け**て編集できます。
- **ローカルフォルダ管理 & 高速検索（`⇧⌘O` / `⌘F`）**：`~/Documents/Noda/` の実フォルダと連動し、`.excalidraw`・Mermaid の双方向入出力、SVG / 2× PNG エクスポート、macOS Spotlight に対応。

---

## 他ツールとの比較

| 機能 | Noda | Excalidraw | Draw.io | Apple フリーボード |
| :--- | :---: | :---: | :---: | :---: |
| **Claude Code & Codex CLI + Agent Skill** | ✅ 内蔵 + ホットリロード | ❌ | ❌ | ❌ |
| **Pure Swift ネイティブ（Electron なし）** | ✅ Pure Swift | ❌ Web / PWA | ❌ Electron / Web | ✅ ネイティブ |
| **手描き ↔ アーキテクチャ切替** | ✅ デュアルエンジン | 手描きのみ | 設計図のみ | ❌ |
| **マインドマップ & Markdown テーブル** | ✅ ネイティブ内蔵 | ❌ | 一部対応 | ❌ |
| **ローカルフォルダ + ギャラリー検索** | ✅ ローカルファースト | 手動管理 | 手動管理 | iCloud のみ |
| **Mermaid & `.excalidraw` 双方向対応** | ✅ 両対応 | インポートのみ | 一部対応 | ❌ |
| **オープンソース & 無料** | ✅ MIT | ✅ MIT | ✅ Apache-2.0 | 無料（非公開） |

---

## インストール

> **動作環境**：macOS 26.0+ · Apple Silicon（M シリーズ）· Apple Developer ID 署名・公証済み

```bash
# 推奨：Homebrew で Noda.app と noda CLI を一括インストール
brew install --cask woodti/tap/noda
```

または [GitHub Releases](https://github.com/woodti/noda/releases/latest) / [公式サイト](https://woodui.com/noda/ja/download/) から公証済み DMG をダウンロードできます。

---

## 謝辞とライセンス

[LINUX DO](https://linux.do/) コミュニティで公開され、[Excalidraw](https://github.com/excalidraw/excalidraw)・[Rough.js](https://github.com/rough-stuff/rough)・[Draw.io](https://github.com/jgraph/drawio)・[tldraw](https://github.com/tldraw/tldraw)・[Mermaid](https://github.com/mermaid-js/mermaid)・[Homebrew](https://github.com/Homebrew/brew) の思想とオープンフォーマットに敬意を表します。[MIT License](LICENSE) の下で公開されています。

<a id="community"></a>

<div align="center">
  <br />
  <table>
    <tr>
      <td align="center" width="220">
        <img src="docs/assets/wechat-qr.png" width="160" alt="Noda WeChat コミュニティ" />
        <br />
        <sub><b>WeChat グループ · Noda 交流群</b><br />WeChat でスキャンして参加</sub>
      </td>
      <td align="center" width="220">
        <a href="https://t.me/noda_mac">
          <img src="docs/assets/telegram-qr.png" width="160" height="160" alt="Noda Telegram コミュニティ" />
        </a>
        <br />
        <sub><b>Telegram コミュニティ</b><br /><a href="https://t.me/noda_mac">t.me/noda_mac</a></sub>
      </td>
    </tr>
  </table>
</div>
