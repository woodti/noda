<div align="center">

<img src="docs/assets/icon.png" width="104" height="104" alt="Noda App Icon" />

# Noda

### Laissez Claude Code et Codex dessiner vos architectures — puis peaufinez-les nativement sur macOS.

*Chaleur croquis Excalidraw × précision Draw.io · CLI `noda` et Agent Skill intégrés · 100 % Swift, zéro Electron*

<p>
  <a href="https://woodui.com/noda/fr/"><img src="https://img.shields.io/badge/Website-woodui.com%2Fnoda-4263EB?style=flat-square" alt="Site officiel" /></a>
  <a href="https://woodui.com/noda/fr/templates/"><img src="https://img.shields.io/badge/Templates-10%20Mod%C3%A8les%20Gratuits-0EA5E9?style=flat-square" alt="Modèles" /></a>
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
  <a href="README.es.md">Español</a> ·
  <b>Français</b>
</p>

<p>
  <a href="#utiliser-avec-claude-code-et-codex">Claude Code &amp; Codex</a> ·
  <a href="#double-moteur-visuel">Double style</a> ·
  <a href="#cartes-mentales-et-tableaux-éditables">Cartes mentales &amp; tableaux</a> ·
  <a href="#comparatif">Comparatif</a> ·
  <a href="#installation">Installation</a> ·
  <a href="https://woodui.com/noda/fr/download/">Télécharger</a>
</p>

<br />

<img src="docs/assets/hero-showcase.gif" alt="Démo Noda macOS : styles croquis et Blueprint, schémas d’architecture, cartes mentales et tableaux" width="100%" />

</div>

---

