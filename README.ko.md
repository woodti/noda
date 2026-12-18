<div align="center">

<img src="docs/assets/icon.png" width="104" height="104" alt="Noda App Icon" />

# Noda

### Claude Code·Codex로 아키텍처 다이어그램을 그리고, macOS 네이티브 캔버스에서 다듬으세요

*Excalidraw 손그림 감성 × Draw.io 정밀 아키텍처 · `noda` CLI &amp; Agent Skill 내장 · Pure Swift (Electron 없음)*

<p>
  <a href="https://woodui.com/noda/ko/"><img src="https://img.shields.io/badge/Website-woodui.com%2Fnoda-4263EB?style=flat-square" alt="공식 웹사이트" /></a>
  <a href="https://woodui.com/noda/ko/templates/"><img src="https://img.shields.io/badge/Templates-10%20Free%20Boards-0EA5E9?style=flat-square" alt="템플릿 센터" /></a>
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
  <b>한국어</b> ·
  <a href="README.de.md">Deutsch</a> ·
  <a href="README.es.md">Español</a> ·
  <a href="README.fr.md">Français</a>
</p>

<p>
  <a href="#claude-code--codex와-함께-사용하기">Claude Code &amp; Codex</a> ·
  <a href="#듀얼-렌더링-엔진">듀얼 스타일</a> ·
  <a href="#마인드맵과-편집-가능한-테이블">마인드맵 &amp; 표</a> ·
  <a href="#비교">도구 비교</a> ·
  <a href="#설치">설치</a> ·
  <a href="https://woodui.com/noda/ko/download/">다운로드</a>
</p>

<br />

<img src="docs/assets/hero-showcase.gif" alt="Noda macOS 네이티브 화이트보드 데모: 손그림과 블루프린트 스타일, 마인드맵, 테이블" width="100%" />

</div>

---

