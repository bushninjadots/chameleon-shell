# Chameleon frames — overnight fixes (branch `fix/frames`)

> **Historical (2026-12-02):** these fixes have landed on `main` (e.g. `e6c52a8` FR-07, `eef3892`, `a0fddba`); the
> `fix/frames` branch and `.worktrees/frames-fixes` no longer exist. The "Not merged, not pushed" status below describes
> the night it was written.

Date: 2026-12-01 (night) · Author: Claude (Concord `frames-fixes`, bd `chameleon-kd6`) · Source audit:
`docs/reviews/chameleon-frames-audit.md` (written in the main working tree, uncommitted, per Codex's audit-only brief).
Branch `fix/frames` in `.worktrees/frames-fixes`, cut from `main` at 1f69166. **Not merged, not pushed.**

## How every fix was verified

- A failing check first, then green: `tools/frames-check.mjs` (new; window-frame rules, preset frame contract,
  blur coverage, bar strip/rim geometry, semantic-colour guards) and `tools/qml-comment-check.mjs` (new).
- In a **separate nested Hyprland 0.57.2** I started myself (ownership proven by the instance lock-file PID; never the
  live compositor, never Codex's), running a copy of the branch with a copy of your state. Before/after captures are in
  `docs/reviews/chameleon-frames-evidence/fixes/`.
- All 10 node checks pass; `qmlformat` parses every changed file; `qmllint` shows no new warnings against `main`;
  the qt-qml-review linter reports 0 findings on the branch diff; every file is within its ARCHITECTURE.md ceiling
  (`Hypr.qml` exactly 420, `ShellState.qml` 350).
- `tools/smoke.sh` was **not** run (it restarts the live shell; needs your go-ahead).

## What changed

| Commit | Finding(s) | Change | Evidence |
|---|---|---|---|
| 699e5b8 | FR-03 | Tab depth slider: a trailing `//` comment from my own Tier 2 fix (f72e3a6) swallowed `step/unit/displayScale` ("3000%"). Fixed; new `qml-comment-check` guards the pattern repo-wide. | check RED→GREEN |
| e9afcb8 | WF-01, RW-1/WF-02, RW-2/WF-05, RW-3/WF-18, WF-15, V-09 | **Window frames.** Quiet defaults (hairline, no unfocused frames, tag/coords opt-in) and an explicit frame block in all 11 presets; **one focus ring** (Hyprland's active border goes transparent while Chameleon draws the frame; mode *none* restores it); chips hang above the frame or hide, never over app content; maximized keeps its frame and covered windows aren't framed; no WARN as a focus colour; *stepped* draws a solid line instead of hazard stripes; double-bevel ticks follow the line colour. Pure rules in `modules/WindowFocusRules.js`. | `one-ring-brackets.png`, `quiet-preset-minimal-islands.png`; `hyprctl getoption` 0 ↔ ee99ccfa |
| 418c5a0 | FR-04 | Hyprland blur rule now covers every glass panel (it matched `chameleon-toast`; the window is `chameleon-toasts`; launcher, notifications, deck, OSD, power, privacy, setups, capture, wallpaper were missing). Full-screen click-through layers stay unblurred. | `hl.layer_rule` accepted without pcall |
| 0aa2326 | WF-08 | Window frames no longer poll Hyprland (bash + 3 hyprctl every 500 ms) unless a floating window is framed. | nested count over 6 s: tiled 0 calls, floating 12 |
| 725d92d | V-01 | Fused bars start their section strips past the cockpit bezel's corner caps. | `V01-before/after.png` |
| 618ec11 | FR-02 | Floating bars sit at the same gap from the rim on every side (vertical offset uses that edge's 4 px rim, not the 14 px side rim). | `FR02-before/after-wide.png` |
| b3fbfaa | inspiration #1 | Focus brackets "lock on" once (6 px → 0, fade, 180 ms OutCubic via `Theme.animMs`, instant with reduced motion; nothing at rest). End state verified; mid-animation not captured. | `lock-on-settled.png` |
| 0d5441b | V-08 | Frameless bars stay legible on bright wallpapers: their strips use `Theme.glassFloor` (0 on dark wallpapers, so frameless looks the same). | `V08s-before/after.png` (hudContrast scrim, #e8e4db) |
| 9d46b58 | review | Hypr reload only after the shell is ready (defensive; not reproduced); ORD-1 nits. | — |

### Wave 2 (branch `fix/frames-2`, 2026-12-01 morning)

| Finding | Change | Evidence |
|---|---|---|
| WF-16 | Frame delegates are keyed by window address (`ScriptModel` of addresses), so closing a window no longer re-targets the other frames. | `wf16-after-close.png` (0.15 s after closing B: C keeps its own frame) |
| WF-09 | A tiled window's focus padding is capped at `gaps_in − 1` (stays in its own half of the gap); floating windows keep the full pad. | `wf09-tiled-pad.png`; frames-check cases |
| WF-04 | Round frames are concentric with Hyprland's window corners (`rounding + pad`, max 24); chamfered or unlinked frames are unchanged (so the cockpit look is unchanged). | frames-check cases |
| WF-06 (part) | The open special workspace (scratchpad) gets the frames instead of the regular workspace behind it. Hyprland 0.57 names special workspaces (`special:x`) with no id; captured event: `activespecialv2>>special:scratch,special:scratch,WAYLAND-1`. | `wf06-special-framed.png` (before: no frame, native border only) |

Still open from WF-06: frames of tiled windows still draw over a floating window that covers them.
WF-07 (frame arrives at the goal geometry before Hyprland's move animation) — fixed on `fix/frames-3`: events that move windows
(workspacev2, movewindowv2, openwindow, closewindow, changefloatingmode, fullscreen) fade the frames out (60 ms) for the
animation's length (Hypr speed s → round(5/s)×100 ms; none when animations are off; focus changes never hide them), then fade
back (140 ms). `wf07-ws-slide-hidden.png` (0.12 s into a workspace switch: no frame on sliding windows), `wf07-ws-settled.png`.
Note: an `OpacityAnimator` stalled while the layer was unmapped (switching back from an empty workspace), so this uses a
NumberAnimation.

Behaviour notes for you:
- Your live state sets its own frame block (double-bevel + ticks), so your current look keeps its frames; the tag/
  coordinates now need `showFrameTab`/`showFrameCoords` true (your state has them true — unchanged).
- After merging, the **first frame-mode change** (or next login) makes Hyprland's border transparent while the overlay
  draws. Matugen's post-hook still re-applies `chameleon-colors.lua` on a wallpaper change until the next runtime write
  (WF-03, not fixed tonight).

## Merge notes

- `main` has another agent's **uncommitted** edits to `services/Hypr.qml` (gap-sync rework around lines 6, 54–63,
  260–270, 410). This branch touches `Hypr.qml` at ~79 (removes unused `readBlur`), ~197 (`overlayRing`), the blur
  rule lines 73/75 and ~348 — no overlapping hunks, but commit or stash their work before merging.
- Suggested: `git -C ~/.config/quickshell/chameleon merge --no-ff fix/frames`, then `tools/smoke.sh`.

## Still open (from the audit, ranked)

1. **FR-01** fused/tabs bars drop their own fill/border (hud-max, tactical, monochrome lose their finish) — needs a
   design call: should the bezel plate take the preset's fill/border?
2. **V-02 / V-03 / V-04 / V-05 / V-06** bottom notched labels below the bar, ruler ticks across tabs, empty-island tab
   bump, frame jump in edit mode, identical plates in tabs/fused — one "single body rectangle per bar" refactor.
3. **V-07 / WF-19** light wallpapers: hairline 1.06:1 on glass, hairline focus colour contrast — the two-tone hairline idea.
4. **FR-05 / FR-06 / V-10** signal vermilion as decoration (accent/glow borders, corner caps, dock stripes, CPU/MEM
   meters) — design decision on what stays vermilion.
5. **WF-03 / WF-11 / WF-12 / WF-13** Hyprland settings: store roles not baked colours, write only changed keys, keep
   overrides across presets, no full reload for AUTO.
6. **WF-04 / WF-06 / WF-07 / WF-09 / WF-14 / WF-16 / WF-17** concentric corners, frames over floating/special
   workspaces, frame lag during animations, padding clamp, groupbar theme, keyed delegates, scrolling edges.
7. **FR-07 … FR-12, V-12** fused notch motion, tab overlap at 8 px gaps, module fill only when split, layer order,
   stepped dent, three popup frame styles, Wi-Fi connector offset.
8. HUD-card accent/border pickers still offer WARN (FramesTab lines ~277/279) — widgets agent's area.

### Two-tone hairline (branch `feat/two-tone-hairline`; V-07, WF-19; inspiration #2)
Thin light borders (hairline, the outer double-bevel line) get a dark keyline 1 px past each side, drawn under the line
(`G.keyline`, `AdaptiveContainer`). On dark wallpapers it disappears; on cream (#e8e4db, nested Hyprland, pixel-sampled):
minimal-islands edge 2.30:1 → 4.47:1, glass-pills outer edge ≈2.3:1 → ≈3.9:1 (WCAG 1.4.11 asks 3:1); thin window focus
frames gain the same dark edge. Accent/glow/stepped/brackets and the selected signal line are unchanged.
Evidence: `two-tone-islands-light.png`, `two-tone-glass-light.png`, `two-tone-window-frame-light.png` (top = before).

### WF-14 window groups themed (branch `fix/groupbar-theme`)
`matugen/hypr-colors.lua` now sets `group.col.*` and `group.groupbar` (colours from theme roles, JetBrains Mono, on_surface
text) instead of Hyprland's amber defaults (live: `66ffff00` / `66777700`, the fault hue). Verified: rendered hook-free and
loaded in a nested Hyprland 0.57.2: every option reads back `set: true`. Applies at the next Matugen run (wallpaper change).
Still open: with the Chameleon overlay drawing the focus ring, a *grouped* window keeps its group border (Hypr.qml would need to
blank `group:col.border_active` alongside `general:col.active_border`; left alone while Hypr.qml has another agent's
uncommitted edits).

### WF-06 (floating) and WF-17 (branch `fix/frames-4`)
`WFR.frameHoles` lists where frames must not draw: floating windows that overlap another window's frame band (Hyprland keeps
them above), and a strip at the screen edge for windows that run past it (scrolling layout). The frame layer is masked with
those rects (`MultiEffect` inverted mask); the layer and mask exist only while there is a hole, so the usual case costs nothing.
Evidence: `wf06-floating-occlusion.png` (left before: the focused column's vermilion frame crosses the floating window; right
after: it stops at the floating window, which keeps its own frame). WF-17 is covered by frames-check cases; the nested run's
off-screen columns gave no visible edge to capture.

### Bar & panel items (branch `fix/frames-5`)
| Finding | Change | Verified by |
|---|---|---|
| FR-08 | Tabs that touch/overlap are split at the midpoint with a 2px gap (`G.separateTabs`), and the strip's tab pad is ≤ (islandGap − 4)/2, so neighbouring tabs keep a gap and their shoulders never cross (the crossing made a hole in the OddEvenFill plate). | geometry-check 18/19 (RED: bays merged/crossed → GREEN) |
| FR-11 | Stepped border's centre recess capped at 160px (`G.stepWidth`); the stepped accent line is skipped when the top edge carries notches. | geometry-check 20 |
| FR-12 | HudFrame (launcher, notifications, toasts) maps the preset border through `G.panelBorder`: double-bevel stays double-bevel like Bento / SYS.CFG; brackets get a hairline chassis (HudFrame adds the brackets); stepped never dents a panel. | frames-check cases |
| FR-10 | The bezel always sits on the Bottom layer (under windows) instead of flipping with the other bar's mode. Your live setup (bars merged) was already Bottom: no visible change for it. | source; FR-10's exclusive-zone half not changed |
| FR-09 | The inspector's bezel-placement section now says when a tab/fused island's fill/border/opacity overrides don't show (`BarGeometry.surfaceNote`). | geometry-check case 17 additions |
| V-12 | Bento opened from the keyboard/IPC anchors its connector at the SYS trigger (the trigger hands the anchor back on every close) instead of a fixed `width − 230` (the audit's 180px offset). | source |

Not runtime-captured: the nested Hyprland stopped rendering mid-session (grim timed out even for main's code and for a
harness that had worked an hour earlier; no compositor error logged), so these rely on the checks above.
FR-07 (fused notch motion) is in DynamicBar's notch block, which opencode is editing on `fix/extender-notch`: handed to them.
V-12's "grow from the owning tab" and FR-10's exclusive zone for fused bars are left open.

### Design calls, my pick (branch `fix/frames-6`; FR-01, FR-05, FR-06, V-10)
You said "what you think is best, I'll look". Each is easy to flip back (below).

| Finding | Change | To get the other option |
|---|---|---|
| FR-01 | A bezel plate that carries bars (merged or tabs) wears the top bar's finish: fill (solid, glass, gradient, tinted, none = empty except the bright-wallpaper floor), opacity, border (hairline, double-bevel adds the bevel, accent/glow colour the rim, glow adds a halo, none drops the rim) and border colour (`G.bezelFinish`). hud-max now shows its gradient and glow, tactical its double bevel, monochrome-wireframe is a wireframe again. A plain screen frame (bars not merged) keeps the old opaque plate. | Set `fill`/`border`/`opacity` in the bezel block (it wins over the bar). |
| FR-05/06, V-10 | New `Theme.decor` (= `textSecondary`) for decoration: default accent/glow borders and brackets, panel header tabs and cockpit brackets, bezel corner caps, Bento and media connectors, the dock divider stripes (new HazardBar/SegmentedMeter variant `decor`), CPU/MEM meters. `Theme.signal` is left for focus and selection, so a selected island now stands out from an accent-bordered one. A preset that names `accent: "signal"` keeps it. | One line: `readonly property color decor: signal` in `services/Theme.qml`. |

Verified: frames-check RED→GREEN (FR-01 finish cases, signal-as-decoration guards), all 16 node checks pass, every changed file parses,
no new lint findings (qmllint's `Unqualified access` is the usual unresolved `qs.services` noise). Not runtime-captured: the nested Hyprland
harness still doesn't render.

### Plain screen frame, no desktop decals (branch `fix/plain-bezel`)
Your call: the bars and the screen frame stay, the frame's HUD decoration and the desktop decals go; the desktop widget layer stays.
- Screen frame: only the plate and one rim line (plus the glow halo when the bar's border is glow). Removed: cockpit corner caps,
  vernier ticks on the side rails (and their SYS.CFG toggle and `vernierTicks` default), the inner bevel line and its corner bridges,
  the solid-mode lip. The bezel mode picker still sets the default width. Fused bars no longer inset their strips for corner caps.
- Desktop decals: `DecalLayer.qml` and `modules/decals/` deleted; the Decals switch, the DECALS HUD option and the grid/cross/ruler/corner
  chips and decal scale are gone from SYS.CFG; presets no longer set `decals`. The stamp card and barcode module were
  later removed too (2026-12-01), so the whole `decals` slice is gone. Old `decals` keys in saved state are ignored.
Verified: frames-check RED→GREEN (11 new guards), 16/16 node checks, changed QML parses, no new lint findings. Not runtime-captured.

### Remaining items (branch `fix/remaining`)
- **Grouped windows, one ring:** while the Chameleon overlay draws the focus ring, `chameleon-runtime.lua` also blanks
  `group.col.border_active` (it already blanked `general.col.active_border`). frames-check guard.
- **WF-10:** one clearance formula, `ShellState.focusOuterExtent(borderSize)` = max(focus padding, border size) (the stroke draws
  inward). Hyprland's gaps and the SYS.CFG "[!] SET GAP" hint both use it, so they agree and no longer over-reserve 1–3 px.
- **R6:** toggles' knob overshoots on arrival (OutBack) and widens while pressed (scale only; instant under reduced motion).
- **R5 (SYS.CFG apply, NET):** the auto-revert toast's change text swaps in place (StatusMorph); the NET module's status word
  drops in when it changes.
- **Lens/capture (opencode, committed unreviewed earlier):** lint found style nits only; shell scripts parse.
- **Service:** `~/.config/systemd/user/chameleon.service.d/keep-apps.conf` (`KillMode=process`, outside the repo): restarting the
  shell no longer closes apps it launched (herdr-app).
- **Still open (tracked in bd):** V-12 "grow the Bento popup from its tab", FR-10 "does a maximized window respect gaps_out against
  a fused plate" (needs a live check), R10 (lock-screen wipe; lock/shell.qml is at its ceiling).
