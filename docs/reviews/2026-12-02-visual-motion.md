# Visual and motion audit — WS3 (2026-12-02)

Workstream 3 of [the post-audit deep review plan](2026-12-02-post-audit-deep-review-plan.md). Owner: t4y (Claude Code),
Concord `CHAM-DEEP-VISUAL`, branch `visual/ws3` (worktree `chameleon-visual`), cut from `main` at `af8b983`.
Scope: bar popouts, glass, reduced-motion parity, contrast, 60 fps feel. Bento panel lifecycle and side rails untouched.

## Method

- Static: every `Behavior`, `*Animation`, `*Animator` and literal `duration:` in QML checked for `Theme.animMs` /
  `Theme.reducedMotion` gating and for animated layout properties.
- Runtime: copies of the tree under a scratch `HOME` with the live `state/`, `qmlprofiler` attached
  (`quickshell --debug`), the real `IslandPopupHost.toggle()` path cycling Volume → Wi-Fi → Time → Player every 1.3 s
  for 18 s; once with motion on, once with `theme.reducedMotion: true`.
- Contrast: `services/theme/Contrast.js` (the runtime floor) on the default chassis (`#111214`) and text (`#F2F2F0`)
  over white / light-grey / mid-grey / dark wallpapers, with `Theme.glassFloor` computed from the same ramp as
  `Theme.qml` (`hudScrimAlpha`).

## Findings

| # | Severity | Area | Finding | Status |
|---|---|---|---|---|
| V1 | High | Contrast | Glass fill in `IslandPopup` (side-rail / corner-dock popups), `TacticalIsland` (media drawer) and `HerdrDrawer` was `min(opacity, 0.55)` with **no wallpaper floor**. Primary text on a white wallpaper: **3.69:1** (fails 4.5:1); light-grey 5.01:1. The bar popout stage and Bento already floor glass at 0.86 | **Fixed**: `max(min(opacity, 0.55), Theme.glassFloor)` — the floor the bar itself uses. White → **6.74:1**, light-grey → 8.29:1; mid-grey and dark wallpapers unchanged (floor 0.34 / 0, ratios identical), so no visual change on normal setups |
| V2 | Medium | Contrast | `textSecondary` (65 % alpha) on those glass panels stays below 4.5:1 on near-white wallpapers even with the floor: 2.49 → **3.92:1** (white), 3.13 → 4.58:1 (light-grey) | Open: needs a design call — a stronger glass floor for text-bearing panels or a contrast floor for `textSecondary` that accounts for translucency |
| V3 | — | 60 fps | Bar popouts (motion on): **788 / 794 real frames ≥ 50 fps**, 5 at 30–49 fps, 1 below 30; fps p5 58 (start/stop samples ≤ 2 fps excluded — they are the gaps between toggles, not frames) | Pass |
| V4 | Low | Motion rule | `BarPopoutStage` animates the panel's `width` / `height` (page morph) and `WindowFocusOverlay` frames animate `x/y/width/height` (85 ms). Both are gated by `!Theme.reducedMotion` and measured smooth (V3), but they relayout per frame, against the "transform/opacity only" rule | Recorded; no change (no measured jank, a morph by design) |
| V5 | — | Reduced motion | Popouts snap under reduced motion: the per-frame outline recompute (`BarPopoutStage.outlineSvg`, 2,177 evaluations with motion) does not occur. All popout `Behavior`s / `revealAnim` are gated; `RollingLabel`, `StatusMorph`, `LiquidSpan`, `WorkspacesModule` pill, `FilmstripWheel`, `LapTrail`, `PrismRim`, `GlintPulse`, `CustomizerCard` flash go through `Theme.animMs` (0 under reduced motion) or an explicit `reducedMotion` check. `PowerMenu` confirm countdown and toast auto-dismiss are functional timers, correctly exempt. Lock `UnlockWipe` (literal 220 ms) is hidden under the lock's own `reducedMotion` | Pass |
| V6 | Low | Reduced motion | The reduced-motion run still logged ~350 animation-driver frames. **Traced** by instrumenting all 103 `*Animation` / `*Animator` / `FrameAnimation` objects (`onRunningChanged` → file:line + timestamp) in a copy: every one started in the **first 0.4 s after launch** — colour `Behavior`s (`BarWell:49`, `SegmentedMeter:52`, `TacticalToggle:60/84/117/139/179`, `WorkspacesModule:123`) and the workspace pill (`:44/:45`) animating the defaults → saved theme / Matugen colours, before `theme.json` (and so `reducedMotion`) had been read. None started during the 14 popout toggles | **Fixed**: `Theme.animMs` returns 0 until `Theme.settled` (`ShellState.themeLoaded` — new flag set after `theme.json` is applied — and the first Matugen read done; both flags are set after their data lands). Reduced-motion run: summed animation time **2,266 ms → 17 ms** (only zero-length start/stops). Normal-motion run: popout stage / page slide / fade / label morph still animate (44.6 s summed over the cycle). Side effect for everyone: the load-time colour jump at launch is now instant (it was an artifact, not designed motion; designed start-up motion waits for its own 1.5 s ready timers) |
| V7 | Medium | Performance | `ConnWifiList` used a `Repeater` over `NetworkService.networks` (a replaced JS array): every scan recreated every row | **Fixed**: `ListModel` of SSIDs edited in place by `modules/connections/NetListSync.js` (remove / move / insert plan, checked by `tools/netlist-sync-check.mjs` incl. a 500-case fuzz); rows read live data from a by-SSID map. Wi-Fi popout held open 40 s across rescans: row delegates created **219 (main) → 115** — the 115 are the list's two instantiations × ~57 networks; rescans create **0** rows. Screenshots before / after a rescan identical; no QML errors |

Decisions: V2 stays a design call; V4 is measured-by-design (smooth, `!reducedMotion`-gated layout morph).

## Verification

- All node checks pass in the worktree; the three patched files parse (`qmlformat`).
- Contrast numbers from `services/theme/Contrast.js` (the same functions `Theme.qml` uses at runtime).
- Popout runs: QA copies, live `state/`, scratch `HOME`; traces kept out of the tree.