> **터미널 채팅창의 정적인 ASCII 다이어그램이나 일회용 Mermaid 코드에 만족하지 마세요.**
> **Noda**는 macOS 26+(Apple Silicon) 전용 **Pure Swift 네이티브 무한 화이트보드 및 다이어그램 앱**(MIT 오픈소스, 외부 의존성 없음)입니다. 내장된 **`noda` CLI**와 **Agent Skill**을 통해 **Claude Code**, **Codex**, **Cursor**, **OpenCode**가 코드베이스에서 `.noda` 다이어그램을 직접 생성하고 부분 패치할 수 있으며, 열려 있는 Noda 창이 실시간으로 핫 리로드됩니다(`⌘Z` 단일 단계 실행 취소 지원).
>
> 🌐 **공식 사이트**: [woodui.com/noda/ko](https://woodui.com/noda/ko/) · 🧩 **무료 템플릿**: [템플릿 센터](https://woodui.com/noda/ko/templates/)

---

## Claude Code / Codex와 함께 사용하기

### 1. Noda 앱과 `noda` CLI 설치

```bash
brew install --cask woodti/tap/noda
```

*(DMG로 직접 설치한 경우 `ln -sf /Applications/Noda.app/Contents/Helpers/noda /opt/homebrew/bin/noda`를 실행하세요.)*

### 2. 공식 플러그인 또는 Agent Skill 추가

| AI 코딩 도구 | 설치 명령어 |
| :--- | :--- |
| **Claude Code** (공식 플러그인) | `/plugin install noda --marketplace woodti/noda` |
| **Codex / Cursor / OpenCode / Claude Code** | `npx skills add woodti/noda` |

### 3. 에이전트에게 바로 다이어그램 요청하기

- *"이 저장소를 분석해서 Noda에서 블루프린트 스타일의 서비스 아키텍처 다이어그램을 그려서 열어줘."*
- *"Noda의 `Order Service` 보드를 읽고 기존 배치를 건드리지 말고 Redis 캐시와 Kafka DLQ를 추가해줘."*
- *"`docs/rfc-auth.md`를 마인드맵과 SLA 비교표 2페이지 구성으로 만들어줘."*
- *"PR에 첨부할 수 있게 `./docs/architecture.png`로 2× PNG 내보내기 해줘."*

`noda patch`로 보드를 수정하면 열려 있는 **Noda.app이 뷰포트를 유지한 채 실시간 리로드**하며, 직전 상태를 Undo 스냅샷으로 저장해 `⌘Z`로 언제든 되돌릴 수 있습니다.

---

## 듀얼 렌더링 엔진

같은 다이어그램을 클릭 한 번으로 **Excalidraw 손그림 스타일**과 **Draw.io 정밀 아키텍처 스타일**로 전환할 수 있습니다. **7가지 테마**(웜 페이퍼, 퓨어 화이트, 세이지, 미스트, 엔지니어링 블루프린트, 미드나이트, 시스템 자동)와 **5가지 그리드 배경**, 다중 페이지 워크북(`⌘T`)을 지원합니다.

<table>
  <tr>
    <td align="center" width="50%">
      <img src="docs/assets/style-sketchy.png" alt="손그림 스타일 웜 페이퍼" />
      <br />
      <sub><b>손그림 · 웜 페이퍼</b> — 브레인스토밍과 초기 RFC 구상에 최적화</sub>
    </td>
    <td align="center" width="50%">
      <img src="docs/assets/style-blueprint.png" alt="아키텍처 블루프린트 스타일" />
      <br />
      <sub><b>정밀 아키텍처 · 블루프린트</b> — 기술 리뷰 문서에 바로 쓰는 선명한 직교 벡터</sub>
    </td>
  </tr>
</table>

---

## 마인드맵과 편집 가능한 테이블

<div align="center">
  <img src="docs/assets/canvas-workflow.gif" alt="Liquid Glass 플로팅 툴바, 인스펙터, 다중 레이아웃 마인드맵 데모" width="100%" />
</div>

<br />

- **네이티브 인터랙티브 마인드맵 (`M`)**: `Tab`으로 하위 노드, `⌘↩`로 형제 노드를 빠르게 확장. 균형 / 오른쪽 트리 / 조직도 3가지 자동 레이아웃과 브랜치 접기 지원.
- **편집 가능한 테이블 (`G`)**: 셀 인라인 편집과 열 너비 드래그를 지원하며, **Markdown 표를 `⌘V`로 붙여넣기**만 하면 즉시 인터랙티브 표로 변환됩니다.
- **로컬 폴더 갤러리 & 즉시 검색 (`⇧⌘O` / `⌘F`)**: `~/Documents/Noda/` 실제 폴더와 1:1 매핑되며 `.excalidraw`·Mermaid 양방향 변환, SVG / 2× PNG 내보내기, macOS Spotlight를 지원합니다.

---

## 비교

| 기능 | Noda | Excalidraw | Draw.io | Apple Freeform |
| :--- | :---: | :---: | :---: | :---: |
| **Claude Code & Codex CLI + Agent Skill** | ✅ 내장 + 실시간 리로드 | ❌ | ❌ | ❌ |
| **Pure Swift 네이티브 (Electron 없음)** | ✅ Pure Swift | ❌ Web / PWA | ❌ Electron / Web | ✅ 네이티브 |
| **손그림 ↔ 아키텍처 원클릭 전환** | ✅ 듀얼 엔진 | 손그림만 | 아키텍처만 | ❌ |
| **네이티브 마인드맵 & Markdown 표** | ✅ 기본 내장 | ❌ | 일부 지원 | ❌ |
| **실제 로컬 폴더 + 썸네일 갤러리** | ✅ 로컬 우선 | 수동 관리 | 수동 관리 | iCloud 전용 |
| **Mermaid & `.excalidraw` 양방향 호환** | ✅ 모두 지원 | 가져오기만 | 일부 지원 | ❌ |
| **오픈소스 & 평생 무료** | ✅ MIT | ✅ MIT | ✅ Apache-2.0 | 무료(비공개) |

---

## 설치

> **요구 사양**: macOS 26.0+ · Apple Silicon (M 시리즈) · Apple Developer ID 서명 및 공증 완료

```bash
# 권장: Homebrew로 Noda.app과 noda CLI 함께 설치
brew install --cask woodti/tap/noda
```

또는 [GitHub Releases](https://github.com/woodti/noda/releases/latest) 및 [공식 다운로드 페이지](https://woodui.com/noda/ko/download/)에서 공증된 DMG를 내려받을 수 있습니다.

---

## 감사의 말 및 라이선스

[LINUX DO](https://linux.do/) 커뮤니티와 함께 공유되며, [Excalidraw](https://github.com/excalidraw/excalidraw), [Rough.js](https://github.com/rough-stuff/rough), [Draw.io](https://github.com/jgraph/drawio), [tldraw](https://github.com/tldraw/tldraw), [Mermaid](https://github.com/mermaid-js/mermaid), [Homebrew](https://github.com/Homebrew/brew)에 깊은 감사를 전합니다. [MIT License](LICENSE)로 배포됩니다.

<a id="community"></a>

<div align="center">
  <br />
  <table>
    <tr>
      <td align="center" width="220">
        <img src="docs/assets/wechat-qr.png" width="160" alt="Noda WeChat 그룹 QR" />
        <br />
        <sub><b>WeChat 그룹 · Noda 交流群</b><br />WeChat으로 스캔하여 참여</sub>
      </td>
      <td align="center" width="220">
        <a href="https://t.me/noda_mac">
          <img src="docs/assets/telegram-qr.png" width="160" height="160" alt="Noda Telegram 커뮤니티" />
        </a>
        <br />
        <sub><b>Telegram 커뮤니티</b><br /><a href="https://t.me/noda_mac">t.me/noda_mac</a></sub>
      </td>
    </tr>
  </table>
</div>
