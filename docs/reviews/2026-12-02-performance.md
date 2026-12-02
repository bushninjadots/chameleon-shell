# Performance — WS2 (2026-12-02)

Workstream 2 of [the post-audit deep review plan](2026-12-02-post-audit-deep-review-plan.md). Owner: t4y (Claude Code),
Concord `CHAM-DEEP-PERF`, branch `perf/ws2` (worktree `chameleon-perf`), cut from `main` at `676451a`.

## Method

- Each measurement ran a copy of the tree under a scratch `HOME`, with the live `state/{layout,geometry,theme,hud,hypr}.json`
  copied in, on the same machine (Ryzen 5 7430U, eDP-1 1920x1080@60, Hyprland 0.57.2, Quickshell 0.3.2). Music player
  **paused** in every run.
- Idle CPU: `utime+stime` from `/proc/<pid>/stat` over 60 s, after a 20 s warm-up, no profiler attached.
- Memory / threads / children: `/proc/<pid>/status` (`VmRSS`, `RssAnon`) and direct child processes at the end of the window.
- Frame time: `qmlprofiler` attached through `quickshell --debug 47811 --waitfordebug` (interactive record/stop), Bento
  opened and closed three times; traces parsed with the qt-qml-profiler parser. Traces are kept out of the tree.

## Results

| Metric | main `676451a` | perf/ws2 | Change |
|---|---:|---:|---|
| Idle CPU (one core, 60 s) | 4.48 % | 0.05 % | cava no longer runs while nothing plays |
| Child processes at idle | `nmcli`, `cava` (1.5 %) | `nmcli` | — |
| RSS / anon at idle | 454 MB / 327 MB | 376 MB / 251 MB | −78 MB / −76 MB until SYS.CFG is first opened |
| RSS / anon after SYS.CFG opened | — | 484 MB / 346 MB | window kept after the first open (state, search index, position) |
| Threads | 49 | 47 | — |
| Frame time p50 / p95 / p99 (Bento ×3) | 17.24 / 17.24 / 32.26 ms | 17.24 / 17.24 / 17.24 ms | p99 tail gone |
| Frames > 33 ms / > 50 ms | 3 / 2 | 1 / 1 | the remaining one is the startup frame (present in both) |
| SpectrumVis Canvas paints in the trace | 3,506 | 0 | — |
| cava lines handled in the trace | 886 | 0 | — |

## Root causes and changes

| # | Finding | Change (gating only, no visual change) |
|---|---|---|
| 1 | The bar dot visualiser held the cava stream whenever the bar was visible and unmuted (`DynamicBar.dotListening`) and used it to *detect* playback, so cava ran 24/7 and `AudioService` parsed ~30 lines/s | `dotListening` also requires an MPRIS player to be playing (the feature is "playback-only") |
| 2 | Every `SpectrumVis` called `requestPaint()` on each spectrum update and kept its 33 ms sway timer even when hidden or in a closed window | `SpectrumVis.onScreen` (visible, non-zero width, window visible) gates `requestPaint` and the sway timer; one repaint when it comes back on screen |
| 3 | The SYS.CFG window (~3,300 controls) was built at startup though closed | the window moved to `modules/customizer/SettingsPanel.qml` (extraction contract: `required property var host`); `RuntimeCustomizer` keeps state, `cfg` IPC and the 10 s auto-revert and creates the panel on the first open (`LazyLoader`), then keeps it. The saved window position now loads synchronously so the first open does not jump |

Static review (no change needed): the four `running: true` timers are one-shot startup arms (Osd, DynamicBar, Expander,
NotchMotionHost); both `FrameAnimation`s are gated (`DotVisualizer`: visible + audio/pointer motion; `DeskPet`:
`framesRunning`); the four `ShaderEffect`s (DropletBevel, PrismRim, GlassRefraction, WallpaperTransition) only redraw
on property changes / while a wallpaper switch plays.

## Verification

- All node checks pass; `tools/audit-sweep-verify.mjs` 17/17; `audio-spectrum-check` refcount passes.
- SYS.CFG on the gated tree: opened by IPC (`cfg toggle`), `cfg open look` switched tab, `cfg find wallpaper` opened and
  filled search; no QML errors.
- Not verified live: the dot visualiser during actual playback (the session's player stayed paused; no fake MPRIS player was
  started on the user's session). Behaviour change by design: audio from apps without MPRIS no longer animates the dots.

## Open

- First SYS.CFG open now builds the window (~3,300 controls) on demand: a one-time open cost instead of 78 MB held always.
- Startup compile of `shell.qml` (~238 ms) and `ShellState` load (~230 ms) dominate start-up; not idle cost, not touched.
