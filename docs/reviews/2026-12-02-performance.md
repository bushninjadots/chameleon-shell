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
- Live play/pause check (2026-12-02, after the merge): a throwaway MPRIS player (`org.mpris.MediaPlayer2.chameleonqa`,
  Paused → Playing at 8 s → Paused at 18 s → gone at 26 s) against a copy of `main` with the live geometry
  (`dotVisualizer.top.dotEnabled`). The shell's `cava` child appeared within 2 s of Playing and was gone within 2 s of
  Paused and after the player left: the `Mpris.players.values.some(p => p.isPlaying)` binding re-evaluates on
  `isPlaying` changes. No QML errors.

### Behaviour note: audio without an MPRIS player

The bar dot visualiser now listens only while some MPRIS player reports **Playing**. Sound from programs that do not
publish an MPRIS player (most games, system sounds, some CLI players without an MPRIS bridge) no longer animates the dots.
Browsers, Spotify, mpv (with `mpv-mpris`), MPD (via `mpd-mpris`), etc. are unaffected. The spectrum visualiser modules
already worked this way (they show only while a player plays).

## Round 2 — gating audit after the merge (`main` @ cd6af0f, worktree `chameleon-perf`)

**Repeating timers** (`Timer { repeat: true }`, 30 found): all run only while their feature is in use — `users > 0`
refcounts (SystemStats, NetworkService, BrightnessService, UpdatesService, HerdrService, CaptureService), a visible
surface (CaptureToast, WallpaperSwitcher, PrivacyPanel, CalendarCard, ProfileFetch, HerdrDetailCard), a running state
(TimeService `ticking`, LyricsService / MprisService while playing, BentoSlab drag, WindowFocusOverlay floating-window
drag, WallpaperService indexing, RuntimeCustomizer auto-revert countdown) or a configured option (ChronoService
timezone, GeoBridge when its daemon runs). `Decoder` ticks only while a label is decoding. The four
`running: true` timers are one-shot startup arms. No change needed.

**FrameAnimation** (2): `DotVisualizer` (visible + audio/pointer motion), `DeskPet` (`framesRunning`). Gated.

**Canvas** (3): `SpectrumVis` (gated in round 1), `DotVisualizer` (repaints on spectrum, which is now silent unless a
player plays), `PetSenses` (exists only while the desk pet is on). Gated.

**ShaderEffect** (4): `DropletBevel`, `PrismRim` (layer effects, redraw on change), `GlassRefraction` (pointer-driven
uniforms), `WallpaperTransition` (exists only while a switch plays). No idle redraw.

**Idle re-check**: 0.07 % / 0.00 % CPU in two further 15 s windows; only `nmcli monitor` as a child.

**Usage profile** (Bento open/close ×2 + bar keyboard mode ×2, 22 s, `main` @ cd6af0f): Creating 21,874 events / 636 ms
(was 69,441 / 1,662 ms before the SYS.CFG lazy-load), Binding 1,064 ms (was 1,687 ms). p50 / p95 17.24 ms. This run had
5 frames > 33 ms (p99 100 ms): Bento builds its panel on every open (`DynamicBar` `bentoLoader`); left as is — keeping
Bento alive would hold its memory permanently, a trade-off for the owner (t54).

**Hidden overlays built at startup** (measured by removing them from a copy, idle RSS):

| Removed | RSS / anon | vs current |
|---|---|---|
| none (current `main`) | 372 / 246 MB | — |
| all 8 (Launcher, CommandDeck, PowerMenu, PrivacyPanel, SetupsPanel, WallpaperSwitcher, LensOverlay, LiveBarEditor) | 340 / 219 MB | −32 / −27 MB |
| Launcher only | 364 / 243 MB | ≈ −7 MB |
| WallpaperSwitcher only | 365 / 241 MB | ≈ −7 MB |
| CommandDeck only | 373 / 247 MB | ≈ 0 (within noise, ±5 MB) |

Not changed: lazy-creating these only saves memory until their first open (the launcher is opened early in a session),
and their open/close animations and IPC paths would need per-window care. Recorded as a candidate.

## Open

- First SYS.CFG open now builds the window (~3,300 controls) on demand: a one-time open cost instead of 78 MB held always.
- Startup compile of `shell.qml` (~238 ms) and `ShellState` load (~230 ms) dominate start-up; not idle cost, not touched.
