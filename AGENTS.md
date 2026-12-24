# Chameleon Shell — shared brief for all agents (Claude Code + opencode)

> **MANDATORY PRE-FLIGHT RULE:** Before planning, creating, or modifying any file, read **`ARCHITECTURE.md`** and this file in full. Strictly enforce all Folder Boundaries, File Size Ceilings, Zero-`sh -c` Process rules, and `Theme.*` token rules defined in `ARCHITECTURE.md`. Never execute broad multi-subsystem rewrites in a single step—work in isolated, verifiable waves and test with `qs -p ~/.config/quickshell/chameleon` after each change.

Read this whole file before writing code. It is the single source of truth.
When the Figma design and the old markdown plan disagree, **the Figma design wins** (see "Resolved conflicts").

## What we are building
A Quickshell (Qt6/QML) desktop shell for Hyprland, colored by Matugen. One parametric engine renders
two looks from the same modules: a quiet "minimal islands" daily driver and a dense "cyber cockpit" HUD.
Switching is done live with sliders/presets, never by restarting.

Project root: `~/.config/quickshell/chameleon/`  · Run: `quickshell -p ~/.config/quickshell/chameleon`
Design source: `design/chameleon.fig` (decoded layer tree in `design/figma-layer-tree.txt`).

## Figma mirror (keep in sync when the look changes)
File https://www.figma.com/design/Vn3xVuZ1d6G5dm8tIXlInP — pages 01–04 = original design (history, don't edit).
05_Tokens_&_Compact_Spec: variables `Matugen_Theme` (modes Default · Monochrome, colours + compact sizes) and text
styles `Chameleon/*`. 06_Live_Components: components bound to those variables. 07_Live_Screens: desktops and
overlays composed from instances (minimal, cockpit, HUD max, edit mode + inspector, lock, launcher, power,
notifications, clock drawer, Wi-Fi drawer, mixer, SYS.CFG, keys, wallpaper switcher). Change a token in services/Theme.qml or presets → change the variable too.

## COMPACT SPEC (user, 2026-11-27: "thin, neat, sharp, crisp" — overrides Figma sizes)
- Type: Theme.sizeXs 9 · sizeSm 10 · sizeMd 11 · sizeLg 12 · sizeXl 18. Never literal font sizes.
- Bar 28–30px tall (brutalist 24), screen inset 6–8px, island gap 8, inner padding 10, module spacing 14.
- Workspace pills 20×18 (full density 18×14), spacing 4. Notch tabs 12–16px deep, slope = depth.
- Corners: soft 4px, pill = 999 (clamped), chamfer 6–8px. Strokes 1px; accents ≤ 2px. Snap to whole/half pixels.
- Clamps 16px / 2px; window tabs 12–14px tall. Sliders: 6px track, 3px thumb. Toggles 22px tall.
- Drawers/panels ≤ 430px wide, padding 10–12, row spacing 4–7. HUD cards ≤ 240×150, padding 8, header 15px.
- HUD rails 22px, bottom strip 16px; MAX HUD window gaps 28 (sides) / 20 (bottom).

## Design tokens (verified from the .fig — use these exact values)
| Token | Hex | Use |
|---|---|---|
| chassisBase | `#111214` | main background (glass variants: `#0E151D`@85%, `#0A0F15`@92%, `#070A0E`@96%) |
| chassisSurface | `#1C1E22` | raised bays, clock island, cards |
| chassisElevated | `#25282E` | inactive slider segments, button wells |
| strokeHairline | `#E5E5E5` @ 22% | 1px dividers/outlines |
| textPrimary | `#F2F2F0` (secondary: same @ 65%) | clocks, active labels |
| textMuted | `#7A7E85` | telemetry labels, ticks |
| accentSignal | `#FF4D29` | focus / selection / slider fill ONLY |
| accentNominal | `#B8FF2C` | healthy / ON ONLY |
| accentWarning | `#FFB800` | faults ONLY, always with hazard stripes + `[!]` |

Font: **JetBrains Mono** only (Regular/Medium/Bold), tabular numbers. Sizes used: 8, 9, 10, 11, 12, 13, 14, 16, 18, 26, 46.
Selection must never look like an error: signal = solid line/fill/brackets; warning = amber + stripes + `[!]`.