> **Ne vous contentez plus de schémas ASCII statiques ou de blocs Mermaid jetables dans le terminal.**
> **Noda** est un tableau blanc infini et outil de schématisation **100 % natif en Swift pour macOS 26+ (Apple Silicon)** (open source MIT, sans Electron ni dépendance externe). Grâce à sa CLI **`noda`** intégrée et son **Agent Skill**, **Claude Code**, **Codex**, **Cursor** et **OpenCode** créent et modifient chirurgicalement vos tableaux `.noda` avec rechargement à chaud et annulation en une touche (`⌘Z`).
>
> 🌐 **Site officiel** : [woodui.com/noda/fr](https://woodui.com/noda/fr/) · 🧩 **Modèles** : [10 modèles gratuits](https://woodui.com/noda/fr/templates/)

---

## Utiliser avec Claude Code et Codex

### 1. Installer Noda et la CLI `noda`

```bash
brew install --cask woodti/tap/noda
```

*(Si vous installez le DMG manuellement : `ln -sf /Applications/Noda.app/Contents/Helpers/noda /opt/homebrew/bin/noda`.)*

### 2. Ajouter le plugin officiel ou l’Agent Skill

| Outil | Commande |
| :--- | :--- |
| **Claude Code** (Plugin officiel) | `/plugin install noda --marketplace woodti/noda` |
| **Codex / Cursor / OpenCode / Claude Code** | `npx skills add woodti/noda` |

### 3. Demandez vos schémas en langage naturel

- *« Analyse ce dépôt et dessine l’architecture des services dans Noda en style Blueprint. »*
- *« Lis le tableau `Order Service` et ajoute un cache Redis ainsi qu’une DLQ Kafka sans déplacer les nœuds existants. »*
- *« Exporte `Order Service` en PNG 2× vers `./docs/architecture.png` pour la PR. »*

---

## Double moteur visuel

Basculez le même schéma en un clic entre le **style croquis façon Excalidraw** et la **précision vectorielle façon Draw.io**, avec **7 thèmes** (dont Engineering Blueprint et Midnight), **5 grilles infinies** et des classeurs multipages (`⌘T`).

<table>
  <tr>
    <td align="center" width="50%">
      <img src="docs/assets/style-sketchy.png" alt="Style croquis sur papier chaud" />
      <br />
      <sub><b>Croquis · Warm Paper</b> — idéal pour le brainstorming et les RFC</sub>
    </td>
    <td align="center" width="50%">
      <img src="docs/assets/style-blueprint.png" alt="Style architecture Blueprint" />
      <br />
      <sub><b>Architecture · Blueprint</b> — vecteurs nets et connecteurs orthogonaux prêts pour revue</sub>
    </td>
  </tr>
</table>

---

## Cartes mentales et tableaux éditables

- **Cartes mentales natives (`M`)** : `Tab` pour un nœud enfant, `⌘↩` pour un nœud frère, 3 mises en page automatiques (équilibrée, arbre droit, organigramme) et repli de branches.
- **Tableaux Markdown interactifs (`G`)** : Collez n’importe quel tableau Markdown (`⌘V`), éditez les cellules directement et ajustez la largeur des colonnes à la souris.
- **Dossiers locaux et recherche instantanée (`⇧⌘O` / `⌘F`)** : Fichiers JSON ouverts dans `~/Documents/Noda/`, import/export bidirectionnel `.excalidraw` et Mermaid, et indexation macOS Spotlight.

---

## Comparatif

| Fonctionnalité | Noda | Excalidraw | Draw.io | Apple Freeform |
| :--- | :---: | :---: | :---: | :---: |
| **CLI + Agent Skill pour Claude Code / Codex** | ✅ Intégré + Live Reload | ❌ | ❌ | ❌ |
| **Natif Swift (zéro Electron)** | ✅ Swift pur | ❌ Web / PWA | ❌ Electron / Web | ✅ Natif |
| **Bascule Croquis ↔ Architecture en 1 clic** | ✅ Double moteur | Croquis seul | Architecture seule | ❌ |
| **Cartes mentales & tableaux Markdown natifs** | ✅ Intégré | ❌ | Partiel | ❌ |
| **Dossiers locaux + galerie + Spotlight** | ✅ Local-first | Manuel | Manuel | iCloud seul |
| **Mermaid & `.excalidraw` bidirectionnel** | ✅ Les deux | Import seul | Partiel | ❌ |
| **Open Source & gratuit à vie** | ✅ MIT | ✅ MIT | ✅ Apache-2.0 | Propriétaire |

---

## Installation

> **Prérequis** : macOS 26.0+ · Apple Silicon (série M) · Signé Apple Developer ID et notarisé

```bash
brew install --cask woodti/tap/noda
```

Également disponible en DMG notarisé sur [GitHub Releases](https://github.com/woodti/noda/releases/latest) ou [woodui.com/noda/fr/download](https://woodui.com/noda/fr/download/).

---

## Remerciements et licence

Partagé avec la communauté [LINUX DO](https://linux.do/). Inspiré par [Excalidraw](https://github.com/excalidraw/excalidraw), [Rough.js](https://github.com/rough-stuff/rough), [Draw.io](https://github.com/jgraph/drawio), [tldraw](https://github.com/tldraw/tldraw), [Mermaid](https://github.com/mermaid-js/mermaid) et [Homebrew](https://github.com/Homebrew/brew). Publié sous [MIT License](LICENSE).

<a id="community"></a>

<div align="center">
  <br />
  <table>
    <tr>
      <td align="center" width="220">
        <img src="docs/assets/wechat-qr.png" width="160" alt="Groupe WeChat Noda" />
        <br />
        <sub><b>Groupe WeChat · Noda</b><br />Scanner avec WeChat</sub>
      </td>
      <td align="center" width="220">
        <a href="https://t.me/noda_mac">
          <img src="docs/assets/telegram-qr.png" width="160" height="160" alt="Communauté Telegram Noda" />
        </a>
        <br />
        <sub><b>Communauté Telegram</b><br /><a href="https://t.me/noda_mac">t.me/noda_mac</a></sub>
      </td>
    </tr>
  </table>
</div>
