# Chameleon Shell — Claude Code instructions

Quickshell (Qt6/QML) desktop shell for Hyprland, themed by Matugen. One parametric engine, live presets.
Full brief: `AGENTS.md` (design tokens, Figma decisions) and `ARCHITECTURE.md` (boundaries, ceilings, standards).
Read both before a non-trivial change. Folder-specific rules auto-load from `.claude/rules/`.

## Task tracking — Concord wins
- **Concord is the primary coordinator.** Run `start_work` before editing, `update_work` for progress,
  `finish_work` at the end (the workspace resolves to this repo; omit `workspace_id`). Never edit a file another agent has claimed.
- `bd` (Beads, block below) is secondary: use it for durable follow-up issues and `bd remember`.
  Where the Beads block says "use bd for ALL tracking", this section overrides it.

## Historical — do NOT act on
- `AGENTS.md` "Work split" (CHAM-1..6 owners, opencode quota): history, not current assignments.
- Figma pages 01–04 are design history; don't edit them.

## Verify (fastest first)
```bash
node tools/geometry-check.mjs                 # components/Geometry.js cutout cases
node tools/herdr-parse-check.mjs              # services/herdr/*.js parsers
node tools/deck-check.mjs                     # services/deck/DeckRank.js (Command Deck ranking)
node tools/security-check.mjs                 # Git folders, setup import, downloads, lock: what comes from outside can't take over
node tools/zen-stats-check.mjs                # Zen start page: statistics dates, escaping, panels and switches
/usr/lib/qt6/bin/qmlformat path/File.qml >/dev/null   # parse one QML file (Qt tools are NOT on PATH)
tools/reload-check.sh                         # after every QML edit: did the LIVE shell take it? (exit 4 = reload failed)
bash -n tools/x.sh ; python3 -m py_compile tools/x.py
tools/smoke.sh [--lock]   # full IPC smoke test — STOPS/RESTARTS the live chameleon.service; ask first
```
- **No screen (cloud session, phone):** `eval "$(tools/preview-setup.sh)"` once (sway, grim, Quickshell 0.3.2 via Nix), then
  `tools/preview.sh start | ipc <target> <fn> … | shot out.png ["x,y wxh"] | restart | stop` runs the working tree in a
  headless sway and screenshots it (software renderer: no ShaderEffects). With that PATH the offscreen checks run too.
- Run the shell by hand: `qs -p ~/.config/quickshell/chameleon`. Logs: `journalctl --user -u chameleon.service -n 40 --no-pager`.
- Full `qmllint` reports `qs.*` imports as unresolved (`.qmlls.ini` exists only while the shell runs) — treat that as noise.
- No package manifest. CI: `.github/workflows/checks.yml` runs every check (offscreen Quickshell included) on each push and
  fails only on a regression against `main` (`tools/ci-checks.sh run|compare`); results on the run's summary page.
  A check that needs a live desktop, a GPU or a missing program exits 77 with `SKIP <reason>` (`tools/check-env.mjs`), never on a wrong result.
  Work in small verifiable waves, never broad multi-subsystem rewrites.
- Hyprland config lives outside the repo: `~/.config/hypr/hyprland.lua` (Lua `hl.*` API; binds call `qs ipc … call chameleon <fn>`).
  `services/Hypr.qml` writes `~/.config/hypr/chameleon-runtime.lua`; `hl.animation` takes a table (`{ leaf = …, speed = … }`).
- Other agents run QA copies of the shell from `/tmp/…` (`pgrep -af quickshell`). A second set of bars or stale behaviour in a
  screenshot may be theirs; never kill them.

## Global rules (details in ARCHITECTURE.md §2–3)
- No `sh -c`, `bash -c` or inline Python in QML: argument arrays to `tools/*.sh|py` via `Quickshell.shellDir + "/tools/…"`.
- No hex colors outside `services/Theme.qml`, `services/state/ThemeState.qml`, `presets/*.json`. No literal font sizes — `Theme.sizeXs..sizeXl`.
- `Theme.signal` = focus/selection only; `Theme.nominal` = healthy/ON only; `Theme.warning` = faults only, always with stripes or `[!]`.
- Deep copies: `ShellState.clone()`, never `JSON.parse(JSON.stringify(...))`.
- `state/*.json` is live user state written by the shell — never edit it (a hook blocks this). Change defaults in `services/state/*.qml` or `presets/`.
- Changing a token in `Theme.qml` or a preset → also update the Figma `Matugen_Theme` variable (see AGENTS.md).