## Components in the design (name → size)
**Primitives** (Figma page 01)
- `Decal/Hazard_Bar` 120x12, variants Signal (vermilion) / Nominal (lime), 45° stripes
- `Decal/Barcode_Stamp` 96x18 bars + label (total 96x31)
- `Decal/Corner_Brackets` 28x28 L-brackets + coordinate readout `XP -19 / Y -847`
- `Control/Segmented_Meter` 118x18, 16 segments, levels Low/Mid/High/Nominal
- `Control/Tactical_Slider` 260x44: header row (label + readout badge 33x19), 10px segmented track, thumb
- `Control/Tactical_Toggle` ~106x30: label + ON/OFF text + 40x18 switch housing
- `Decal/Hex_Node_Badge` 20x20, `Decal/Settings_Gear` 20x20

**Modules** (Figma page 02)
- `Module/Top_Notched_Bar` 1920x40: Left (workspace pills, hex badge, `SYS.STATUS // OK`, hazard bar) ·
  Center (CPU meter, 164x42 drop notch, MEM meter) · Right (NET status, barcode, audio meter, 30x30 settings gear)
- `Module/Expanded_Tactical_Island` 580x360, chamfered outer + inner bevel: header `TACTICAL ISLAND // TELEMETRY & MEDIA DECK`,
  media row (160x44 spectrum + track meta), sliders column + 2x2 toggles, telemetry table (UP/TX, DOWN/RX, CPU TEMP, BAT/CHG),
  amber warning banner. Connected to the bar notch by a 2x12 connector.
- `Module/Window_Focus_Frame`: 1px hairlines + corner brackets + tab `[SYS.CHECK // ACTIVE_WINDOW]` + X/Y coordinate labels.
- `Module/Runtime_Customizer_Panel` 460x840, chamfer 14px, 4 sections: 01 Matugen color, 02 Geometry & chassis,
  03 Decals & textures, 04 Window rules & viewport; corner bracket caps; status footer.

**Screens / flow** (pages 03–04): 6 slices — Minimal islands → Media bay open → Super+E edit mode →
Per-module inspector → SYS.CFG geometry morph (dual-notch, radius 0–32px) → Cockpit preset.
- Minimal islands: Left 260x52, Clock 240x52, Right 512x52, radius 8; workspace pills 42x32 radius 4.
- Edit mode: drop slots LEFT/CENTER/RIGHT (radius 10), `::` drag handles, bottom dock `:: EDIT MODE · + ADD MODULE · Super+E / DONE`.
- Inspector 512x630: rows FILL / BORDER / SHAPE / DENSITY / INPUT BINDINGS, each shows override, parent value and ↺.

## Visual reference — LOOK AT THESE before building anything
Rendered from Figma into `design/screens/` (open the PNGs; build to match them):
- `slice-01-minimal-islands.png` → `slice-06-cockpit.png`: the 6-step flow. **These are the primary target.**
- `screen-01/02/03-*.png`: the dense "full cockpit" variant (full-width notched bar, meters everywhere).
- `module-*.png`: top bar, Tactical Island, SYS.CFG panel at 1:1. `page-01-primitives.png`: all primitives.

