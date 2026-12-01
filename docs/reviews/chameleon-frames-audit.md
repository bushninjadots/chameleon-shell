# Chameleon frames audit — whole shell, bars, window/app frames

Date: 2026-12-01 (overnight) · Author: Claude (Concord `frames-audit`, bd `chameleon-kd6`) · Assigned by Codex (t4z), audit-only.
Scope: whole-shell frame language, top/bottom bars, the screen bezel, drawers/popups as frames, and the window/app frames
(`WindowFocusOverlay` + Hyprland's own border/rounding/opacity). Compared: fills, border modes, alpha/palette, mixed bezel
placement, active/inactive, floating/tiled/maximized/fullscreen.

## Method and evidence labels

| Label | Meaning |
|---|---|
| **PIXEL-RT** | Captured tonight in a separate nested Hyprland 0.57.2 (ownership proven by lock-file PID; not the live or Codex's compositor). Files: `chameleon-frames-evidence/runtime/`. |
| **PIXEL-PRIOR** | Earlier captured matrix (`/tmp/chameleon-bar-audit`, copied before archiving); crops in `chameleon-frames-evidence/crops/` (Wi-Fi crops omitted: they show real network names). |
| **SOURCE** | Source-inferred from reading QML/JS/Lua; marked per finding in the appendices. |
| **SIM** | Node replay of the shell's own pure JS (preset merge, tab overlap). |

Skills applied: Quickshell ricing (Codex plugin), Qt UI Design, Impeccable (Operate, per DESIGN.md/PRODUCT.md), Qt QML Review rules.
No product files were changed for this audit, no commits; nothing ran against the live sockets or globals.

## Verdict

The bars and bezel are the most distinctive part of Chameleon, but the frame system has **three structural problems** that
show up everywhere: (1) **two frame systems fight over each window** — Hyprland's Matugen border and Chameleon's vermilion
overlay frame, with labels over app content; (2) **bars inside the bezel lose their own finish** while the bezel itself is
translucent, so fills/borders/presets stop meaning anything in fused/tabs and the rim changes colour with the wallpaper;
(3) **signal vermilion and hazard stripes are used as decoration**, which erodes the semantic colour contract (DESIGN.md).
Fullscreen handling is correct; floating frames track their window.

## Prioritised findings (merged across lanes; details + exact repros in the appendices)

| # | ID(s) | Finding | Sev | Evidence |
|---|---|---|---|---|
| 1 | RW-1 · WF-02 · WF-03 | Two focus rings on every focused window: Hyprland border (Matugen primary, e.g. light blue) + Chameleon frame (`Theme.signal` vermilion) 4–6 px apart; Hyprland colours also drift from the theme (AUTO ignores static themes, chosen roles are frozen rgba, Matugen post_hook overwrites user choice). | High | PIXEL-RT 01/02 · SOURCE |
| 2 | WF-01 | 8 of 11 presets end up with brackets + `[SYS.CHECK // ACTIVE_WINDOW]` + coordinates + ticks, though six ask for hairline (defaults merged under presets; new frame key wins). | High | SIM + SOURCE |
| 3 | RW-2 · WF-05 | Frame chrome over app content: active tag covers the first text row, class chip and size readout sit inside the client; `[WIN // CLASS]` tabs cover tab strips/close buttons. | High | PIXEL-RT 02-* |
| 4 | FR-01 | In fused/tabs the bezel (solid `Theme.base`) is the only plate; bar fill/border are switched off, so hud-max/tactical/monochrome lose their finish. *(RW-7 withdrawn — see the correction note under the table.)* | High | SOURCE |
| 5 | FR-02 | Floating frame: 4 px rim but bars pushed by the full bezel width → 18 px top gap vs 8 px sides; "flush" islands float with flat corners. | High | PIXEL-PRIOR + BOTTOM-FRAME numbers |
| 6 | V-01 · RW-8 | Fused placement: workspace chip and SYS/SYS.STATUS sit on the orange corner caps, outside their tabs (corner clearance only applied for Tabs). | High | PIXEL-PRIOR fi-tl/fi-tr · PIXEL-RT 07 |
| 7 | V-02 · V-03 | Bottom notched labels render below the bar (unframed/floating) or clipped (fused); Tabs + Ruler cuts empty tabs with ticks running across them. | High | PIXEL-PRIOR un-bl, tpr-bl |
| 8 | V-08 · V-07 | Light wallpapers: frameless labels ~1.1:1, glass reads flat grey, hairline 1.06:1, clock 4.17:1 (< 4.5:1); hairline/dashed/none indistinguishable. | High | PIXEL-PRIOR light-* |
| 9 | FR-03 | **Regression from tonight's Tier 2 fix (commit f72e3a6, mine):** a trailing `//` comment on `modules/editor/FrameAttachSection.qml:85` swallowed `step: 1; unit: "px"; displayScale: 1` → Tab depth slider shows "3000%" and saves fractional depths. | Medium (exact) | SOURCE (line read) |
| 10 | WF-07 · WF-08 · WF-17 | Window frames lag animations, trail dragged floats in 500 ms steps, are matched by position (fly across on close); a permanent 500 ms poll spawns bash + 3 hyprctl (~8 procs/s) while frames are on — breaks zero-idle. | Medium | SOURCE |
| 11 | RW-3 · WF-19 | Maximized windows lose Chameleon's frame (fullscreen state 1 treated as fullscreen). | Medium | PIXEL-RT 04-maximized |
| 12 | RW-4 | "hairline" frame mode looks like "none" (hidden behind Hyprland's border). | Medium | PIXEL-RT 02-hairline vs none |
| 13 | FR-05 · FR-06 · V-09 · V-10 · WF-15 | Vermilion/hazard as decoration: accent/glow borders make selection invisible; stepped border puts a hazard strip above a healthy bar; corner caps, dock stripes, CPU/MEM meters, bevel ticks at rest; warning offered as a focus colour. | Medium | PIXEL-PRIOR · SOURCE |
| 14 | FR-04 | Hyprland blur rule misses launcher, notifications, `chameleon-toasts`, deck, OSD → glass popups are 55% see-through without blur; two glass opacity caps (0.55 vs 0.85). | Medium | SOURCE |
| 15 | WF-04 · WF-09/10 | Overlay corners ignore Hyprland rounding (chamfer ring around round corners); focus padding not capped by the gap; three default values (12/6/6); brutalist pad 0 draws on the border. | Medium | SOURCE |
| 16 | WF-11/12/13 | Preset load drops saved Hyprland border settings; `chameleon-runtime.lua` writes every default (rounding 0→4, opacity, blur/shadow, dim off) over the user's config; AUTO runs a full `hyprctl reload`. | Medium | SOURCE |
| 17 | FR-07 · FR-08 · FR-09 · FR-10 · FR-11 | Fused notch motion animates an invisible box; tab islands overlap 4 px at the default 8 px gap (edge X); module fill shows only when split; frame layer order depends on the other bar; stepped border cuts a ~530 px dent. | Medium | SIM + SOURCE |
| 18 | V-05 · V-06 · V-04 | Frame shape jumps when edit mode opens; notch/pill/full render the same plate in tabs/fused; empty islands still draw a tab bump. | Medium | PIXEL-PRIOR |
| 19 | RW-5 · RW-6 · WF-06 | Frame clutter: inactive windows carry their own frames + tags; overlay draws above floating windows and special workspaces; a HUD card overlaps the active window's chip. | Medium | PIXEL-RT 01/03/07 |
| 20 | FR-12 · V-12 · WF-14 | Three popup frame styles; Wi-Fi popup connector ~180 px off its trigger; groupbar uses Hyprland defaults and the frame runs through it. | Low–Medium | PIXEL-PRIOR · SOURCE |

**Correction (02:52, pixel-sampled):** RW-7 is withdrawn. In `09-light-wallpaper.png` the bezel rim measures srgb(27,27,27) (opaque, same as on the dark wallpaper); the cream band is the wallpaper showing in the inner gap between the bezel and the windows, which is expected. The bezel plate is not translucent.

PASS: true fullscreen hides bars/bezel/frames (PIXEL-RT 05); floating frames follow geometry (PIXEL-RT 03); notch hover and the
fused ruler join look correct (PIXEL-PRIOR).

## Coverage gaps

Bottom frame variants with windows present (hidden by the tiled window in 07-*); multi-monitor and fractional scale; pinned
and grouped windows (groupbar); measured frame-lag/poll cost; notch motion mid-animation; blur on glass popups; dashed strokes up
close; static vs Matugen on light wallpapers with windows; lock/OSD/launcher frames.

## Improvement plan (in order)

1. **Fix the regression FR-03** (one line, plus a test).
2. **One focus ring:** add a "native" mode where Hyprland's border takes Chameleon's colours; when the overlay draws, make
   Hyprland's border transparent; keep labels outside client rects (or drop them by default); concentric corners.
3. **Quiet defaults:** every preset gets an explicit frame block; default = hairline, no tag/coords/ticks.
4. **Event-driven window frames** (no 500 ms poll; frames keyed by address; hide during compositor animations; keep on maximized).
5. **Bezel plate honours the preset's fill/border** in fused/tabs (it is already opaque);
   one body rectangle per bar for plate, tabs, edit zones and content (fixes V-01/V-02/V-03/V-05/V-06/FR-08).
6. **Semantic colour clean-up:** signal only for focus/selection, hazard only for faults (stepped/dock/caps/meters/ticks).
7. **Light-wallpaper legibility:** two-tone hairline + adaptive text with a 4.5:1 check; blur rule for every glass namespace.
8. **Write only changed Hyprland settings**; theme the groupbar.

---

## Appendix A — Runtime lane (window frames, PIXEL-RT)

### Runtime lane — window frames (nested Hyprland, pixel-verified)

Harness: `/tmp/claude-1000/-home-bender--config-quickshell-chameleon/cc1509aa-a6d7-4b94-a1ff-ddcd3c1553cb/scratchpad/frames-audit/rt/run.py` (copy: `/tmp/claude-1000/-home-bender--config-quickshell-chameleon/cc1509aa-a6d7-4b94-a1ff-ddcd3c1553cb/scratchpad/frames-audit/rt`). Nested Hyprland 0.57.2 started with a minimal config that loads only
`chameleon-colors.lua` + `chameleon-runtime.lua` (copied from the live HOME; no autostart, no user services). Ownership was proven
before any command: the new instance's `hyprland.lock` named our Hyprland PID; signature ≠ live; socket ≠ live (it reused the
name `wayland-2` after Codex's run had ended — the first attempt aborted on that name by design). Quickshell ran from a copy of the
working tree + a copy of `state/`; two kitty windows (classes auditA/auditB); Hyprland's own "updated to 0.57.2" donate dialog also
opened as a floating window (noise, visible in captures). Output size is the nested window (922×993), not 1920×1080.
Torn down: Hyprland exit 0, no leftover processes. Captures: `docs/reviews/chameleon-frames-evidence/runtime/*.png`. Log: `/tmp/claude-1000/-home-bender--config-quickshell-chameleon/cc1509aa-a6d7-4b94-a1ff-ddcd3c1553cb/scratchpad/frames-audit/rt/run.log`.
State at start: frame state {"activeFrameMode":"double-bevel","unfocusedFrameMode":"ticks","linkFrameGeometry":true,"frameChamfer":8,"frameRadius":0,"frameStrokeWidth":2,"bracketLength":16,"showFrameTab":true,"frameTabStyle":"clipped","showFrameCoords":true} {"mode":"clamps","padding":6} undefined

| ID | Finding | Severity | Evidence | Repro |
|---|---|---|---|---|
| RW-1 | Two competing focus colours on the same window: Hyprland's active border is Matugen primary (light blue `rgba(99ccfaee)` from chameleon-colors.lua) while Chameleon's focus frame/brackets/tag are `Theme.signal` vermilion, 4–6px apart. | High | 01-tiled-current.png, 02-tiled-frame-brackets.png (blue 1px inner line + vermilion outer frame) | default live state, any activeFrameMode ≠ none, matugen source |
| RW-2 | Focus-frame chrome is drawn over app content: the `[SYS.CHECK // ACTIVE_WINDOW]` tag covers the first text row ("window B"), the class chip (AUDITB) sits inside the top-right of the client, and the "860×446 XP 31 / Y 56" readout sits inside the bottom-right. | High | 02-tiled-frame-brackets/double-bevel/stepped.png top-left & corners | any frame mode with tags (brackets/double-bevel/stepped) |
| RW-3 | Maximized windows lose Chameleon's frame entirely (only Hyprland's border remains), while tiled and floating keep it — the overlay treats fullscreen state 1 (maximized) like true fullscreen. | Medium | 04-maximized.png vs 02-*; clients log: fullscreen 1 | `hl.dsp.window.fullscreen({ mode = "maximized" })` |
| RW-4 | "hairline" frame mode is visually indistinguishable from "none" at 1× (it coincides with / hides behind Hyprland's own border). | Medium | 02-tiled-frame-hairline.png vs 02-tiled-frame-none.png | activeFrameMode hairline |
| RW-5 | Inactive windows get their own grey chamfer frames and `[WIN // CLASS]` tags; with three windows the screen carries three overlapping tag/frame sets, and the floating window's tag stacks on an inactive window's tag. | Medium | 01, 03-floating-active.png | default state (multiWindow as in live state), a floating window over tiled ones |
| RW-6 | A floating top bar inside a fused bezel lets a HUD card (NET // OK) overlap the active window's class chip and frame corner. | Medium | 07-bezel-floating-fused.png top-right | bezel cockpit, frameModes top=floating, HUD net card visible |
| RW-7 | **Withdrawn (pixel-sampled 02:52):** the bezel rim is opaque (srgb 27,27,27 on the light wallpaper); the cream band is the wallpaper in the inner gap between bezel and windows — expected. | — | 09-light-wallpaper.png | — |
| RW-8 | Workspace chip "1" crowds the chamfered corner cap in Tabs placement (same family as V-01). | Low | 07-bezel-tabs-floating.png top-left | frameModes top=tabs |
| RW-OK1 | True fullscreen hides bars, bezel and frames cleanly. | PASS | 05-fullscreen.png | fullscreen() |
| RW-OK2 | Floating window frame follows the floating geometry. | PASS | 03-floating-active.png | float toggle |

Coverage gaps: bottom frame variants were hidden behind the tiled window (07-*: inconclusive); one output only; no pinned/grouped
windows (groupbar), no animation/transition timing (workspace switch lag), static vs matugen looked identical on the dark wallpaper.


## Appendix B — Window/app frames (source lane)

### Chameleon — Window / App Frames audit (lane report)

Date: 2026-12-01 · Repo: `/home/bender/.config/quickshell/chameleon` (main, dirty tree, HEAD 1f69166) · Hyprland 0.57 Lua config · Quickshell / Qt 6.12
Mode: **audit only**. No repo files edited, no `qs`, no `hyprctl`, no smoke, no live sockets touched.

#### Method and evidence base

- Read: `modules/WindowFocusOverlay.qml`, `services/Hypr.qml`, `tools/hypr-query.sh`, `modules/RuntimeCustomizer.qml` (border roles), `modules/customizer/HyprTab.qml`, `modules/customizer/FramesTab.qml`, `services/state/GeometryState.qml`, `services/ShellState.qml` (frame/bezel derivations, `applyPresetData`), `services/state/StateHelpers.js` (`merge`), `components/AdaptiveContainer.qml`, `components/CornerBrackets.qml`, `components/Geometry.js` (stepped path), `services/Theme.qml` (`namedColor`), all `presets/*.json`, `matugen/hypr-colors.lua`, `~/.config/matugen/config.toml`.
- Read only, outside the repo: `~/.config/hypr/hyprland.lua`, `window-rules.lua`, `settings.lua`, `chameleon-colors.lua`, `chameleon-runtime.lua` (the file Chameleon writes), `themes/dark/palette/hypr.lua`. Live user state was read (not edited): `state/geometry.json`, `state/hud.json`, `state/theme.json`.
- Executed: a Node simulation of preset application (`scratchpad/frames-audit/preset-sim.cjs`, a copy of `StateHelpers.merge` plus the overlay's `activeMode` and `showUnfocused` derivations). `qmlformat` parse of WindowFocusOverlay.qml: OK.
- Prior pixel matrix `/tmp/chameleon-bar-audit`: the nested compositor ran **with no client windows**. It holds **no window-frame pixels**, so nothing in this lane has pixel evidence. Every finding below is **source-inferred**, unless it is marked *config-file evidence* (read from the generated Lua or state files) or *executed* (the Node simulation).

### How the frame stack is assembled (load order matters)

`hyprland.lua` base (border_size 1, rounding 0, opacity 0.85/0.75, colours from palette) → `apply_settings()` (settings.lua: lite=true → blur off, shadow off; dim_inactive=focus_mode(), strength 0.45) → `window-rules.lua` (**transparent** active/inactive border, rounding 0, dim_inactive true, opacity 0.90/0.85, `no_shadow` on `.*`, per-class `opacity … override`) → `chameleon-colors.lua` (Matugen: active `primary`@ee, inactive `outline_variant`@44) → `chameleon-runtime.lua` (Chameleon: gaps, border_size 1, rounding 4, opacity 1/0.94, dim false, blur on, shadow on, + `hyprPersist` keys).
On top of that, the shell draws its own overlay frame (`WindowFocusOverlay`, layer **Top**, click-through) per screen.

Current live state (read only): geometry `frame.activeFrameMode = double-bevel`, `unfocusedFrameMode = ticks`, `windowFocus.padding = 6`, cockpit bezel 14 px with 14 px inner chamfer, `theme.source = static` (signal `#FF4D29`), `hud.multiWindow = true`, no `hyprBorder`, no `hyprPersist`. The live Hyprland border is therefore Matugen `primary` `rgba(99ccfaee)` (light blue). *Config-file evidence.*

---

#### Findings

Severity scale: Critical / High / Medium / Low. Confidence: H / M / L.

### WF-01 — Presets that ask for a hairline focus get vermilion brackets, ticks, nameplates and coordinates — **High** (executed + source-inferred, confidence H)
- **Evidence:** `services/state/GeometryState.qml:22-34` defaults `frame.activeFrameMode: "brackets"`, `unfocusedFrameMode: "ticks"`, while the legacy `windowFocus.mode` is `"hairline"`. `services/ShellState.qml` `applyPresetData` (~l.276-283) does `merge(defaultGeometry, p.geometry)`. `modules/WindowFocusOverlay.qml:18-24`: `fc.activeFrameMode` wins over `wf.mode`, and `showUnfocused` is true whenever `fc.unfocusedFrameMode !== undefined`, which is always true after the merge. `hud.multiWindow` has no effect.
- **Repro (simulated):** apply `minimal-islands`, `glass-pills`, `rounded-islands`, `brutalist`, `concept-clean` or `concept-telemetry`. Results:

| preset | asks (windowFocus.mode) | overlay draws | unfocused | multiWindow |
|---|---|---|---|---|
| brutalist | hairline | **brackets** | **ticks** | false |
| concept-clean / concept-telemetry | hairline | **brackets** | **ticks** | false |
| glass-pills / minimal-islands / rounded-islands | hairline | **brackets** | **ticks** | false |
| cyber-cockpit / monochrome-wireframe | brackets | brackets | ticks | true |
| tactical-cockpit | brackets | double-bevel | ticks | true |
| whisper-minimal | hairline | hairline | none | true |

- **User sees:** the "minimal" looks show a vermilion bracketed frame, the `[SYS.CHECK // ACTIVE_WINDOW]` nameplate, a class tag, a live `W×H XP/Y` readout, `[WIN // CLASS]` tabs and corner ticks on every window. This is the cockpit look, the opposite of what these presets intend, and it breaks PRODUCT principle 2 ("quiet until it matters"). The `hud multi off` IPC command (`shell.qml:153`) does not remove the ticks either.
- **Fix:** give every preset an explicit `geometry.frame` block (minimal ones: `activeFrameMode: hairline|none`, `unfocusedFrameMode: none`, `showFrameTab:false`, `showFrameCoords:false`). Change the defaults to quiet values (`activeFrameMode: "hairline"`, `unfocusedFrameMode: "none"`). Make `showUnfocused = unfocusedMode !== "none"` the single source of truth and retire `hud.multiWindow`, or derive one from the other in one place. Add a Node check that runs each preset through `merge` and asserts the drawn mode.

### WF-02 — Double border: Hyprland's border and the overlay frame both draw, in different hues — **High** (source + config-file evidence, confidence H)
- **Evidence:** the overlay never touches `general:col.*` (`WindowFocusOverlay.qml` whole file). `chameleon-colors.lua` always sets active border = Matugen `primary`@0.93 and inactive border = `outline_variant`@0.27, loaded after `window-rules.lua`, so it overrides that file's deliberate `0x00000000` invisible border. The overlay colour is `Theme.signal` (brackets / bevel / stepped) or `Theme.text`@0.5 (hairline), `WindowFocusOverlay.qml:35`.
- **Repro:** current state (static theme, double-bevel, pad 6). Focus any tiled window.
- **User sees:** a 1 px light-blue (`#99ccfa`) Hyprland border hugging the window, plus a vermilion double-bevel frame 6 px outside it. That makes two concentric focus rings in two unrelated accents, with corner geometry that also differs (see WF-04). Unfocused windows show both a translucent outline_variant border and muted corner ticks at 2 px.
- **Fix:** pick one owner per state. (a) When `activeFrameMode !== "none"`, push `col.active_border` to transparent (or to the same token) through `Hypr.setOptions` + `persist`. Keep `border_size ≥ 1` for `resize_on_border`. (b) Or add a frame mode **"native"** that uses only Hyprland's border, with Theme colour, gradient and angle. It is zero-latency, follows window animations, costs no polling, and suits the minimal presets. Make "native" the default for Minimal Islands.

### WF-03 — The Hyprland border "AUTO" is not Theme-aware; role colours are baked once and go stale; Matugen re-applies over user roles — **High** (source + config-file evidence, confidence H/M)
- **Evidence:** `modules/RuntimeCustomizer.qml:83-109` (`applyHyprBorder`) converts the *current* `Theme.namedColor(role)` to a fixed `rgba(…)` string and persists it in `geometry.hyprPersist`. Nothing re-applies it when Theme tokens change (`rg hyprBorder` finds only this file and HyprTab). "AUTO" deletes the key and falls back to `chameleon-colors.lua`, which is **always the Matugen wallpaper palette**, even when `theme.source = "static"` (`Theme.qml:7-17`). The Matugen `post_hook` (`~/.config/matugen/config.toml:18`) re-runs only `chameleon-colors.lua`, so on a wallpaper change it overwrites a user role (e.g. NONE or NOM) live, until the next runtime write or reload.
- **Repro:** 1) static theme (current) → HyprTab › Advanced window borders › Active = AUTO → border is wallpaper blue while every shell accent is vermilion. 2) Set Active = SIG under the Matugen theme, then change the wallpaper → the shell's signal changes, but the border keeps the old hex. 3) Set Active = NONE, then change the wallpaper → the border reappears in the Matugen primary.
- **User sees:** window borders that disagree with the shell palette. The border looks random after wallpaper or preset changes.
- **Fix:** store roles, not colours, and recompute them in Hypr.qml with a `Connections { target: Theme }` (debounced). Under a static theme, have AUTO resolve to `Theme.signal` / `Theme.hairline`. Have the Matugen post_hook also re-`dofile` `chameleon-runtime.lua`, or move the colour writes into the runtime file only, so precedence is stable.

### WF-04 — Overlay corner geometry ignores Hyprland rounding; frames are not concentric — **Medium** (source-inferred, confidence H)
- **Evidence:** `WindowFocusOverlay.qml:37-39`: the radius and chamfer come from the bezel or the top bar (`cornerRadius` capped at 14, `chamferSize`), never from `decoration:rounding`. The runtime file forces `rounding = 4` (`Hypr.qml:322`, config-file evidence). The frame sits `pad` px outside the window, so a concentric radius would be `rounding + pad`.
- **Repro:** `minimal-islands` (bar radius 4, pad 6): frame radius 4 around a rounding-4 window 6 px inside it, so the corners pinch. `rounded-islands` (bar radius 10) at Hyprland rounding 4: the corners visibly disagree. Cockpit: a 14 px bezel chamfer on the frame around 4 px **round** window corners, which mixes two corner languages in one ring.
- **Fix:** with linked geometry, derive `frameRadius = hyprRounding + pad` (clamped) when the corner style is round. With a chamfer style, set Hyprland `rounding 0` (or `rounding_power` high) in the same preset. Better still, let the preset own `decoration.rounding` so frame and window corners come from one token.

### WF-05 — Nameplate, class tag and coordinates cover app content (top-left and top-right chrome) — **Medium** (source-inferred, confidence M/H)
- **Evidence:** `WindowFocusOverlay.qml:119-120` (`tagInside`): for any frame whose top is within 17 px of the bar, the tabs move **inside**. The nameplate is at `y:4` with height 14 (l.177-191) and the class tag at `y:5`, 24 px from the right (l.192-200). With pad 6 they cover window rows −2..12 px, which is the app's title, tab strip and close buttons. The coordinates label sits at bottom-right inside the frame (l.201-206), on status bars and scrollbars. The `[WIN // CLASS]` tabs on unfocused windows sit at (6,4) with p=2, inside the content (l.156-163). Otherwise, `y:-17` hangs the tab into the gap and **over the window above** in vertical splits.
- **Repro:** any top-row tiled window (always true under a bezel, top gap 55) with brackets / bevel / stepped, `showFrameTab` and `showFrameCoords` on (default and cockpit presets).
- **User sees:** browser tabs, kitty's first line and the window close or menu controls are partly hidden behind opaque HUD chips (click-through, but visually covered).
- **Fix:** lay the chips out only in the padding band. If `pad < chipHeight + 2`, drop to a hairline-only notch or hide the chips. Never place them inside window bounds. Make coordinates opt-in (they are noise outside "hud-max"). Consider showing the nameplate only briefly (≈1.2 s fade) after a focus change, which follows "quiet until it matters".

### WF-06 — The overlay draws over floating windows and special workspaces (z-order) — **Medium** (source-inferred, confidence M)
- **Evidence:** `WindowFocusOverlay.qml:56` `WlrLayershell.layer: WlrLayer.Top`. All frames sit above all windows. There is no occlusion test (l.66-69 filters by workspace and monitor only). The special workspace is not considered: the filter uses `mon.activeWorkspace.id`, so the regular windows behind an open scratchpad keep their frames on top of it.
- **Repro:** 1) Tiled browser focused, a floating pavucontrol over it → the browser's bracket and nameplate lines cross the floating window. 2) multiWindow ticks: corner ticks and `[WIN // …]` tabs of tiled windows show through a floating dialog. 3) Open the special workspace → its windows get no frame, and the regular workspace's frames draw over them.
- **Fix:** with the `clients` list sorted by stacking (`focusHistoryID` / floating first), clip each frame against the rects of windows above it (a simple rect-subtract per frame, or skip ticks for occluded windows). Hide frames of the regular workspace while `mon.specialWorkspace` is active, and frame the special-workspace windows instead. Long term, the native-border path (WF-02) avoids this entirely.

### WF-07 — Frames lag and desync from Hyprland window and workspace animations; 2 Hz polling while dragging — **Medium** (source-inferred, confidence M)
- **Evidence:** `Hypr.qml:404-418`: the 40 ms debounce runs `tools/hypr-query.sh windows` (bash + 3 `hyprctl`). `WindowFocusOverlay.qml:71-74` re-syncs only on `windowsUpdated`, not on `mon.activeWorkspace` changes. `hyprctl clients` reports goal geometry, while Hyprland animates `windowsMove` (~440 ms) and `workspacesIn/Out` (`slidefade 12%`, ~400-500 ms). Floating drag or resize emits no listed event, so only the 500 ms Timer (l.75) catches it. Behaviors: 85 ms on x/y/**width/height** (l.127-130), disabled when the bezel is active.
- **Repro:** switch workspaces with 2+ windows (old frames stay while the new workspace slides in, then jump). Swap or move a tiled window (the frame arrives ≈400 ms before the window). Drag a floating window (the frame trails in 500 ms steps).
- **User sees:** the focus ring "swims" or detaches from its window during every motion. Under the bezel it snaps instead of easing.
- **Fix:** hide the frames (opacity 0, 60 ms) on `workspacev2` / `movewindowv2` / `changefloatingmode` and fade them back in after Hyprland's animation duration. Or read `Hyprland.toplevels` (Quickshell.Hyprland `HyprlandToplevel` / `lastIpcObject`) to avoid process spawns. Animate a `Translate` instead of x/y/width/height (CLAUDE.md motion rule). Keep the Behavior consistent with and without the bezel.

### WF-08 — Permanent 500 ms polling (≈8 process spawns per second) whenever frames are on — **Medium** (source-inferred, confidence H)
- **Evidence:** `WindowFocusOverlay.qml:75`: `Timer { interval: 500; repeat: true; running: wins.length > 0 && (mode on) }` → `Hypr.refreshWindows()` → bash + 3 hyprctl. With default and cockpit frames this runs all day on any non-empty workspace, one timer per screen. This breaks the "Zero idle burn" constraint (PRODUCT.md, DESIGN.md §5).
- **Fix:** rely on events (add `moveintogroup`, `moveoutofgroup`, `pin`, `togglegroup`, `activespecial`). Poll only during an interactive drag (start a timer on `mouse:272` + floating, or while geometry keeps changing). Move window state to `Hyprland.toplevels`.

### WF-09 — Focus padding is not bounded by gaps_in; the frame crosses into neighbour windows — **Medium** (source-inferred, confidence M)
- **Evidence:** `FramesTab.qml:208-209` Padding slider 0..32. GeometryState default `windowFocus.padding: 12` (fresh install, concept-clean / concept-telemetry) versus a ShellState fallback of 6 (`ShellState.qml` `windowFocusPadding`) and FramesTab fallback 6, so there are three defaults. Hyprland `gaps_in` = 6 (runtime file). The overlay stroke is drawn inward from `window − pad` (`AdaptiveContainer.qml:121`, `pathFor(borderSize/2)`). Only the outer bezel clearance is guarded (`Hypr.qml:226-243`, `FramesTab.qml:39-40`).
- **Repro:** fresh defaults (pad 12), two tiled windows side by side. The focus stroke lands 10-12 px out, on the neighbour's border or edge (Hyprland's inter-window distance is ≈2×gaps_in = 12; confidence M on the 2× factor). Pad 20+ overlays neighbour content. `brutalist` sets pad **0**: the stroke sits exactly on Hyprland's 1 px border (overdraw / a doubled-weight line).
- **Fix:** `effectivePad = clamp(pad, border_size + stroke, gaps_in_px − 1)` for tiled windows (floating windows can use the full pad). Warn in FramesTab as the bezel card does. Unify the default to 6.

### WF-10 — Two different clearance formulas (UI warning vs compositor reservation) — **Low** (source-inferred, confidence H)
- **Evidence:** `FramesTab.qml:39` `minGap = ceil(pad + stroke + 1)`. `Hypr.qml:230-231` reserves `max(pad,2) + stroke/2 + border_size` on top of `safe[edge]`. The real outer extent of the stroke is exactly `pad` (the stroke is drawn inward), unless `pad < border_size`.
- **User sees:** the "[!] SET GAP n" hint disagrees with the gap Hyprland actually gets (effective gaps label), and over-reserves 1-3 px per edge.
- **Fix:** one helper in ShellState (`focusOuterExtent()`) used by Hypr.qml, FramesTab and the overlay.

### WF-11 — Preset load silently drops Hyprland overrides (border roles, persisted options) — **Medium** (executed + source-inferred, confidence H)
- **Evidence:** `applyPresetData` replaces `geometry` with `merge(defaultGeometry, preset.geometry)`. Neither the defaults nor any preset contain `hyprPersist` or `hyprBorder`, so both are discarded (simulation: `hyprPersist kept=false` for all 11 presets). The live compositor keeps the old values until the next `writeRuntimeLua` or reload. Then they vanish (the gap sync triggers a runtime write, `Hypr.qml:268`).
- **Repro:** HyprTab: Active border = NOM, border angle 45 → apply any preset → the HyprTab picker shows AUTO immediately. The border stays green until the next runtime write or reload, then becomes Matugen blue.
- **Fix:** carry `hyprPersist` / `hyprBorder` across preset loads (as `bezel.lockAcrossPresets` does), or move them to the `hypr` domain. Let presets declare `hyprBorder` roles explicitly.

### WF-12 — chameleon-runtime.lua writes every default and overrides the user's lite mode, rounding, opacity and dim intent — **Medium** (source + config-file evidence, confidence H)
- **Evidence:** `Hypr.qml:291-354` always emits `rounding 4`, `active_opacity 1.0`, `inactive_opacity 0.94`, `dim_inactive false`, `blur.enabled true`, `shadow.enabled true` (current file confirms). It loads last, after `settings.lua` (`lite = true` → no blur or shadow; rounding 0; opacity 0.9/0.85) and `window-rules.lua` (dim_inactive true, rounding 0). `readLiveState` (`Hypr.qml:81-110`) only re-reads blur, layout, dim and animations, so the defaults win permanently.
- **Interaction findings (same root):** `window-rules.lua:45-50` puts `no_shadow` on `.*`, so the HyprTab **Shadow** toggle can never show anything. Per-class `opacity "… override …"` rules (kitty, browsers, Zen, pickers) make the **Active/Inactive opacity** sliders no-ops for the apps the user mostly runs.
- **Fix:** write only the keys the user changed in SYS.CFG (diff against defaults, or keep a "touched" set). Read the starting values from live Hyprland (`hypr-query.sh geometry` already exists). Show a hint when a window rule overrides opacity or shadow ("kitty/zen use their own opacity rule").

### WF-13 — Selecting AUTO border triggers a full `hyprctl reload` — **Low** (source-inferred, confidence H)
- **Evidence:** `RuntimeCustomizer.qml:92-97` → `Hypr.refreshRuntime()` → `_reloadAfterSave` → `hyprctl reload` (`Hypr.qml:203-206, 369-371`). Reload re-evaluates the whole 949-line config, re-runs `apply_settings`, briefly resets gaps (configreloaded → gap resync) and can flash borders and animations.
- **Fix:** apply AUTO with `hyprctl eval pcall(dofile, …/chameleon-colors.lua)` (the same call the Matugen post_hook uses) plus a runtime rewrite.

### WF-14 — Grouped windows: groupbar and group borders are unthemed and collide with the frame — **Medium** (source-inferred, confidence M)
- **Evidence:** no `group`/`groupbar` config in `hyprland.lua`, `window-rules.lua` or `matugen/hypr-colors.lua`, so Hyprland defaults apply (yellow-olive `0x66ffff00` / `0x66777700`, from memory of the upstream defaults; verify). Grouped windows use `group:col.border_*` rather than `general:col.*`, so HyprTab border roles do not reach them. The groupbar decoration sits just above the window box, in the overlay's pad band, where the top stroke and nameplate land (`WindowFocusOverlay.qml:114-120, 177-191`). Hidden group members are correctly skipped (`!c.hidden`, l.67).
- **User sees:** amber-like group chrome that reads as a fault colour (semantic clash with `Theme.warning`), and a frame line running through the group tabs.
- **Fix:** add `group.col.border_active/inactive` and `groupbar.col.active/inactive` + `groupbar.font_family = JetBrains Mono` to `hypr-colors.lua` / the runtime writer from Theme roles. For grouped clients (`c.grouped.length > 1`), lift the frame top by the groupbar height or switch to brackets-only.

### WF-15 — Semantic colour leaks: WARN offered for focus, signal hazard stripes in "stepped", bevel ticks ignore the chosen colour — **Low** (source-inferred, confidence H)
- **Evidence:** `FramesTab.qml:187` and `HyprTab.qml:219-220` offer `warning` as a focus or active-border colour. DESIGN.md and PRODUCT.md reserve warning for faults, paired with stripes or `[!]`. `AdaptiveContainer.qml:160-169`: the stepped mode adds a striped `HazardBar` (variant signal) on every focused window, which uses the fault cue as decoration. `AdaptiveContainer.qml:138-142`: the double-bevel corner bridge ticks use `resolvedAccent` (signal), not `borderColorName`, so choosing TEXT or NOM still leaves four vermilion ticks.
- **Fix:** remove WARN from both pickers (or show `[!]` text with it). Replace the stepped hazard strip with a solid 2 px signal tab. Make the bridge ticks use `lineColor`.

### WF-16 — Delegates are indexed by position; closing a window makes frames fly across the screen — **Low** (source-inferred, confidence M)
- **Evidence:** `WindowFocusOverlay.qml:102-108` `model: win.wins.length` + `win.wins[index]`. With the x/y/width/height Behaviors (l.127-130, no bezel), index *i* re-targets from window A to window B whenever the list order changes (close, open, workspace change).
- **Fix:** use a keyed model (`ListModel` synced by `addr`, or `ScriptModel` with `objectProp: "addr"`), so each delegate stays with its window. Fade new delegates in.

### WF-17 — Scrolling layout: partly off-screen columns get a fake edge — **Low** (source-inferred, confidence M)
- **Evidence:** `WindowFocusOverlay.qml:114-117` clamps `x0/x1` to the cutout. A window scrolled half off the monitor gets a closed frame side at the screen or bezel edge, where the window actually continues.
- **Fix:** when clamped, omit that side (open-ended frame) or switch to brackets on the visible corners only.

### WF-18 — Maximized windows lose all frames; the fullscreen rule hides the whole workspace — **Low** (source-inferred, confidence M)
- **Evidence:** `WindowFocusOverlay.qml:64-65` `(c.fullscreen || 0) > 0`. In Hyprland 0.57 the clients JSON `fullscreen` is a mode enum (1 = maximized, 2 = fullscreen). A maximized window (or any window in the same workspace while one is maximized) therefore drops every frame, including floating dialogs above it. Not verified against 0.57 JSON.
- **Fix:** hide only for mode ≥ 2 (true fullscreen). For maximized windows, keep a hairline inset frame or rely on the native border.

### WF-19 — Hairline AUTO focus colour is `text @ 50%`, contrast not guaranteed — **Low** (source-inferred, confidence L)
- **Evidence:** `WindowFocusOverlay.qml:35`. On light apps or wallpapers a 1 px 50 % near-white line can fall below WCAG 1.4.11 (3:1 for UI components). No `hudScrim` / bg-luminance adaptation, unlike the HUD tokens.
- **Fix:** use `Theme.signal` for the active hairline (focus = signal per DESIGN.md), or `Theme.hudText`, which adapts to wallpaper luminance.

---

#### Comparison matrix (source-inferred)

| Situation | Hyprland border | Overlay | Net result / risk |
|---|---|---|---|
| Active tiled | Matugen primary 1 px (or role, baked) | mode per state, pad 6/12, signal/text | Double ring, two hues (WF-02), non-concentric corners (WF-04), chips over content (WF-05) |
| Inactive tiled | outline_variant @0x44 | ticks (default, even with multiWindow off) + `[WIN//CLS]` tab | Ticks + border + inactive opacity 0.94 + per-class 0.85 rules |
| Floating | same | same, layer Top | Frames of windows below cross floating ones (WF-06); drag trails at 2 Hz (WF-07) |
| Maximized | same | hidden for the whole workspace | Focus cue only from the native border (WF-18) |
| Fullscreen | Hyprland fullscreen | hidden (correct); polling stops | OK |
| Pinned | same | treated as a normal client | Not verified (gap) |
| Grouped | **group** colours (Hyprland defaults) | frame through the groupbar | Unthemed amber-ish chrome (WF-14) |
| Special workspace | — | regular-workspace frames on top of the scratchpad | WF-06 |
| Bezel on vs off | gaps_out from bezelGaps | Behaviors off vs on, clip on vs off | Different motion per mode (WF-07) |
| Matugen vs static theme | always Matugen (AUTO) | Theme tokens | Mismatch under static (WF-03) |

#### Coverage gaps (what runtime capture would settle)

1. **No window-frame pixels exist.** The prior matrix compositor had no clients. Needed: a nested Hyprland (copied HOME + config, unique `HYPRLAND_INSTANCE_SIGNATURE`; coordinate with Codex first) with kitty plus a floating dialog, captured at 1:1 for each of the 5 active × 3 unfocused modes, under matugen and static themes, with the bezel off, hairline and cockpit.
2. Real `hyprctl clients -j` in 0.57: is `at/size` the animation goal or the current position, the `fullscreen` enum values, the `workspace` of pinned windows after a switch, groupbar reserved extents. (Run inside the nested instance only.)
3. Inter-window spacing for `gaps_in` (1× or 2×) and border placement, for WF-09. Measure with a 2-window crop.
4. Default group/groupbar colours in 0.57 (`getoption group:col.border_active` in the nested instance).
5. Frame/window desync timing (WF-07): screen-record a workspace switch and a window swap at 60 fps and count frames between window arrival and frame arrival.
6. CPU and process count from the 500 ms poll (WF-08): `pidstat -p <qs>` plus a process-spawn count over 60 s with frames on versus off.
7. Multi-monitor and scaled outputs (`mon.x/y` logical versus physical), and the hotplug Timer and feed-ref cleanup.
8. Contrast of the hairline frame on light apps (WF-19).
9. Whether the Matugen post_hook actually races user roles (WF-03, step 3) in a copied config.

#### Prioritized improvements

1. **Fix the preset and default frame contract (WF-01).** Explicit `frame` blocks in all presets, quiet defaults, one unfocused switch. This is the cheapest change and the most visible bug. Add a `tools/` Node check.
2. **One focus ring (WF-02, WF-03).** Add a `native` frame mode that drives Hyprland `col.active_border` from Theme roles (gradient `signal → transparent` at an angle for cockpit, a solid hairline for minimal). Make it the default for Minimal / Glass / Rounded. When an overlay mode is on, make the Hyprland active border transparent. Recompute role colours on Theme change. Use Theme, not Matugen, for AUTO under static themes.
3. **Stop idle polling and sync to motion (WF-07, WF-08, WF-16).** Event-driven updates, a keyed model, a fade-hide during compositor animations, Translate-based motion.
4. **Geometry coherence (WF-04, WF-09, WF-10).** Concentric radius `rounding + pad`, pad clamped by `gaps_in`, one clearance helper. Let presets own `decoration.rounding` so cockpit uses chamfer and rounding 0, and islands use round corners with a matching radius.
5. **Keep chips out of content (WF-05).** Chips live only in the pad band. Show the nameplate for 1.2 s after a focus change and then hide it (Operate: quiet until it matters). Coordinates are off except in hud-max.
6. **Respect the user's Hyprland config (WF-12, WF-13, WF-11).** Write only changed keys, show rule overrides in the UI, keep Hypr overrides across presets, and replace the reload with a targeted `dofile`.
7. **Theme the groupbar (WF-14)** from `hypr-colors.lua`, with JetBrains Mono and Theme surface and signal roles.
8. **Semantic hygiene (WF-15, WF-19).** No WARN focus option, no hazard stripes as decoration, bevel ticks follow the chosen colour, an adaptive hairline colour.

### Design and polish ideas within DESIGN.md Operate rules
- **Focus "acquire" micro-motion:** on a focus change, brackets start ~6 px outside and settle onto the frame (opacity 0→1, a Translate in 140-180 ms, OutCubic, `Theme.animMs`). It is one-shot with no idle animation, and reduced motion gives an instant swap. This is the cockpit version of a focus ring and costs nothing at rest.
- **Hyprland gradient border as the "minimal" ring:** `col.active_border = signal@0.9 → signal@0.15 45deg` with border speed matched to `Theme.animMs(180)`. It gives an animated, compositor-synced focus with zero shell cost.
- **Inactive treatment by dimming, not ticks:** for minimal presets prefer `dim_inactive` 0.08-0.12 (already supported) over overlay ticks. Reserve ticks for multi-window cockpit views.
- **Chamfer coherence:** in cockpit presets, set Hyprland `rounding 0` and draw the 45° chamfer only on the overlay brackets. In island presets, set rounding = bar radius and use hairline frames with a concentric radius.


## Appendix C — Bar, bezel and whole-shell frames (source lane)

### Lane audit: bar, bezel and whole-shell frames (source review)

Repo: `/home/bender/.config/quickshell/chameleon` at `1f69166` plus the uncommitted working tree. Audit date: 2026-12-01.
Method: read-only source review of the lane files, Node replays of `components/Geometry.js` and `modules/bar/BarGeometry.js` in the scratchpad, and `qmlformat` parsing. I did not run the shell, `hyprctl` or any live socket.
Pixel evidence: I made no new captures. A few findings cite the earlier nested-Hyprland matrix at `/tmp/chameleon-bar-audit` (`floating.png`, `tabs.png`, `fused.png`, `border-closeups.png`, `light.png`) and `audit/BOTTOM-FRAME.md`. Those findings are marked **prior-capture corroborated**. Every other finding is **source-inferred**.
Rules applied: DESIGN.md (Operate), PRODUCT.md principles, ARCHITECTURE.md §3, qt-qml-review rules (bindings, layering, layer/effect cost), the Qt UI design density rules and the quickshell-ricing layer-shell guidance.

#### Summary table

| ID | Title | Severity | Basis | Confidence |
|---|---|---|---|---|
| FR-01 | Bezel plate ignores fill, opacity and border, so presets lose their bar finish when fused or tabbed | High | source-inferred | High |
| FR-02 | Floating frame mode: 4 px rim but bars offset by the full bezel width (uneven gaps, flush islands float) | High | source + prior capture + BOTTOM-FRAME matrix | High |
| FR-03 | The inspector's Tab depth slider lost its `step/unit/displayScale` to a comment (shows % ×100, fractional px) | Medium | source (exact) | High |
| FR-04 | Glass drawers, launcher and toasts are translucent with no blur (blur rule misses their namespaces; glass capped at 0.55) | Medium | source-inferred | High (code) / Med (look) |
| FR-05 | Selection stroke can't be told apart from accent and glow borders (brutalist, hud-max) | Medium | source-inferred | High |
| FR-06 | Signal and hazard stripes are used as decoration (bevel bridges, stepped strip, dock strip, cockpit caps, brackets) | Medium | source-inferred | High |
| FR-07 | Fused notch motion: the plate doesn't morph and notch modules ride outside the plate | Medium | source-inferred | Med-High |
| FR-08 | Adjacent tab islands overlap (±6 px pad > 8 px gap): crossed shoulders and a sliver hole in the rim | Medium | source + Node replay | High (geometry) / Med (pixels) |
| FR-09 | Per-module fill/border overrides behave inconsistently in fused/tabs (grouped = chip, split = silently ignored) | Medium | source-inferred | High |
| FR-10 | The bezel's layer (Top or Bottom) flips with the other bar's mode; fused bars reserve no exclusive zone | Medium | source-inferred | Medium |
| FR-11 | Stepped border on wide single bars: ~530 px recess and a hazard strip under the bottom-bar notch mouth | Medium | source + prior capture | Medium |
| FR-12 | Drawer frames use three different frame languages (HudFrame remap, bar-inherited panels, SYS.CFG) | Medium | source-inferred | High |
| FR-13 | Nested fill stacking: a boxed module chip refills on top of its island (also when only the border is overridden) | Low | source-inferred | High |
| FR-14 | Glow halo alpha > blur `ignore_alpha`: blurred fringe and halo bleed between islands | Low | source-inferred | Medium |
| FR-15 | Brackets ignore skew and pill shapes; double-bevel stroke 1.5 px bleeds 0.25 px out of the item | Low | source-inferred | High |
| FR-16 | HudFrame's adaptive scrim is a square rectangle under chamfered or bracketed frames | Low | source-inferred | High |
| FR-17 | The border colour picker offers WARN and SIG as decorative border colours | Low | source-inferred | High |
| FR-18 | Glass on light wallpapers turns into a flat mid-grey slab; hairline, dashed and none look identical | Low (design) | prior capture | Medium |

---

#### Findings

### FR-01: The bezel plate ignores fill, opacity and border, so presets lose their bar finish when fused or tabbed (High)
**Evidence (source-inferred)**
- `modules/ScreenBezelLayer.qml:81-86`: the plate is always `fillColor: Theme.base` (the token's alpha, normally opaque). No `fill`, `opacity`, `border`, `borderColor` or `accent` is read. The rim is always `Theme.hairline` (`:87-92`).
- `modules/DynamicBar.qml:421-422`: the single bar sets `fillMode: win.bezelMerged ? "none"` and `borderMode: win.bezelMerged ? "none"`.
- `modules/bar/SectionStrip.qml:134-137`: islands are `chassisless` when they are a tab or when they are merged and not floating.
- Presets that turn the bezel on with `mergeBarsWithBezel: true` (so legacy resolves to fused, `BarGeometry.js:29-34`):
  - `hud-max.json`: `fill: gradient, border: glow`, and the bottom dock is also fused. The bars never show gradient or glow.
  - `tactical-cockpit.json`: `border: double-bevel` never reaches the bars.
  - `monochrome-wireframe.json`: `fill: none` (wireframe), yet the frame is an opaque `#111214` slab.
  - `whisper-minimal.json` and `cyber-cockpit.json`.
- `modules/customizer/GeometryTab.qml:46` says "Fused bars use the bezel finish in Frames", but the Frames card (`FrameModeCard.qml`) offers no fill, opacity or border control for the bezel. Bezel `mode` (hairline/solid/cockpit) only changes strokes.

**Reproduction:** apply preset `hud-max` (or turn on the bezel on top of `glass-pills`). Look at the top bar.
**User sees:** a solid opaque frame band. The glow border, gradient, glass translucency and opacity slider have no effect on the bar. The preset reads like every other cockpit preset.
**Fix:**
- Give the bezel a resolved surface: `plateFill = Theme.fill(barValue("top","fill"), barValue("top","opacity"))`, clamped to a legibility floor (`max(alpha, glassFloor, 0.85)` for fused bands that carry text).
- Optionally draw the global border mode on the outer edge of the fused band: `accent`/`glow` use the rim colour, `double-bevel` uses the existing cockpit bevel line.
- At minimum, add a "Frame surface: SOLID / MATCH BARS" picker to FrameModeCard, and make the GeometryTab hint name the exact control.
- Add the `chameleon-bezel` namespace to the blur rule if a translucent plate is allowed.

**Confidence:** high for the code path. Medium for how much it matters visually per preset (needs captures).

### FR-02: Floating frame mode has a 4 px rim but bars are offset by the full bezel width (High)
**Evidence:**
- `services/ShellState.qml:100-104`: `bezelRim()` returns `Math.min(bezelWidth, 4)` for floating.
- `services/ShellState.qml:60`: `floatRim = bezelWidth`.
- `modules/DynamicBar.qml:390-391,404-408`: `floatRim` and `stripInset = inset + floatRim`.
- `modules/bar/SectionStrip.qml:53,115`: `edgeY = (dockedEdge ? 0 : rawInset) + floatRim`.
- `ShellState.qml:118,132,141`: the reservation adds `floatRim`.
- `audit/BOTTOM-FRAME.md:20-29` (runtime): floating gives `Bezel rim 4`, `exclusive zone 45` for a 26 px bar (45 = 26 + 19 px bezel width). `:47` already asks for this inset to be checked.
- Prior capture `/tmp/chameleon-bar-audit/floating.png`: islands sit visibly lower under the thin top rim than their gap from the side rails.

**Reproduction:** preset `cyber-cockpit` (bezel cockpit, width 14), Frames → TOP BAR = FLOATING, top shape islands, gapsOut 8.
**User sees:**
- About 18 px of empty band between the top rim and the islands (8 + 14 − 4), against 8 px at the sides. The asymmetry grows with bezel width (19 px width gives 23 px).
- An island or single bar with `attach: flush` (or a split module with attach flush/notch) draws flat, square top corners that "dock" to an invisible line 10–15 px below the rim (`SectionStrip.qml:100,115,130`, `DynamicBar.qml:404-408`, `BarModuleSlot.qml:39-46`).

**Fix:** use the rim you actually draw: `floatRim(id) = frameModeOf(id) === "floating" ? bezelRim(id) : 0` for the top and bottom offsets. Keep `bezelWidth` only for horizontal (rail) offsets. Alternatively keep the full-width rim in floating mode. Either way, the vertical gap to the rim should equal the horizontal gap to the rail. In floating mode, flush-attached islands should dock to the rim's inner edge (`y = bezelRim`) and keep their flat corners.
**Confidence:** high (the numbers are confirmed by the runtime matrix).

### FR-03: The inspector's Tab depth slider lost `step`, `unit` and `displayScale` to a comment (Medium)
**Evidence (exact source):** `modules/editor/FrameAttachSection.qml:85`:
```
Layout.fillWidth: true; label: "Tab depth"; from: Math.min(64, …); to: 64;   // tabs never go shallower than the bar step: 1; unit: "px"; displayScale: 1
```
- `step: 1; unit: "px"; displayScale: 1` sits inside the `//` comment.
- `components/ParametricSlider.qml:14-16` defaults are `step: 0.01`, `unit: "%"`, `displayScale: 100`.
- `qmlformat` parses the file cleanly, so nothing flags it.

**Reproduction:** bezel on, top bar TABS, edit mode → select a split module → inspector → BEZEL = TAB → the "Tab depth" slider.
**User sees:** the badge reads "3000%" for 30 px. Dragging writes fractional depths such as 30.47 to `layout.moduleOverrides[...].tabDepth` (rounded only later in `FrameTabReporter.qml:29`). Wheel and keyboard steps move by 0.01 px.
**Fix:** move the comment onto its own line and restore `step: 1; unit: "px"; displayScale: 1`. Add a lint grep for `; *//.*: ` patterns on property lines.
**Confidence:** high.

### FR-04: Glass drawers, launcher and toasts are translucent with no blur (Medium)
**Evidence:**
- `services/Hypr.qml:72-74`: blur and `ignore_alpha` apply only to `^chameleon-(bar|bottom-bar|cfg|edit|inspector|toast)$` plus popups of `chameleon-bar`. The following are not blurred:
  - `chameleon-launcher` (`LauncherWindow.qml:24`)
  - `chameleon-notifications` (`NotifHistory.qml:20`)
  - `chameleon-toasts` (plural, `NotifToasts.qml:20`, which the anchored `toast$` doesn't match)
  - `chameleon-deck`, `-osd`, `-power`, `-wallpaper`, `-privacy`, `-setups`, `-capture`
- `components/HudFrame.qml:69-70` inherits the top bar's `fill`. Its `panelOpacity` is `max(0.85, …)` (`:77`), but `AdaptiveContainer.qml:65` caps glass at `min(panelOpacity, 0.55)`.
- `Theme.fill()` caps glass at 0.85 (`Theme.qml:102`), so two glass formulas disagree.
- `glassFloor` follows only wallpaper luminance (`Theme.qml:79-87`), not the windows under an Overlay surface.

**Reproduction:** preset `rounded-islands` or `glass-pills` (fill glass). Open the launcher (Overlay) over a text-heavy window, and open the notification history.
**User sees:** a 55 % unblurred dark panel. Window text shows through behind the launcher rows. Toasts and notification cards over busy windows lose contrast.
**Fix:**
- Extend the layer rule regex to every chameleon surface that can be glass: `chameleon-(bar|bottom-bar|cfg|edit|inspector|toasts?|launcher|notifications|deck|osd|power|wallpaper|privacy|setups|capture)`.
- Make one glass formula (`Theme.fill`) the only source, with a panel floor ≥ 0.80 for Overlay surfaces.
- Without blur, fall back to solid.

**Confidence:** high for the code. The look needs a capture.

### FR-05: Selection stroke can't be told apart from accent and glow borders (Medium)
**Evidence:** `components/AdaptiveContainer.qml:78-80`: `lineColor = selected ? Theme.signal : … (accent|glow ? resolvedAccent : stroke)`. `resolvedAccent` defaults to `Theme.signal` (`:54`). `BarModuleSlot.qml:54-58` adds a 1 px `Theme.signal` rectangle for selection.
**Reproduction:** preset `brutalist` (global `border: accent`) or `hud-max` (`glow`), floating or with no bezel. Edit mode → click a module.
**User sees:** every island is already outlined in vermilion, so the selected one is indistinguishable (the 4 px-offset rectangle is the only cue). This breaks the PRODUCT.md rule "selection carries a solid fill or bracket".
**Fix:** draw selection as a distinct form, for example CornerBrackets plus a 2 px stroke, or an inner signal fill at 0.12. Default `accent`/`glow` borders to a non-semantic decorative colour (`prismPrimary` or `textSecondary`) rather than `signal`.
**Confidence:** high.

### FR-06: Signal and hazard stripes used as decoration (Medium)
**Evidence (source-inferred)** (DESIGN.md:23-25: signal = focus/selection only, stripes = faults only):
- `AdaptiveContainer.qml:137-143`: double-bevel corner bridges in `resolvedAccent` (signal) on every container.
- `AdaptiveContainer.qml:159-169`: the stepped border always draws a `HazardBar variant: "signal"`.
- `DynamicBar.qml:485-492`: dock-mode decorative HazardBar.
- `ScreenBezelLayer.qml:112-118`: cockpit corner caps in `Theme.signal` at 0.85.
- `AdaptiveContainer.qml:68`: brackets in signal.
- `HudFrame.qml:44,81-90,106`: cockpit brackets and the header-tab fill in signal.
- `TacticalIsland.qml:72` and `BentoControlCenter.qml:83-89`: vermilion connectors.

**Reproduction:** preset `tactical-cockpit` with the bezel set to floating (so the islands draw bevels), or bottom dock in `hud-max`.
**User sees:** vermilion ticks in every island corner, signal stripes on the dock and stepped frames, and four permanent vermilion screen-corner caps. Real focus and selection lose their meaning, and stripes read as faults.
**Fix:** add a `Theme.decor` token (for example `muted` or `prismSecondary`) for bridges, caps and connectors. Use `HazardBar variant: "neutral"` (muted stripes) for decorative strips, or drop them.
**Confidence:** high.

### FR-07: Fused notch motion doesn't morph the plate (Medium)
**Evidence:**
- `services/ShellState.qml:91-92`: the bezel extrudes `barNotches()`, which are static.
- `DynamicBar.qml:197-221`: the animated `notchList` drives only `singleBox`, which draws nothing in fused mode (`:421-422`).
- Notch-tab modules (`:495-532`) are placed at live depth `liveD` with opacity tied to it.
- `centerSeat` uses `min(live, base)` (`BarGeometry.js:158-174`).

**Reproduction:** `cyber-cockpit` (fused notch with `modules: [cpumeter, memmeter]`). Set `bars.top.notchMotion.behavior = "extend"` (or `fold-in`) and hover the notch.
**User sees:**
- extend: the meters slide below the bottom edge of the plate's notch and sit on wallpaper or window content with no plate.
- fold-in: the plate notch stays fully deep while its contents fade out, leaving an empty bay.

**Fix:** feed the live notch list to the bezel (`Ui.frameNotches[output:bar]`, the same way tabs are published by `FrameTabReporter`), and keep `bezelCut*` on the static depth so Hyprland gaps don't reflow. Alternatively disable non-static notch motion in fused mode and say so in the UI.
**Confidence:** medium-high.

### FR-08: Adjacent tab islands overlap and their shoulders cross (Medium)
**Evidence:**
- `SectionStrip.qml:147` reports each tab as `cl.x − 6 … cl.x + width + 6`. The default `islandGap` is 8 (`DynamicBar.qml:41`, `LayoutState.qml:15`), so neighbouring bays overlap by 4 px.
- `Geometry.js:231-232` (`withTabs`) never merges or de-overlaps tabs, by design.
- Node replay (`scratchpad/frames-audit/tabs-overlap.mjs`): two chamfer tabs at the default gap give a self-intersection between segments (298,42)–(306,12) and (302,12)–(310,42). A 12 px gap gives 0 intersections. Round and square shoulders give a 4 px hairpin (`L 306 14 Q 306 12 304 12 … Q 302 12 302 14`).
- The plate uses `OddEvenFill` (`ScreenBezelLayer.qml:82`), so the crossing triangle (about 4 × 7 px) is subtracted twice and becomes a hole.

**Reproduction:** bezel on, top TABS, split two adjacent modules in one section (for example `top.right.net` and `top.right.volume`, split), islandGap 8.
**User sees:** the tabs fuse into one plate with a tiny V or pin-hole and an X in the rim hairline at the joint. The configured island gap disappears.
**Fix:** in `withTabs`, merge tabs whose x-ranges touch or overlap (or whose gap is under 2 × slope + 4), or clamp the reporter pad to `min(6, (islandGap − 4) / 2)`. Add a geometry-check case for overlapping tabs.
**Confidence:** high for the geometry. Medium for the visible size (needs a 4× crop).

### FR-09: Per-module overrides behave inconsistently in fused and tabs (Medium)
**Evidence:**
- `BarModuleSlot.qml:21`: a grouped (non-split) module with any of fill, border, radius, chamfer or opacity overridden becomes `boxed` and draws its own AdaptiveContainer, whatever the frame mode.
- `SectionStrip.qml:134-137`: a split island with the same override is `chassisless` in fused and tabs, and it is not boxed (`insideSplitIsland`).

**Reproduction:** fused top bar. Set `top.right.net` to `fill: glass, border: brackets` without splitting it, and the result is a bracketed chip on the plate. Now split it (or pick attach in the inspector, which auto-splits it, `FrameAttachSection.qml:72`) and the override is silently ignored.
**User sees:** the same override appears or vanishes depending on an unrelated split flag, and the inspector gives no hint.
**Fix:** choose one rule. Either in-frame islands honour per-module surface overrides (draw the chip inside the tab or plate), or the inspector greys out fill and border with the reason ("Fused islands use the bezel surface") using the existing `placement.reason` mechanism.
**Confidence:** high.

### FR-10: The bezel's layer flips with the other bar's mode, and fused bars reserve no zone (Medium)
**Evidence:**
- `ScreenBezelLayer.qml:73`: `layer: merged || hasTabs ? Bottom : Top`. `merged` is true if either bar is fused or tabbed (`ShellState.qml:61`).
- In fused and tabs, bars set `exclusiveZone 0` (`DynamicBar.qml:57,280-281`, `ShellState.qml:117`). Window clearance comes only from gaps_out (`Hypr.qml:226-242`).

**Reproduction:**
- Mixed placements: top FLOATING + bottom FUSED gives the bezel on Bottom. Top FLOATING + bottom FLOATING gives the bezel on Top.
- Drag a floating window onto a side rail in each case. Maximize a window with the top bar fused.

**User sees (source-inferred):** in one mode, floating windows slide over the rails. Changing the *bottom* bar's mode makes the bezel cover them instead. Whether maximized or fullscreen windows respect gaps_out against a fused plate is unverified. If Hyprland ignores gaps_out for maximized windows, they will run under the fused bar (Top layer) and over the rails.
**Fix:** decide one layer (Bottom for the plate is consistent with "frame under windows"). Keep a 1 px Top-layer hairline only if needed. For fused bars, consider `exclusiveZone = bezelCut` rather than 0 and drop the gap compensation.
**Confidence:** medium. Needs nested runtime checks (see coverage).

### FR-11: Stepped border on wide single bars (Medium)
**Evidence:**
- `Geometry.js:93-95`: `stepW = min(bw·0.42, max(36, bw·0.28))`, which is about 530 px on a 1900 px bar and 2–4 px deep.
- `AdaptiveContainer.qml:161-163`: HazardBar at `y = topDepth + 1`, even on bottom-edge bars whose top edge carries inverted notches (where the step is skipped).
- Prior capture `border-closeups.png` (`light-glass-*-stepped`): the top edge of a floating notch bar breaks into a wide recess with a stripe in it.

**Reproduction:** global border STEPPED, top shape notch or pill, attach floating. Also bottom NOTCHED with stepped.
**User sees:** a half-screen-wide dent in the top edge with wallpaper showing through. On a notched bottom bar, the stripe sits in the notch mouth.
**Fix:** cap `stepW` (for example ≤ 160 px), skip the HazardBar when the top edge has notches, and use the neutral stripe variant (FR-06).
**Confidence:** medium.

### FR-12: Drawer frames use three frame languages (Medium)
**Evidence:**
- `HudFrame.qml:71-75` remaps the global border: only `dashed|glow|accent` pass through, and `double-bevel`, `brackets` and `stepped` fall back to hairline. Its radius is capped at 12, and chamfer comes from the bar (`:21-26`).
- Bento and TacticalIsland use `AdaptiveContainer` with `chassisProfile: "panel"` and `barId`, which inherits the full bar border (`BentoControlCenter.qml:91-104`, `TacticalIsland.qml:74-81`).
- SYS.CFG forces `solid 0.97` and inherits the border (`RuntimeCustomizer.qml:196-208`).
- Launcher, notifications and toasts use HudFrame with `frameStyle` chosen per host.

**Reproduction:** preset `tactical-cockpit` (double-bevel). Open Bento (bevel), the launcher (hairline plus signal brackets) and SYS.CFG (bevel, solid).
**User sees:** side-by-side popups with different edge treatments and fill alphas.
**Fix:** route every panel through one resolver (`Theme.panelSurface(kind)`) that maps the global border to a panel variant (bevel to bevel, brackets to brackets plus hairline, and so on) with a single opacity floor.
**Confidence:** high.

### FR-13: Nested fill stacking (Low)
**Evidence:** `BarModuleSlot.qml:21,34-48`: an override of only `border` or `borderColor` still boxes the module with an inherited `fill` (solid 0.92 or glass) on top of its island's fill. Two 0.55 glass layers combine to about 0.80, and a solid chip at 0.92 over 0.92 is darker than its island. This conflicts with DESIGN.md:36 ("no nested card soup").
**Fix:** a boxed slot inside a filled island should default to `fillMode: "none"` unless `fill` itself is overridden.

### FR-14: Glow halo alpha is above the blur `ignore_alpha` (Low)
**Evidence:**
- `AdaptiveContainer.qml:98-110`: halo strokes at +7 px and +3 px with alpha 0.10 and 0.22, centred on the outline (half outside the item).
- `Hypr.qml:72`: `ignore_alpha = 0.05`, so the blur mask includes the halo ring.

**User sees (source-inferred):** a blurred 3–4 px fringe around every glowing island. With islandGap 8, halos nearly meet between islands.
**Fix:** raise `ignore_alpha` to 0.12 for bar namespaces, or keep the halo alpha at or below 0.05 outside the body.

### FR-15: Brackets and double-bevel geometry details (Low)
- `AdaptiveContainer.qml:186-197`: CornerBrackets are axis-aligned, so parallelogram (`effSkew`) and pill bodies get square clamps floating off the shape. Hide brackets when `effSkew ≠ 0` or `effRadius ≥ h/2`, or make them follow `pathFor`.
- `:116-121`: double-bevel strokes at `max(1.5, borderSize)` on a path inset by `borderSize/2 = 0.5`. That puts 0.25 px outside the item, and the 1.5 px line is soft at 1×. Inset by `strokeWidth/2`.

### FR-16: HudFrame scrim shape (Low)
`HudFrame.qml:53-57`: the adaptive `hudScrim` is a plain rectangle. For `brackets`, `frameless` and `fill: none` frames with a chamfer, its square corners show past the cut on bright wallpapers. Draw the scrim with `AdaptiveContainer` (`fillMode: none`, `textFloor`) so it follows the outline.

### FR-17: The border colour picker allows semantic colours (Low)
`GeometryTab.qml:68-74` offers `WARN` and `SIG` as global border colours, which violates the semantic contract. Remove WARN and replace SIG with a decorative accent token.

### FR-18: Light wallpapers (Low, design; prior-capture corroborated)
In `/tmp/chameleon-bar-audit/light.png`, glass bars on a light (`#e8e4db`) wallpaper turn into a flat mid-grey (about `#777`) slab: `glassFloor` raises `Theme.base` alpha to about 0.55–0.72 (`Theme.qml:87`, `AdaptiveContainer.qml:65`). Hairline, dashed and none can't be told apart (the earlier audit's point 4). The Matugen template is dark-only (`matugen/chameleon.json`: `.dark` roles, `chassisBase` lightness 6), so no light chassis exists.
**Ideas:**
- On bright backgrounds, switch the glass stroke to `hudHairline` and add a 1 px inner top highlight (`glassSheenTop`) so glass reads as glass rather than as grey.
- Consider a light-chassis token set later.

---

#### Fill × border × shape matrix (source-inferred)

| Combination | Islands | Pill | Notch | Full/dock | Frameless | Ruler | In fused/tabs |
|---|---|---|---|---|---|---|---|
| solid / gradient / tinted × hairline | OK | OK | OK | OK | none drawn (by design) | own chassis | ignored (FR-01) |
| glass | OK, sheen; cap 0.55 (FR-04) | OK | OK | OK | n/a | n/a | ignored |
| none (+ textFloor 0.5) | 50 % base floor, not truly wireframe | same | same | same | truly empty | n/a | ignored |
| double-bevel | OK; signal bridges (FR-06) | OK | OK (bridges skip skew) | dock default | n/a | n/a | lost |
| brackets | OK | square clamps on capsule (FR-15) | ok (body only) | ok | n/a | n/a | lost |
| stepped | ok if bh ≥ 24 | large recess (FR-11) | recess plus strip | same | n/a | n/a | lost |
| accent / glow | selection collision (FR-05); halo fringe (FR-14) | same | same | same | n/a | n/a | lost |
| dashed | OK (CurveRenderer dash, not pixel-checked) | OK | OK | OK | n/a | n/a | lost |

Placement × placement (mixed):
- Fused + tabs: works; one outline (`Geometry.js:233-234`).
- Fused + floating and tabs + floating: the bezel layer depends on the other bar (FR-10). The floating bar has the FR-02 gap.
- Floating + floating: bezel on the Top layer.
- Ruler + tabs: no tabs, explained in `FrameModeCard.qml:57`.

---

#### Alpha stacking
- Bar islands: `panelOpacity` (global 0.92) × fill. Glass is clamped to `[glassFloor, 0.55]` and Hyprland blur applies (bar namespaces only).
- Fused/tabs: a single opaque plate (`Theme.base` alpha 1). Bar opacity is ignored (FR-01).
- Boxed module chips stack a second fill (FR-13).
- Reveal (`revealFrac`) multiplies island opacity, including the border, so partially revealed islands draw semi-transparent hairlines, which is fine.
- Prism rim and droplet bevel (`AdaptiveContainer.qml:146-157,205-213`) are disabled when merged. Both use `layer.enabled`, so they cost an FBO per island only while `prismRim` is on (glass-pills).

#### Palette roles
- Fills: always `Theme.base`. Tinted mixes 14 % accent in sRGB; gradient goes surface → base.
- Strokes: `Theme.hairline` (`#38` + on_surface under Matugen, `#38E5E5E5` static, `#55F2F2F0` monochrome).
- Accents: `signal` (Matugen `primary`) by default for accent, glow, bridges and brackets (FR-05/06).
- Prism: `prismPrimary/Tertiary/Secondary`, falling back to signal/nominal/muted.
- Matugen is dark-only.

#### Coverage gaps (what a runtime capture would settle)
1. FR-08 pixel size of the crossed-shoulder hole: nested Hyprland, top TABS, two adjacent split islands, 4× crop of the joint (chamfer, round, square).
2. FR-10: maximized, fullscreen and floating windows against fused/tabs/floating plates, and layer order with mixed placements. Run `hyprctl clients`/`layers` in the nested session plus screenshots.
3. FR-07: fused notch with `notchMotion.behavior` extend and fold-in, captured mid-animation and at rest.
4. FR-04/FR-14: blur on the launcher, notifications and toasts with glass presets over a text window, and a glow fringe crop.
5. Dashed strokes under `Shape.CurveRenderer` (dash support and pattern scaling) and glow halo clipping at screen edges for flush bars.
6. Multi-monitor: `Ui.frameTabs` keyed by output; `ShellState.barExclusiveExtent` per screen while `Hypr.bezelGaps` takes the *minimum* reserve over screens (`Hypr.qml:237`), which may under-gap a screen whose profile reserves more.
7. HiDPI or fractional scale: 0.5 px rim grow and 1.5 px strokes.
8. Light wallpaper with a fused bezel (opaque plate, should be fine) and tinted fill on Matugen.
9. Whether stale tab bays persist when a bar switches from islands to ruler. In the earlier contact sheet `/tmp/chameleon-bar-audit/tabs.png` (row `tabs-pill-ruler-idle`), trapezoid bumps on the bottom rim seem to line up with the previous scene's bottom islands, yet ruler mode reports no tabs. The source says they should clear via `FrameTabReporter.active → bay null` and `Ui.qml:48-57`. Possible stale-tab bug (unconfirmed): switch bottom islands → ruler in TABS live and capture the bottom rim.

#### Prioritized improvements
1. **FR-03** one-line fix: move the comment and restore the slider props.
2. **FR-02** use `bezelRim` for vertical floating offsets, and dock flush islands to the rim.
3. **FR-01** a bezel surface that follows fill and opacity (or an explicit "Frame surface" control), with an honest hint in GeometryTab.
4. **FR-05/FR-06** a `Theme.decor` token, a neutral HazardBar variant, and a selection form distinct from accent borders.
5. **FR-04** extend the blur regex to all chameleon surfaces and unify the glass formula in `Theme.fill`.
6. **FR-08** merge or clamp overlapping tabs, plus a geometry-check case.
7. **FR-07/FR-09** publish live notches to the bezel, and grey out inert overrides with reasons.
8. **FR-12** one panel-surface resolver for all drawers and popups.

Design and polish within the Operate rules:
- One frame grammar: plate, then 1 px rim, then optional 1 px inner lip. Accent appears only on focus or selection.
- Tab islands could take a 1 px `Theme.elevated` inner lip like the solid bezel (`ScreenBezelLayer.qml:93-98`) so tabs read as machined from the plate.
- Glass on light backgrounds: an adaptive hairline plus top sheen rather than a darker floor.
- Motion: frame-mode switches currently snap the bezel path. A 160 ms OutCubic opacity cross-fade of the plate (not a path morph) would hide the reflow cheaply. Gate it on `Theme.reducedMotion`.
- Corner caps in cockpit mode in `muted` at rest, lit to `signal` only while SYS.CFG or edit mode is open (state-driven colour, "quiet until it matters").


## Appendix D — Visual evidence review (PIXEL-PRIOR)

### Lane: Visual evidence review (pixels): frames, bar, bezel

Reviewer lane: VISUAL EVIDENCE (audit only, no repo edits, no live desktop contact).
Evidence root: `/tmp/claude-1000/-home-bender--config-quickshell-chameleon/cc1509aa-a6d7-4b94-a1ff-ddcd3c1553cb/scratchpad/frames-audit/bar-audit-evidence` (copy of /tmp/chameleon-bar-audit: 82 raw captures in `captures/` + 17 contact sheets).
Zoom crops (nearest-neighbour, 2-4x) made for this report: `docs/reviews/chameleon-frames-evidence/crops/`.
Capture setup (from `run.py`): nested Hyprland, 1920x1080 @1x, `awww clear` solid wallpapers `#20242b` (dark) and `#e8e4db` (light), bezel mode `cockpit`,
top bar notch `{edge:bottom,width:260,depth:14,slope:14}`, bottom bar enabled. Placements: unframed (`bezel.enabled=false`), floating, tabs, fused (`bezel.frameModes.{top,bottom}`).

Grading: every finding below is **seen in pixels** unless marked *source-inferred*. File:line references are given as the likely cause and are always *source-inferred* (read from code, not proven by capture).
Wi-Fi captures show real nearby SSIDs; this report never quotes them.

#### Measured values (pixel sampling with `magick … %[hex:p{x,y}]`)

| Sample | Capture @ px | Value | WCAG ratio |
|---|---|---|---|
| Clock ink on light glass | light-glass-static-hairline @ (925..995,14..28) max / fill @ (930,20) | #F2F2F0 on #757471 | **4.17:1** (below 4.5 for 9-12 px text) |
| Frameless clock on light wallpaper | light-frameless-static @ (935,20) | #F2F2F0 on #E8E4DB | **1.13:1** (matugen: ~1.05:1) |
| Hairline vs glass fill (light) | light-glass-static-hairline @ (300,8) vs (300,15) | #7C7C79 vs #797874 | **1.06:1** (hairline invisible) |
| Glass fill vs light wallpaper | (300,15) vs (300,40) | #797874 vs #E8E4DB | 3.68:1 |
| NET nominal dot on light pill | light-rounded-pill @ (1716,20) | #445D41 on #737370 | **1.53:1** |
| Dark island fill vs dark wallpaper | unframed-islands-islands-idle @ (1719,20) vs (500,500) | #1D2024 vs #20242B | 1.05:1 (silhouette carried by hairline only) |

#### Findings

### V-01 High: Fused placement puts bar content on top of the bezel corner caps and outside the island tabs
- **Evidence (pixels):** `captures/fused-islands-islands-idle.png`, crop `220x60+0+0` → `crops/fi-tl.png`: workspace chip "1" (x≈22-42, y≈6-24) overlaps the vermilion corner cap (x≈6-30). The island tab's outer shoulder starts at x≈38, so the chip sits outside its own tab. Crop `220x60+1700+0` → `crops/fi-tr.png`: "SYS" (x≈1878-1897) runs under the right corner arc, past the tab shoulder at x≈1885. Crop `220x60+0+1020` → `crops/fi-bl.png`: bottom "SYS.STATUS // NOMINAL" starts at x≈22, inside the bottom-left cap's arc and left of the tab body (x≈38). The same chip-to-cap collision shows in every fused top row of `fused.png` (x≈22).
- **Reproduce:** `geometry.bezel.enabled=true`, `bezel.mode=cockpit`, `bezel.frameModes={top:"fused",bottom:"fused"}`, `layout.bars.top.shape=islands`, `bars.bottom.mode=islands`, top and bottom edges.
- **User sees:** the active-workspace chip and the SYS button sit on the accent corner. The island tabs are drawn, but their content isn't inside them.
- **Likely cause (*source-inferred*):** `modules/DynamicBar.qml:391`: `stripInset` adds `+ 24` only for `tabs` ("tabs clear the corner reach"). Fused uses bare `ShellState.bezelBarX`, while the tab geometry is placed with the corner reach.
- **Fix:** use one inset for the tab path and the content strip. Fused should also clear the corner reach, or derive the content x from the tab's x0/x1 (FrameTabReporter). Add a geometry check: the content rect must lie inside the tab polygon.
- **Confidence:** high (pixels); cause medium.

### V-02 High: Bottom "notched" bar draws its readouts outside the chassis (unframed, floating) and off-screen (fused)
- **Evidence:** `captures/unframed-notch-notched-idle.png` crop `240x50+0+1030` → `crops/un-bl.png`: the plate spans y≈1052-1072, and the "SYS.STATUS // NOMINAL" baseline is at y≈1078, below the plate, touching the output edge. `floating-notch-notched-idle.png` crop `240x60+0+1020` → `crops/fln-bl.png`: same, and the label also crosses the bezel's bottom-left cap. `fused-notch-notched-idle.png` crop `240x60+0+1020` → `crops/fun-bl.png`: the label is cut by the screen edge (only the top half of the glyphs is visible). CPU/MEM/barcode on the right behave the same (`fused.png` row 4).
- **Reproduce:** `bars.bottom.mode=notched`, `bars.bottom.attach=floating`, any placement. This confirms prior finding 1 of `docs/reviews/chameleon-bar-visual-audit.md`.
- **User sees:** status text hanging below the bar. In fused, half the glyphs are clipped.
- **Fix:** compute one body rect (chassis and content) for notched bottoms and anchor the text baseline to it. Test all four placements.
- **Confidence:** high.

### V-03 High: Tabs placement with the bottom ruler draws tabs and ruler as two unrelated layers
- **Evidence:** `captures/tabs-pill-ruler-idle.png` crop `240x60+0+1020` → `crops/tpr-bl.png`: ruler ticks and baseline (y≈1058) run straight through the left tab's chamfer. "HORIZON // 1PX" starts at x≈16, on the corner cap arc. "FALLBACK // 1920x1080" ends at x≈203, past the tab's right shoulder (x≈180). Crop `240x60+840+1020` → `crops/tpr-bc.png`: an empty center tab (x≈925-970) sits above the "PILL // WS 1" chip, which straddles the tab's bottom edge.
- **Reproduce:** `frameModes.bottom=tabs`, `bars.bottom.mode=ruler` (top shape pill).
- **User sees:** three empty tab "bumps" with ruler text laid across them. It reads as a rendering glitch.
- **Likely cause (*source-inferred*):** `modules/bar/BarGeometry.js` `resolveAttach` says "The ruler does not draw module islands", but the bezel still cuts tabs for the ruler bar (`tabReach` / `DynamicBar.qml:30`).
- **Fix:** with ruler + tabs, don't cut tabs (thin rim plus floating ruler), or treat ruler + tabs as ruler + fused. `audit/BOTTOM-FRAME.md` already lists this combination as only partly addressed.
- **Confidence:** high (pixels).

### V-04 Medium: Empty island renders as a visible tab/bump (fused/tabs bottom)
- **Evidence:** `captures/fused-islands-islands-idle.png` crop `220x60+850+1020` → `crops/fi-bc.png`: a ~50 px trapezoid tab at x≈925-975 holds no module. Also seen in `tabs-frameless-islands-edit.png` and `tabs-islands-islands-edit.png` (bottom center, x≈960) and in `tabs-pill-ruler-idle.png`.
- **Reproduce:** `frameModes.bottom=fused|tabs`, `bars.bottom.mode=islands` with an empty bottom center section.
- **Fix:** skip tab geometry for sections with zero visible modules, except while edit mode shows them as drop zones.
- **Confidence:** high (pixels); cause not traced.

### V-05 Medium: Fused islands lose their tab cutouts when edit mode opens (geometry jump)
- **Evidence:** idle `fused-islands-islands-idle.png` shows tab shoulders at x≈38-150, 905-1015 and 1680-1885. `fused-islands-islands-edit.png` crop `280x80+1640+0` → `crops/fie-tr.png` shows a straight inner bezel edge with no shoulder (same in `fused-edit.png` row 3).
- **Reproduce:** the V-01 config, then `qs ipc call chameleon edit` (toggle).
- **User sees:** the frame silhouette changes the moment edit mode opens, so the user edits a different shape than the one they will get. Edit zones also cross the bezel (V-11).
- **Fix:** keep the bezel cut stable in edit mode and overlay the drop zones inside the existing tabs.
- **Confidence:** high (pixels).

### V-06 Medium: Tabs (and fused) silently drop the selected bar shape: notch, pill and full look identical
- **Evidence:** `tabs.png`: islands, frameless, full, notch and pill top rows are the same three-shoulder plate. `captures/tabs-notch-notched-idle.png` crop `300x50+810+0` → `crops/tn-tc.png`: the clock sits in a flat band with no notch. Crop `300x60+810+1020` → `crops/tn-bc.png`: the bottom "notched" is flat. In `fused.png`, frameless/full/pill rows are identical too (content in the bezel band, no plate).
- **Likely cause (*source-inferred*):** `modules/DynamicBar.qml:56`: `baseNotches: frameMode === "tabs" ? [] : …`.
- **Fix:** make the bezel tab use the bar's notch profile (center tab = notch), or grey out shape chips that have no effect in this placement, with a one-line reason (`FrameModeCard.qml` already does this for ruler).
- **Confidence:** high (pixels). Confirms prior finding 4.

### V-07 Medium: Light wallpaper: glass reads as flat opaque grey, border modes collapse, clock under AA contrast
- **Evidence:** `border-closeups.png` and `captures/light-glass-static-hairline.png` crop `300x50+700+0` → `crops/ls-hair.png`. The measured values above give a 1.06:1 hairline and 4.17:1 clock ink. Hairline, dashed and none are indistinguishable at 1x (`light-glass-{matugen,static}-{hairline,dashed,none}.png`). Glass shows no lightening or frost and looks like a #757471 slab with darkened alpha.
- **Reproduce:** `global.fill=glass`, `theme.source=static|matugen`, wallpaper `#e8e4db`, `bars.top.shape=notch`.
- **Fix:** on bright backgrounds (WallpaperService.bgLuminance), switch glass to a light tint with dark ink (Theme.hudText), or raise scrim alpha. Draw the hairline as a dual-tone edge (light inner, dark outer) so it holds on both luminances.
- **Confidence:** high.

### V-08 High: Frameless and rounded-pill labels vanish on light wallpaper
- **Evidence:** `pill-and-frameless.png` top row (`captures/light-frameless-static.png`, `light-frameless-matugen.png`): the clock and NET/VOL/SYS are at 1.05-1.13:1. Only the dark workspace chips survive. `light-rounded-pill.png`: nominal dot 1.53:1.
- **Reproduce:** `bars.top.shape=frameless`, `global.fill=solid`, light wallpaper (either palette).
- **Fix:** frameless bars must use adaptive ink (`Theme.hudText` auto) or a localized scrim behind text runs. Same for status dots. Confirms prior finding 3.
- **Confidence:** high.

### V-09 Medium: "stepped" border floats a vermilion hazard strip in the wallpaper gap above the bar
- **Evidence:** `captures/light-glass-static-stepped.png` crop `640x50+640+0` → `crops/ls-step.png`: a 3 px diagonal-stripe band at y≈6-9 spans x≈730-1190, detached above the chassis top (y≈10). Matugen variant: the same strip in blue at the same place.
- **Palette role:** striped hazard pattern in signal color at rest. DESIGN.md reserves stripes for `Theme.warning` faults, so an idle bar reads as "fault".
- **Likely cause (*source-inferred*):** `components/AdaptiveContainer.qml:160-169`: HazardBar `variant: "signal"` at `y: root.topDepth + 1`. For a floating top bar the step recess/topDepth puts it outside the drawn body.
- **Fix:** make the stepped accent a neutral `Theme.hairline`/`muted` tick row inside the recessed bay, or drop it. Never use stripes outside warning.
- **Confidence:** high (pixels).

### V-10 Low-Medium: Semantic color misuse in resting state
- **Evidence:** `unframed-full-dock-idle.png` crop `240x50+0+1030` → `crops/ud-bl.png`: signal-red hazard stripes "////" next to "SYS.STATUS // NOMINAL" (dock mode, all placements). CPU/MEM segmented meters fill in vermilion at 5-30 % load (`crops/ud-br.png`, `bottom-notch-detail.png`), which reads as alarm. Bezel cockpit caps are permanent signal-orange on every frame (`ScreenBezelLayer.qml:15,114`, *source-inferred*), so signal no longer means "focus".
- **Fix:** meters in `Theme.text`/`textSecondary` that cross to warning only past a threshold. Remove the dock stripes or gate them on a fault. Use `Theme.muted` caps by default, with signal reserved for focused output or edit mode.
- **Confidence:** high (pixels); role reading per DESIGN.md.

### V-11 Low: Edit-mode drop zones and grips ignore the frame
- **Evidence:** `fused-islands-islands-edit.png` crop `220x80+0+0` → `crops/fie-tl.png`: the LEFT dashed zone crosses the bezel's inner top edge and the corner cap. Crop `280x80+1640+0` → `crops/fie-tr.png`: the RIGHT zone's dashed edge runs into the right cap arc, and the "::" grip touches the SYS grid icon.
- **Fix:** clip zones to the content rect from V-01 and give grips a fixed gap token.
- **Confidence:** high.

### V-12 Low: Bento/Wi-Fi popup frame language and anchor
- **Evidence:** `captures/fused-islands-islands-wifi.png` crop `520x110+1400+0` → `crops/fu-wifi.png` (also `ta-wifi.png`, `un-wifi.png`): the 1 px vermilion connector sits at x≈1690 (popup center), about 180 px left of the SYS trigger (x≈1870). The popup is a plain rounded rectangle (radius ≈4) with no chamfer or cap, beside chamfered tabs and rounded vermilion caps. In tabs mode it floats free under the right tab instead of growing from it (HerdrDrawer already grows from its host). `fused-notch-notched-wifi.png` crop `260x60+1660+300` → `crops/fn-wifi-bot.png`: a lone vermilion L-mark on the list's bottom-right corner only, an unclear signal (looks like a half-drawn focus bracket).
- **Likely cause (*source-inferred*):** `modules/BentoControlCenter.qml:84-89`: connector x from `pop.bar.bentoAnchorX`, which seems to resolve to the popup or section center, not the SYS module.
- **Fix:** anchor the connector to the trigger's mapped center. In tabs/fused, grow the popup from the owning tab (the shared path HerdrDrawer uses). Give the popup the bar's corner language (chamfer and neutral caps).
- **Confidence:** medium (anchor value not traced).

### V-13 Low: Double and offset strokes along joins
- **Evidence:** `crops/fi-bc.png` and `crops/fun-bc.png`: tab and notch cut edges carry two parallel strokes about 3 px apart (rim stroke plus island stroke). `crops/tn-bc.png`: two horizontal lines at the tabs inner edge. `crops/fl-tl.png` / `fd-tl.png`: the vermilion cap arc and the grey inner frame stroke run 2 px apart with different radii, so the corner reads as two outlines.
- **Fix:** with a bar in the frame (tabs/fused), draw one stroke owned by the bezel. Concentric radii: inner = outer − inset.
- **Confidence:** medium-high (pixels at 1x; may be intentional bevel).

### V-14 Low: Floating frame with flush bar: corner radius mismatch
- **Evidence:** `crops/fd-tl.png`, `crops/fd-tr.png` (`floating-full-dock-idle.png`, `160x50+0+0` and `+1760+0`): the square flush plate sits under a ≈10 px rounded frame corner, leaving wedge gaps at both top corners.
- **Fix:** inherit the frame's inner radius on the flush bar's outer corners in floating placement.
- **Confidence:** medium.

### V-15 Low: Content truncation and subpixel fringes
- **Evidence:** `crops/ud-br.png`: dock barcode caption elided to "CHAMELEON // ..". All small text shows RGB fringes (`crops/fi-tl.png` digits 2-4, `fi-tr.png` "NET // OK"). This is subpixel AA on layer surfaces and will be wrong on BGR/rotated outputs and over glass.
- **Fix:** widen or remove the caption. Consider grayscale text AA for shell surfaces (verify with the Qt docs before changing).
- **Confidence:** medium (fringe could be compositor/capture-dependent).

#### Not reproduced / cleared
- The EDIT MODE toolbar looked "clipped" in `fused-edit.png` rows 2/4. This is a contact-sheet crop artifact (`crops/fd-edit.png` shows it whole).
- Notch hover-extend (`notch-hover.png`) keeps the clock centered and the stroke continuous.
- The fused bottom ruler join (`crops/fu-bl.png`) is continuous, as `audit/BOTTOM-FRAME.md` claimed.

#### Coverage gaps (what the matrix does not show)
1. **Window frames**: no client windows were open. WindowFocusOverlay modes (brackets / hairline / double-bevel / stepped), active vs inactive, floating vs tiled vs maximized vs fullscreen, and group borders are all unseen. Needs a nested-Hyprland run with two kitty clients (one floating), captured at focus A/B, maximized and fullscreen.
2. **Mixed placements**: `frameModes.top != bottom` (e.g. top fused + bottom tabs, the user's saved state per BOTTOM-FRAME.md) was never captured. The script always set both equal.
3. **Matugen on real wallpapers**: only solid #20242b / #e8e4db were used. No dark/saturated image wallpaper, no mid-luminance, so `Theme.hudText` auto switching was not exercised.
4. **Fills**: only glass (light) and solid were captured. `fill=none`/gradient and `global.opacity` steps other than 0.6 are missing. No border modes at all on dark.
5. **Border-mode x placement**: border modes were tested only on unframed notch. They were not tested on bezel caps, tabs or popups.
6. **States**: no hover/pressed, no warning/fault (`[!]` + HazardBar), no reduced motion, no animation frames (open/close of Bento, notch).
7. **Outputs**: 1x 1080p only. No fractional scale (1.25/1.5, where seams usually appear), no second monitor, no vertical/side bars.
8. **Other surfaces**: lock, OSD, notifications, launcher, HerdrDrawer and TacticalIsland frames were not captured.

#### Prioritized improvements
1. **Single body rect per bar** (V-01, V-02, V-11): chassis, tabs, edit zones and content share one computed rect from BarGeometry. Add a geometry-check case: "content inside body", run for all 4 placements x 5 shapes.
2. **Ruler + tabs and empty-island rules** (V-03, V-04): no tabs for ruler bars or empty sections.
3. **Light-background contract** (V-07, V-08): adaptive ink and dual-tone hairline. Add light-wallpaper captures to the smoke matrix and gate on 4.5:1 text / 3:1 non-text.
4. **Semantic color cleanup** (V-09, V-10): stripes and amber only for faults. Meters and stepped accents neutral. Bezel caps muted at rest and signal on focus/edit.
5. **Stable edit geometry** (V-05) and **shape honesty in tabs/fused** (V-06).
6. **Polish within Operate**: concentric radii and one owner per stroke (V-13, V-14). Bento grows from its tab with a connector on the trigger (V-12). A 140-180 ms OutCubic reveal of the tab when Bento opens, gated on `Theme.reducedMotion`. A 1 px light inner bevel (glassSheenTop) on glass plates only, so glass reads as glass on light and dark without blur cost.
7. **Extend the capture harness** (coverage gaps 1-3, 7): windows, mixed placements, image wallpapers, 1.5x scale.