## Skills & tools for this repo (repo docs win on any conflict)
- Before a non-trivial change read `AGENTS.md`, `ARCHITECTURE.md`, `DESIGN.md`, `PRODUCT.md`; the long-range target is `design/master-spec.md` (optical glass, Bento, overview — mostly not built yet).
- QML: load `qt-qml` when writing/editing QML and run `qt-qml-review` on the changed files before finishing. `qt-ui-design` for layout/density/input;
  `qt-canvas2d` / `qt-qml-profiler` only when tuning Canvas or frame times. Look up Qt APIs with the Qt docs MCP (`qt_documentation_search`) instead of guessing
  `ShaderEffect`/`Shape` properties.
- Design: `impeccable` in **Operate** mode, aligned to `DESIGN.md`/`PRODUCT.md`.
- Motion: `60fps-animation`, `micro-interaction`, `accessible-animation`, `animation-principles`, `color-motion` (OKLCH interpolation for Matugen gradients).
  These are written for CSS/JS — translate to QML: animate `opacity`/`Translate`/`scale`, never `width`/`height`/margins; every duration through
  `Theme.animMs()`; gate timers, `FrameAnimation` and shader uniform updates on `visible && active && !Theme.reducedMotion`.
- Shaders: no `shader-glsl` skill is installed; use `glassmorphism` / `figma:figma-shaders` for ideas only, Qt docs MCP for `ShaderEffect` + `qsb`.
- Figma MCP when syncing tokens or screens (see "Figma mirror" in `AGENTS.md`).
- Don't pull video, marketing or web-framework packs (`.agents/skills/`, on the maintainer's computer only) into context for shell work.

<!-- BEGIN BEADS INTEGRATION v:1 profile:minimal hash:46cd31e7 -->
## Beads Issue Tracker

This project uses **bd (beads)** for issue tracking. Run `bd prime` to see full workflow context and commands.

### Quick Reference

```bash
bd ready              # Find available work
bd show <id>          # View issue details
bd update <id> --claim  # Claim work
bd close <id>         # Complete work
```

### Rules

- Use `bd` for ALL task tracking — do NOT use TodoWrite, TaskCreate, or markdown TODO lists
- Run `bd prime` for detailed command reference and session close protocol
- Use `bd remember` for persistent knowledge — do NOT use MEMORY.md files

**Architecture in one line:** issues live in a local Dolt DB; sync uses `refs/dolt/data` on your git remote; `.beads/issues.jsonl` is a passive export. See https://github.com/gastownhall/beads/blob/main/docs/core-concepts/sync-concepts.md for details and anti-patterns.

## Agent Context Profiles

The managed Beads block is task-tracking guidance, not permission to override repository, user, or orchestrator instructions.

- **Conservative (default)**: Use `bd` for task tracking. Do not run git commits, git pushes, or Dolt remote sync unless explicitly asked. At handoff, report changed files, validation, and suggested next commands.
- **Minimal**: Keep tool instruction files as pointers to `bd prime`; use the same conservative git policy unless active instructions say otherwise.
- **Team-maintainer**: Only when the repository explicitly opts in, agents may close beads, run quality gates, commit, and push as part of session close. A current "do not commit" or "do not push" instruction still wins.

## Session Completion

This protocol applies when ending a Beads implementation workflow. It is subordinate to explicit user, repository, and orchestrator instructions.

1. **File issues for remaining work** - Create beads for anything that needs follow-up
2. **Run quality gates** (if code changed) - Tests, linters, builds
3. **Update issue status** - Close finished work, update in-progress items
4. **Handle git/sync by active profile**:
   ```bash
   # Conservative/minimal/default: report status and proposed commands; wait for approval.
   git status

   # Team-maintainer opt-in only, unless current instructions forbid it:
   git pull --rebase
   bd dolt push
   git push
   git status
   ```
5. **Hand off** - Summarize changes, validation, issue status, and any blocked sync/commit/push step

**Critical rules:**
- Explicit user or orchestrator instructions override this Beads block.
- Do not commit or push without clear authority from the active profile or the current user request.
- If a required sync or push is blocked, stop and report the exact command and error.
<!-- END BEADS INTEGRATION -->