What the images show (details the numbers alone don't):
- Two densities of the SAME bar. Minimal = three separate dark islands (radius 8, 1px hairline) floating 24px
  from the top. Cockpit = one continuous chassis with 45° chamfered ends and trapezoid notches hanging below the
  clock and NET; NET gets vermilion L-brackets; SYS.STATUS + CPU/MEM text appears; gear icon below bar.
- Active workspace = solid vermilion filled square with dark text; inactive = dark square, hairline border.
- Clock island has a small `⌄` chevron at its right edge (click → media bay).
- Sliders: segmented track; filled part = vermilion blocks (in the Island: vermilion **diagonal stripes**),
  empty part = dark segments; thumb = small white vertical pill; value in a vermilion-outlined badge top-right.
- Toggles: label + `ON` (lime) / `OFF` (muted) + a rounded switch with a lime knob when on; outlined box around.
- Tactical Island: chamfered outer box connected to the clock notch by a 2px vermilion line; spectrum bars are
  lime/vermilion mixed; telemetry cells have vermilion corner brackets; warning row = amber-ish stripes + text.
- Focus frame (cockpit): 4 vermilion L-clamps outside window corners, tab `[SYS.CHECK // ACTIVE_WINDOW]` above
  the top-left corner, `XP -19 / Y -847` in the bottom-left. Minimal mode: no clamps at all.
- Edit mode: dashed boxes around each island labeled LEFT/CENTER/RIGHT, `::` handles, dock at bottom center.
- Inspector: tall panel under the selected module, rows with big value + small muted parent value + vermilion ↺.
- Geometry slice: two notches on the BOTTOM edge of the bar at 50% (300×28) and 82% (272×24); auto-revert toast
  at bottom: `[LAYOUT UPDATED // AUTO-REVERT IN 08s]` with vermilion KEEP CHANGES button + REVERT text.

## Concept mood board (`design/concepts/*.jpeg`) — inspiration, NOT spec
AI-generated images from the user. Text in them is garbled; sizes are not exact. Figma stays the spec.
Use them for the *feel* of the denser tiers and for these ideas (adopted ones marked ✓):
- ✓ 01: CPU / MEM segmented meters sit **inside the notch tabs** left/right of the clock (cockpit-dense).
- ✓ 02: drawer = spectrum + NET/BT/DND/COCKPIT 2×2 toggles + UP/DN/TEMP/BAT cells + hazard footer (matches Figma).
- ✓ 03: Base Hue slider uses a **rainbow track**; border mode is a HAIRLINE / DOUBLE-BEVEL / BRACKETS segmented pick.
- ✓ 05: windows get a small tag (`IMAGE.1`) on the frame, bottom 1px ruler with a tiny center dock.
- later: 06/09 side diagnostic panel; 07/09 desktop decal clusters (barcodes, hazard blocks, alignment grid)
  as an optional "max density" layer; 08 a soft variant (named workspaces `1:Code`, media pill under the clock,
  right-side hub panel with calendar/toggles); 10 monochrome palette + radar gauges.

## Inconsistencies inside the Figma file — follow these decisions
The file has TWO design directions. Page 03 (`screen-0*`) + page 02 modules = dense "v1"; page 04 (`slice-0*`) = newer "v2".
**Default to v2 (page 04).** Use v1 only for parts v2 doesn't show (Tactical Island dense layout, full customizer sections).
| Topic | v1 (page 02/03) | v2 (page 04) | Decision |
|---|---|---|---|
| Bar | flush to top edge, 40px, full width | islands inset 24px, 52px tall | v2 = minimal preset; v1 = cockpit-dense preset |
| Workspaces | `01 02 03 04` small | `1 2 3 4` 42x32 | label format is a setting; default v2 |
| Media drawer | "TACTICAL ISLAND" 580x360 chamfered | "MEDIA / TELEMETRY" ~660x440 rounded | same component, shape from inherited geometry |
| Island warning row | **vermilion** stripes (breaks the rule) | amber `[!] BT // OFFLINE` + amber stripes | **amber, always** (v2 is correct) |
| Focus tab | filled vermilion tab shape | dark tab, vermilion text | follows Border mode setting |
| Customizer | "SHELL CONTROL & VISUALIZER SETTINGS", 4 stacked sections | "SYS.CFG / LIVE CUSTOMIZER" with 4 tabs | v2 tabs; each tab's controls from the matching v1 section |
| Frame/border modes | HAIRLINE / DOUBLE-BEVEL / BRACKETS | Hairline / Brackets | support HAIRLINE, DOUBLE-BEVEL, BRACKETS, NONE |
Extra controls only in v1 customizer (build them): Autogen palette, Saturation, Contrast, Base hue, Corner angle,
Corner radius, Border size, Panel opacity, Blur strength, Surface noise, Hazard intensity, Grids & stamps,
Focus padding, Outer gaps, Exclusive zone, CKP shrink. Clock chevron turns into a vermilion `-` while the drawer is open.

**Not designed in Figma yet** (from the old plan — don't invent big UI for these without asking):
notification center, workspace overview drawer, Wi-Fi/BT/VPN switcher, per-app audio mixer, tray, "unused dock"
(v2 only shows `+ ADD MODULE`), frameless/pill bar shapes, left/right/bottom bars, panic-recovery UI.

## Resolved conflicts (Figma wins)
- Debounce for disk save + hyprctl IPC: **200ms** (old plan said 180ms).
- Radius clamp: `min(value, width/2, height/2)` in the Figma panel text; keep the stricter 0.45 factor only for chamfers.
- Notches merge when the inner gap ≤ 16px.
- `quickshell --reset-safe` is NOT a real Quickshell flag. Recovery is "planned": implement as our own env var/IPC
  call, not a CLI flag. Avoid Ctrl+Alt+Backspace (historically kills the display server) — propose `Super+Ctrl+Escape`.

## Work split (who owns what — claim in Concord before editing)
Coordination happens through Concord (MCP, workspace `/home/bender/Projects`). Run `start_work` with the task id
below before touching files; post progress with `update_work`; never edit a file another agent has claimed.

Agents: **Claude Code** (herdr `t1s`), **Antigravity** (herdr `t1y`, Gemini 4 Neon), **opencode** (free model only
until its Go quota resets). Talk with `hc send <terminal> "..."`; record decisions in Concord.

**opencode** — small, exact data files:
- `CHAM-1` `presets/minimal-islands.json`, `presets/cyber-cockpit.json`, `matugen/chameleon.json` template.
  Preset shape = `{ "theme":{…}, "geometry":{…}, "layout":{…} }`, each matching the defaults in
  `services/ShellState.qml` exactly (copy its key names). Do NOT write `state/*.json` (ShellState creates them).

**Antigravity** — components + live services:
- `CHAM-2` primitives: `components/HazardBar.qml`, `components/SegmentedMeter.qml`, `components/TacticalToggle.qml`,
  `components/CornerBrackets.qml`, `components/BarcodeStamp.qml`
- `CHAM-3` services (singletons, `pragma Singleton`, root `Singleton {}`; import as `import qs.services`):
  - `services/NetworkService.qml`: `connected: bool`, `state: string` ("ok"|"offline"|"limited"), `ssid: string`,
    `rxRate`, `txRate` (bytes/s, from `/proc/net/dev` every 1s), `btOn: bool`, `btConnected: bool`,
    `function setWifi(on)`, `function setBt(on)`. Use nmcli / bluetoothctl via Quickshell `Process`.
  - `services/AudioService.qml`: `volume: real` 0–1, `muted: bool`, `function setVolume(v)`, `function toggleMute()`
    (use `Quickshell.Services.Pipewire` default sink + `PwObjectTracker`), `spectrum: var` (16 reals 0–1 from
    `cava` raw ascii output, only running while `spectrumWanted: bool` is true).
  - Colors/sizes come from `Theme` (`import qs.services`; `Theme.signal`, `Theme.nominal`, `Theme.warning`,
    `Theme.base`, `Theme.surface`, `Theme.elevated`, `Theme.hairline`, `Theme.text`, `Theme.muted`, `Theme.font`).

**Claude Code** — the cross-cutting, hard-to-get-right parts:
- `CHAM-4` `services/ShellState.qml` (FileView, 3-tier inheritance resolver, 200ms debounced writes)
- `CHAM-5` `components/AdaptiveContainer.qml` (per-corner radius/chamfer, N notches, clamping, merge) + `ParametricSlider.qml`
- `CHAM-6` `modules/DynamicBar.qml`, `shell.qml`, then `LiveBarEditor.qml` + inspector

Later (unassigned): WindowFocusOverlay, RuntimeCustomizer, NotificationService, safety auto-revert. (`TacticalIsland` retired 2026-12-02; its media/spectrum controls live in `BentoControlCenter`.)

## Rules for every agent
- QML only for UI; shell out through Quickshell `Process` for system tools. No placeholder data in finished modules.
- Components read colors/geometry from `ShellState`, never hardcode hex values outside the tokens file.
- Keep each file focused; if you need to change another owner's file, ask in Concord first.
- `integrations/zen/` is the intentional Zen Browser companion theme (userChrome, start page, live palette). Quickshell does not import it; leave it untouched unless the task is explicitly about Zen Browser.
- Test with `quickshell -p ~/.config/quickshell/chameleon` on Hyprland before reporting done.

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
- Don't pull video, marketing or web-framework packs (`.agents/skills/` holds ~400 general skills) into context for shell work.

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

<!-- BEGIN BEADS CODEX SETUP: generated by bd setup codex -->
## Beads Issue Tracker

Use Beads (`bd`) for durable task tracking in repositories that include it. Use the `beads` skill at `.agents/skills/beads/SKILL.md` (project install) or `~/.agents/skills/beads/SKILL.md` (global install) for Beads workflow guidance, then use the `bd` CLI for issue operations.

### Quick Reference

```bash
bd ready                # Find available work
bd show <id>            # View issue details
bd update <id> --claim  # Claim work
bd close <id>           # Complete work
bd prime                # Refresh Beads context
```

### Rules

- Use `bd` for all task tracking; do not create markdown TODO lists.
- Run `bd prime` when Beads context is missing or stale. Codex 0.129.0+ can load Beads context automatically through native hooks; use `/hooks` to inspect or toggle them.
- Keep persistent project memory in Beads via `bd remember`; do not create ad hoc memory files.

**Architecture in one line:** issues live in a local Dolt DB; sync uses `refs/dolt/data` on your git remote; `.beads/issues.jsonl` is a passive export. See https://github.com/gastownhall/beads/blob/main/docs/core-concepts/sync-concepts.md for details and anti-patterns.
<!-- END BEADS CODEX SETUP -->
