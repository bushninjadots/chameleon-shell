# Workspace overview audit — 2026-12-19

Scope: `modules/WorkspaceOverview.qml`, `modules/overview/**` (grid + canvas), `modules/bar/OverviewModule.qml`, `modules/island/Overview*.qml` — 33 QML files (4,907 lines) + 3 JS files.
Method: repo checks; `qt-qml-review` (linter + qmllint + 4 shard agents, A1–A7); design agent (`impeccable` audit, `qt-ui-design`); motion agent (`accessible-animation`, `60fps-animation`, `animation-principles`). Read-only review; no profiling; hover findings inferred from the documented Qt 6.12 HoverHandler starvation.
Baseline: overview-check, canvas-overview-check (35/35), bar-overview-check pass; every file parses; no hex colours, literal font sizes or raw durations. qmllint's `qs.*` unresolved rows are noise.

## Fixed in this pass (bd chameleon-z4sq)

| # | Finding | File | By |
|---|---|---|---|
| 1 | Closed overview kept `Hypr.clients` bound → every client event re-ran card bindings while closed | WorkspaceOverview.qml | Claude |
| 2 | Ink layer ticked at 31 Hz the whole time the overview was open, idle or not | canvas/OverviewInkLayer.qml (idle 66 ms tick, wake on flights/drag/pointer/phase) | Claude |
| 3 | Wallpaper-grid particle colours built as new strings per particle per frame | OverviewInkLayer.qml (`_bgCss` lookup table, same colours) | Claude |
| 4 | Ink HoverHandlers on full-size overlays above the chrome/search controls (Qt 6.12 hover starvation) | OverviewInkLayer.qml, CanvasSearchInk.qml (handler moved to the parent) | Claude |
| 5 | Search ink repainted every frame while the pointer rested on the bar | CanvasSearchInk.qml (sleeps when still, wakes on motion) — also affects the Command Deck | Claude |
| 6 | HUD/EDIT/FOLD buttons rebuilt on toggle → keyboard focus lost | canvas/CanvasSearchBar.qml | Claude |
| 7 | HUD pills + transport buttons rebuilt on toggle → keyboard focus lost | canvas/CanvasHud.qml | opencode |
| 8 | Unused `minClock`; dead "Nothing playing" fallback | canvas/CanvasChrome.qml | opencode |
| 9 | `toggleHud` edit-exit kept pan velocity | canvas/CanvasActions.qml | opencode |
| 10 | Pan release flung the camera after the pointer stood still | canvas/CanvasPanArea.qml | opencode |
| 11 | Peek read "EMPTY · EMPTY"; untranslated counts | WorkspacePeek.qml | opencode |
| 12 | `wsName` re-filtered all clients twice per card | GridCard.qml | opencode |

Verified: qmlformat parse on all 10 files, the three overview checks pass, live shell reloaded with no new warnings.
**Not yet verified on screen** (no headless preview on this Arch box; the user was gaming): ink idle look at 15 fps, hover on search results/tool buttons/chrome, focus staying on toggled HUD buttons, deck ink.

## Fixed in batch 2 (bd chameleon-25ki, chameleon-t4qr)

| Finding | File | By |
|---|---|---|
| Grid cards rebuilt on every workspace change → integer Repeater models, cards reused | overview/GridOverview.qml | opencode |
| Dead pointer-leave close + 3 HoverHandlers removed; `leaveCloses: false` dropped | GridOverview.qml, island/OverviewBody.qml | opencode |
| Extra 180 ms window refresh on every island open | island/OverviewBody.qml | opencode |
| Window list fetched 3× on open; duplicate focusWindow; "DP-1" fallback | WorkspaceOverview.qml | Claude |
| Silk FrameAnimation ran every vsync while idle → 15 fps Timer when idle | canvas/OverviewSilkBackdrop.qml | Claude |
| `_particles` rebuilt twice on ink-mode change | canvas/OverviewInkLayer.qml | Claude |
| Typing sampled text with ink off; icon cache kept old theme colours | canvas/CanvasSearchInk.qml | Claude |
| Spectrum bindings updated inside the hidden HUD / spines | canvas/CanvasHud.qml, canvas/CanvasSpine.qml | Claude |

## Stutter: measured and fixed (2026-12-19)

Qt 6 ignores `Canvas.FramebufferObject`: both full-screen ink canvases were CPU images painted during polish on the GUI thread
and uploaded whole on every ink tick. Measured on a QA copy (QSG_RENDER_TIMING + qmlprofiler via `qs --debug`), overview open and idle:

| variant | GUI polish per frame p95 / max | frame-time p95 (profiler) |
|---|---|---|
| ink full, full-res canvases | 14 / 18 ms | 31 ms (36 frames > 33 ms) |
| ink off | 0 | 13 ms |
| ink full, half-res canvases (shipped) | 8 / 11 ms | — |

`renderStrategy: Canvas.Threaded` was tried and was worse. Frame gaps alone are not a usable metric here: VRR and other
clients changed them run to run with identical code. Still over the 8.3 ms budget at 120 Hz on p95: next levers are fewer
ctx calls per particle (batch by style), a cheaper stepParticles, or the "subtle" ink setting (230 particles instead of 460).

### Batch draw + allocation-free step (2026-12-19, not yet measured)
- Ink dots and streaks are drawn in batches: one path per (colour, alpha rounded to 1/16, line width) instead of ~12
  context calls per particle (460 particles -> a few dozen fills/strokes per tick). Tendril droplets batch per curve.
- `stepParticles` reuses one scratch point (rectPerimeterPoint / spineFlowPoint / bezierPoint take an `out` array), squares
  distances instead of `Math.hypot`, and caches the "+" glyph points per rect.
- QA measurement was blocked: the QA overview's HyprlandFocusGrab closes it as soon as the user focuses another window.
  Measure with the user idle, or sample the live shell while the user holds the overview open.

## Still open

Performance
- CanvasMath.js over the 350-line ceiling (tracked with chameleon-2peu ceiling drift).

Keyboard / a11y
- Canvas mode can't step into windows; no keyboard close anywhere (CanvasKeys.qml:131).
- Reduced motion is all-or-nothing (`Theme.animMs` → 0 kills fades too); ink durations bypass `Theme.animMs`.

Design (needs a call — "ask before inventing big UI")
- 8–9 px action labels; "CLICK TO SWITCH" in `Theme.muted` (GridCard.qml:169-171).
- `Theme.signal` = current workspace in grid but selection in canvas; also used for hover and decoration (ink, spectrum).
- Fake padded EMPTY cards with fewer than 5 workspaces; silent cut-off above 5 (OverviewMath.js:99).
- Middle-click close / drag-to-move never mentioned in hints; copy differs between grid, canvas and preview.
- Single-monitor only.
- Close animation uses entry curves (CanvasMotion.qml:49).

Cleanup
- `cockpit` prop on OverviewBody unused (still set by BarPopoutPages/OverviewPopup — remove all three together). `parseHexRgb` and the "icon" morph branch are only used by tools/canvas-overview-check.mjs.
- To verify: drop-chip rect not re-mapped when the card moves (CanvasDragLayer.qml:10); GridOverview implicitWidth bound to its parent (GridOverview.qml:64).
