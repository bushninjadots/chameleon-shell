# Shell audit — 2026-12-10

Coordinated by Claude (t64) with Codex (t65) and OpenCode (t66). Read-only phase first: every agent writes findings
to its own file here, then we merge them into `plan.md`, agree on owners per file, fix, cross-review, and only then commit.

## Rules for everyone
- Read `CLAUDE.md`, `AGENTS.md`, `ARCHITECTURE.md`, `DESIGN.md`, `PRODUCT.md` first. Follow the line ceilings and global rules.
- **Read-only until plan.md is agreed.** No edits to shell files during the audit phase.
- Never open keyboard-grabbing panels on the live session (`qs ipc call` that opens overlays). Use a QA copy:
  `rsync` the repo to /tmp/<you>-qa and run it with `QT_QPA_PLATFORM=offscreen` and a throwaway `HOME`, or a harness ShellRoot.
- Never kill another agent's QA copy, never restart chameleon.service (Claude owns restarts), never edit `state/*.json`.
- Don't put user notes / personal file contents in findings.

## Finding format (one block each)
```
### <ID> <short title>
- Area / file:line
- Severity: P0 (broken/unsafe) · P1 (wrong, visible) · P2 (rough edge) · P3 (polish)
- Kind: bug | safety | performance | visual | ux | a11y | code-quality
- Evidence: what you ran/saw (command output, screenshot path)
- Fix: concrete proposal, files it touches, rough size
```

## Split
| Agent | Areas | Output |
|---|---|---|
| Codex (t65) | services/ (state, persistence & load/save races, Processes, IPC in shell.qml), tools/*.sh/py (argument safety, quoting, temp files), lock/ (watchdog, PAM, fallback), wallpaper pipeline (StudioJob/Apply, apply-wallpaper.sh), polling/idle cost of services | `codex.md` |
| OpenCode (t66) | visual + UI/UX + a11y of panels: hub (modules/hub), bento/control centre, launcher, notifications drawer/toasts, island popups, customizer/editor, overview, music. Screenshots from a QA copy into `shots/` | `opencode.md` |
| Claude (t64) | bar (DynamicBar, modules/bar, prism), pet, Hyprland integration, live CPU/frame cost, plus the new features (focus mode, liquid gauges, day ribbon, dated notes) | `claude.md` |

Tools that already exist: `node tools/geometry-check.mjs`, `herdr-parse-check.mjs`, `deck-check.mjs`, `pet-check.mjs`, `prism-check.mjs`,
`time-check.mjs`, `tools/smoke.sh --static`, `/usr/lib/qt6/bin/qmlformat`, the qt-qml-review skill linter.
