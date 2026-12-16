---
name: noda
description: Create, read, surgically edit, and export native macOS architecture diagrams, flowcharts, mind maps, and tables in Noda (诺达画板) via the `noda` CLI so the user can immediately inspect and refine them on a native infinite canvas. Use whenever the user asks to visualize a codebase, draw an architecture diagram, flowchart, data pipeline, mind map, comparison table, or update an existing Noda board on macOS.
---

# Noda Diagramming Skill

Use the `noda` CLI to turn codebases, system designs, specs, and ideas into native, editable `.noda` diagrams that open directly in **Noda.app** on macOS.

Unlike static SVG/Mermaid dumps in chat, every diagram you write with `noda` becomes a real native board in `~/Documents/Noda` (with live reload and `⌘Z` undo in Noda.app), so the user can drag nodes, re-route arrows, toggle Sketchy ↔ Architectural styles, or export 2× PNG/SVG anytime.

## 1. Locate the `noda` CLI

Check if `noda` is on `$PATH`:

```bash
command -v noda || echo "/Applications/Noda.app/Contents/Helpers/noda"
```

- If `noda` is not on `$PATH` but `/Applications/Noda.app/Contents/Helpers/noda` exists, invoke `/Applications/Noda.app/Contents/Helpers/noda` directly (or suggest `ln -sf /Applications/Noda.app/Contents/Helpers/noda /opt/homebrew/bin/noda`).
- If neither exists, tell the user to install Noda first:
  ```bash
  brew install --cask woodti/tap/noda
  ```

## 2. Core Workflows

### A. Create a New Diagram and Open It in Noda

**Architecture / Flowcharts (Mermaid `flowchart` / `graph`)** — best for fast, clean initial layout:

```bash
noda create "Order Service Architecture" \
  --style architectural \
  --theme blueprint \
  --bg grid \
  --mermaid - \
  --open <<'EOF'
flowchart LR
  Client[Web & iOS App] --> GW[API Gateway\nJWT + Rate Limit]
  subgraph Core["Core Services"]
    GW --> Order[Order Service]
    GW --> Pay[Payment Service]
    Order --> MQ[(Kafka Events)]
    MQ --> Pay
  end
  Order --> DB[(PostgreSQL)]
  Order --> Cache[(Redis Cache)]
EOF
```

**Mind Maps (Markdown outline)** — best for RFC breakdowns, codebase maps, roadmaps:

```bash
noda create "Auth Refactor Plan" \
  --style sketchy \
  --theme paper \
  --layout balanced \
  --mindmap - \
  --open <<'EOF'
# Auth Refactor
- Session Layer
  - Short-lived JWT
  - Rotating Refresh Token
- Security Controls
  - PKCE for native clients
  - Revocation list in Redis
- Rollout
  - Dual-read migration
  - Canary 10% -> 100%
EOF
```

**Structured Tables (Markdown pipe table)** — best for API matrices, service SLAs, comparison tables:

```bash
noda create "Service Matrix" --table - --open <<'EOF'
| Service | Owner | Datastore | SLA |
| --- | --- | --- | --- |
| Gateway | Platform | Redis | 99.99% |
| Billing | Payments | Postgres | 99.95% |
| Search | Discovery | OpenSearch | 99.9% |
EOF
```

### B. Read & Surgically Patch an Existing Board

Always read the board first to inspect its semantic refs (`n1`, `n2`, `e1`, ...) before modifying it:

```bash
noda list
noda read "Order Service Architecture" --format json
```

Apply targeted edits with `noda patch` (running `Noda.app` live-reloads the board automatically and records an Undo snapshot so the user can press `⌘Z`):

```bash
noda patch "Order Service Architecture" --open <<'EOF'
{
  "summary": "Add Dead-Letter Queue and Alerting",
  "operations": [
    {
      "op": "createNode",
      "ref": "dlq",
      "kind": "database",
      "role": "queue",
      "text": "Kafka DLQ",
      "near": "n4",
      "placement": "below",
      "stroke": "red",
      "fill": "fillRed"
    },
    {
      "op": "connect",
      "from": "n4",
      "to": "dlq",
      "label": "on retry exhausted",
      "routing": "orthogonal",
      "dashed": true,
      "stroke": "red"
    }
  ]
}
EOF
```

Run `noda schema` anytime to check the complete list of supported `CanvasPatchBatch` operations (`createNode`, `updateNode`, `deleteNode`, `connect`, `createMindMap`, `addMindMapChildren`, `createTable`, `updateTableCell`, `groupInFrame`, `setBoardStyle`), node kinds, semantic roles, and colors.

### C. Multi-Page Workbooks

For complex systems (e.g., High-Level Architecture + Request Flow + Service Matrix), keep related views in one board using pages:

```bash
noda mermaid "Order Service Architecture" --new-page "Checkout Sequence" --open <<'EOF'
flowchart TD
  Cart --> Reserve[Reserve Inventory] --> Charge[Charge Card] --> Confirm[Emit OrderConfirmed]
EOF
noda table "Order Service Architecture" --new-page "Service SLAs" --markdown @slas.md
noda page "Order Service Architecture" --list
```

### D. Headless Export for Docs & PRs

```bash
noda export "Order Service Architecture" --to ./docs/architecture.png --scale 2
noda export "Order Service Architecture" --to ./docs/architecture.svg
noda export "Order Service Architecture" --to ./docs/architecture.excalidraw
```

## 3. Diagram Craft Guidelines

- **Choose the right visual mode**:
  - Technical architecture / system design / PR docs → `--style architectural` with `--theme blueprint --bg grid` or `--theme pureWhite --bg dots`.
  - Brainstorming / RFC exploration / mind maps → `--style sketchy --theme paper --bg dots`.
- **Keep diagrams scannable**: Aim for 6–14 core nodes per page. If a codebase has more modules, split across pages (`--new-page`) instead of cramming 30 boxes onto one page.
- **Label edges meaningfully**: Prefer concrete verbs/protocols (`gRPC`, `JWT`, `pub/sub`, `read-through`) over unlabeled arrows.
- **Use semantic shapes & roles**: Cylinders `[(DB)]` / `kind: "database"` for storage, diamonds `{Decision}` for branches, `subgraph` / `groupInFrame` for VPCs, tiers, or service boundaries.
- **Smart window reuse (`--open` vs `--new-window`)**: When `Noda.app` is already running, `--open` focuses the existing window for that board (or reuses the active window) and hot-reloads it without spawning duplicate windows. Pass `--new-window` only if the user explicitly asks to keep another board open side-by-side. For multi-step edits (`mermaid` followed by `patch`), you only need `--open` on the first or final step.
- **Respect privacy**: Never embed secrets, API keys, tokens, or real customer PII in diagram text or notes.
