# Chameleon Shell — Full System Audit

**Date**: 2026-12-04  ·  **Tree**: `06e099e` (working tree has uncommitted changes)
**Scope**: whole project — QML shell, shared JS logic, presets, state, tooling.
**QML reviewed**: 348 files / 39,445 lines.
**Shared JS reviewed**: 60 modules / ~4,000 lines (excluding `integrations/zen/` and `tools/`).
**Lint findings**: 1,500 (Python linter; real signal).
**Deep findings**: 89 confirmed defects + 81 investigation targets, after de-duplication.
**Agents**: 29 (28 QML shards + 1 JS logic pass).
**qmllint**: ran (`/usr/lib/qt6/bin/qmllint`) but `qs.*` imports do not resolve outside Quickshell, so its ~6,800 type/import rows are false positives and were excluded. Type-level checking needs a `qmldir` or an `-I` build path.

---

## Verdict

The shell is structurally sound: folder boundaries are respected almost everywhere, there is no inline `sh -c`, no `JSON.parse(JSON.stringify(...))`, and 161 files already use `pragma ComponentBehavior: Bound`. The failures cluster in three places:

1. **State and service correctness** — a handful of high-confidence bugs silently discard user settings, leak refcounts, race concurrent operations, and mis-report results. These are the ones that make the shell feel unreliable.
2. **Idle cost** — several animations and pollers keep running while their window or tab is hidden, which contradicts the project's own "zero idle CPU" contract.
3. **Dead surface** — a significant amount of built UI is never mounted in `shell.qml` (Corner Reactor, cyber/relay bars, procedural wallpaper, dashboard, workspace peek). Worse, two shipped presets disable the top bar and expect a cyber/relay surface that is never created, leaving a preset with no bar at all.

One structural violation: `services/ShellState.qml` is 364 lines against the 350-line ceiling.

---

## Architecture compliance

| Rule | Result |
|---|---|
| `services/` ≤ 350 lines (Hypr ≤ 420) | **1 violation**: `services/ShellState.qml` 364 L |
| `components/` ≤ 250 lines | pass |
| `modules/` ≤ 350 (DynamicBar ≤ 720) | pass (`DynamicBar.qml` 717, `BarPopoutStage.qml` 350) |
| `lock/shell.qml` ≤ 280 | pass (272) |
| Zero `sh -c` / inline script strings | pass |
| Zero `JSON.parse(JSON.stringify(...))` | pass |
| Zero hardcoded hex outside tokens | only lock isolation (`lock/shell.qml`, `lock/UnlockWipe.qml`) and one scrim in `modules/lens/LensOverlay.qml:82-88` |
| Refcounted polling (`users > 0`) | **4 defects**: double increment (`IslandActivitySource`), own-`visible` gating (`UpdatesModule`), hidden-window light (`DropletBevel`), always-on scan (`WallpaperService` 2.2 s) |
| `pragma ComponentBehavior: Bound` | 161 files have it; ~25 delegate-bearing files do not (some legitimately have no outer capture) |

---

## P0 — correctness and data loss (fix first)

| # | Finding | File | Conf |
|---|---|---|---|
| 1 | Hypr active-border override is looked up as `col.active_border` but persisted as `col:active_border`; user border is overwritten with transparent every frame-active run (confirmed against `state/geometry.json` vs generated Lua) | `services/Hypr.qml:338` | 96 |
| 2 | Corner-dock modules compute `NaN` popup geometry because `CornerPod` has no `inset` | `modules/CornerDock.qml:32` | 84 |
| 3 | Capture refcount incremented twice at creation; the service stays demanded forever | `modules/bar/IslandActivitySource.qml:21` | 88 |
| 4 | Lens OCR/QR and Song ID run concurrently and overwrite each other's rows | `services/CaptureService.qml:173` | 85 |
| 5 | Wi-Fi per-row connect result reads a shared global error, so a superseded connect shows "ok" | `modules/connections/ConnWifiList.qml:85` | 84 |
| 6 | State validator throws `TypeError` on keys colliding with `Object.prototype` (`toString`, `valueOf`, …) instead of returning an error | `services/state/StateValidator.js:52` | 85 |
| 7 | Validator accepts non-object/non-array containers; a pasted string `notches` breaks `ShellState.topBarReservedHeight` | `services/state/StateValidator.js:65` | 72 |
| 8 | Wi-Fi list/sync use plain-object maps keyed by SSID, so `constructor`/`__proto__` SSIDs are dropped, corrupted, or never removed (attacker-controlled input) | `services/net/NetParse.js:93`, `modules/connections/NetListSync.js:12` | 80 |
| 9 | 20 MB image drops are base64-encoded synchronously on the GUI thread | `services/StashService.qml:40` | — |
| 10 | Multi-screen wallpaper shader job is nulled by the first screen that finishes, tearing down slower screens | `services/WallpaperService.qml:272` | 88 |
| 11 | Layout-state save failure is silent and the pending edit is dropped (notes handle this correctly) | `services/ControlCenterService.qml:198` | 82 |
| 12 | Toggle reset ↺ is under the toggle's own MouseArea, so pressing it flips the setting instead of resetting | `components/TacticalToggle.qml:184` | 88 |
| 13 | Two shipped presets set `bars.top.enabled:false` for cyber/relay styles, but no cyber/relay bar is hosted; the result is no bar at all | `modules/customizer/pen/PenShellCard.qml:22` | 88 |
| 14 | Corner Reactor is never instantiated; its enable toggle and IPC are dead | `modules/reactor/CornerReactor.qml:11` | 92 |

---

## P1 — efficiency and idle cost

| Finding | File |
|---|---|
| Hidden-window bevels keep the light service alive and animating | `components/DropletBevel.qml:25` |
| Popout panel animates `width`/`height`, re-laying out its whole body every frame | `modules/island/BarPopoutStage.qml:309` |
| `ChassisShape` rebuilds the same outline once per `ShapePath` per frame while radius animates | `components/ChassisShape.qml:21` |
| Wallpaper directory is re-scanned by a process every 2.2 s for the whole session | `services/WallpaperService.qml:98` |
| Herdr trace dataset is rebuilt on every tick even while the TRACE tab is hidden | `modules/herdr/HerdrTraceView.qml:15` |
| Dashboard reveal animates the wrapper's `height` (layout + clip rebuild per frame) | `modules/dashboard/DashboardOverlay.qml:42` |
| Spectrum smoothing allocates a new array every frame | `components/DotVisualizer.qml:109` |
| Herdr mark ring/halo keeps spinning inside a hidden drawer | `components/HerdrMark.qml:15` |
| Window focus frames animate `x/y/width/height`, rebuilding their shapes per frame | `modules/WindowFocusOverlay.qml:181` |
| Window switcher arrow-selection can leave the viewport (no `positionViewAtIndex`) | `modules/WindowSwitcher.qml:114` |
| `MultiEffect` source image is left visible, so the palm is rasterised twice | `modules/wallpaper/WallpaperCarousel.qml:182` |
| Reminder one-shot is restarted on every 1 s clock tick | `services/TimeService.qml:90` |

---

## P2 — dead surface and consistency (large)

Recurring pattern: a control writes state that no mounted surface consumes, or a component ships with no host. Confirmed examples:

- **Never hosted**: `CornerReactor`, `CyberBar`/`CrtOverlay`, `RelayBar`/`RelayDesk`, `ProceduralWallpaper`, `DashboardOverlay`, `WorkspacePeek`. `shell.qml` only mounts `DynamicBar` + panels.
- **Dead properties/signals**: `HudFrame.showFooter`/`footerText` (4 call sites), `BarPopoutStage.panelFill`/`currentHost`, `Module.shapeOverride`, `BarRulerOverlay.limitedLink`, `IslandPopup.pwTargetSsid`/`changed`, the four island bodies' `changed()`, `DashboardBoard.dragKey`, `SelectionBracket.from`/`to`, `Ui.launcherLensPending`, `WallhavenService.total`, `HerdrService.machines`/`fmtAge`, `BentoControlCenter.home`/`pageItem`, `UnlockWipe.launched`, `LiveBarEditor` aliases, `NightLightService.setTemperature`.
- **Options that can never take effect**: tab EVENT extension, notch-bay modules on non-notch bars, FUSED/TABS on frameless bars, Home vs LOOK visualiser switches disagreeing, inspector corner chips never highlighting.
- **Untrusted text**: notification summaries/bodies and Wi-Fi SSIDs/Bluetooth names render with `Text.AutoText`.

---

## Lint findings (Python linter, 1,500)

| Rule | Count | Meaning / mitigation |
|---|---:|---|
| ORD-1 | 548 | Declaration-order style; mechanical, low risk. Fix opportunistically. |
| BND-1 | 443 | `property var` without a type. Type the hot ones (`int`, `string`, `real`, `var` only for models). |
| STY-1 | 182 | Missing top-level `id: root`; add for qualified lookup. |
| STY-3 | 128 | Dot-notation group properties (`anchors.x` → `anchors {}`). |
| PRF-3 | 71 | `clip: true` disables batching; keep only where clipping is required. |
| PRF-1 | 60 | Transparent `Rectangle` still creates geometry; use `Item` or `visible`. |
| BND-2 | 42 | Imperative `=` destroys a binding; audit each site, use `Qt.binding()` only where re-binding. |
| SIG-1 | 14 | `Connections` without an explicit `target`. |
| IMG-1 | 3 | `Image` without `sourceSize`; decodes full-res into GPU memory. |
| LAY-2 / LAY-3 / PRF-2 / STA-2 / BND-5 / PRF-6 | 9 | Layout/anchoring/opacity/state/`list<>`/`layer.enabled` nits. |

**qmllint-only real items** (type resolution unreliable, but these look genuine): `width`/`height` on layout-managed items (13), `id` shadows a member (~8), `property-override` on `PetBody.scale` and `ControlsCard.state` (2), expression statements with no effect (`DynamicBar.qml:544`, `CyberBarContent.qml:82`).

---

## Remediation plan

**Wave 1 — stop silent data loss (1–2 h)**
1. Fix the Hypr border key (`general:col:active_border`).
2. Handle `StateValidator` prototype keys and validate container shapes.
3. Make `ControlCenterService` restore the dirty flag on `onSaveFailed`.
4. Give `ShellState.qml` its 14 lines back (move one helper into `StateHelpers.js`) to restore the ceiling.

**Wave 2 — refcounts, races, and resource lifetimes (half day)**
5. `IslandActivitySource` single-increment.
6. `DropletBevel` / `HerdrMark` / `UpdatesModule` gate on effective window visibility.
7. `CaptureService` mutually exclusive Lens/Song ID; `NetworkService` generation token; `WallhavenService` per-request Process.
8. `WallpaperService` per-screen shader completion + gate the 2.2 s scan on picker visibility.

**Wave 3 — correctness of controls (half day)**
9. `TacticalToggle` reset hit area; `ParametricSlider` reset overlap.
10. Corner dock `inset` (or tolerant `hostInfo`).
11. Inspector bottom-bar `mode`; corner chip matching; OverviewStage swap.
12. `Text.PlainText` for notifications, SSIDs, BT names.

**Wave 4 — performance (half day)**
13. Replace width/height animations in `BarPopoutStage`, `DashboardOverlay`, `WindowFocusOverlay`.
14. Memoise `AdaptiveContainer.pathFor`; hide `MultiEffect` source; preallocate the spectrum array.

**Wave 5 — decide the dead surface**
15. Either mount reactor/cyber/relay/procedural/dashboard/peek in `shell.qml`, or remove the controls and preset keys that promise them. The shipped `neon-noir` and `overcast-relay` presets currently produce no bar.

**Validation after each wave**
```bash
quickshell -p ~/.config/quickshell/chameleon
python3 ~/.agents/skills/qt-qml-review/references/lint-scripts/qt_qml_lint.py --summary --qmllint <changed files>
node tools/<matching>-check.mjs        # state, net, stats, motion, frames, ...
bash tools/smoke.sh
```
`tools/` already contains ~50 focused check scripts; each wave should run the ones matching the touched subsystem.

---

## Investigation targets (top 10)

The full list of 81 is in the appendix. These ten are the ones most likely to bite a normal session.



#### [I-001] IPC bar actions ignore bottom bars and inactive bars
- **File**: `shell.qml:196`
- **Category**: A7. Logic & Wiring
- **Confidence**: 68/100
- **Finding**: `focusedBar()` searches only `bars.instances` (the top-bar Variants, `id: bars` at line 32), never checks `activeBar`, and the bottom-bar Variants (lines 41-49) has no id, so it is unreachable. Every bar IPC entry point (`barKeys`, `connections`, `mixer`, `bento`) therefore drives the top bar even when that bar is disabled/hidden and a bottom bar is the live one; Bento then opens in the hidden top-bar window.
- **Unverified because**: Depends on a user layout with the top bar disabled (`cfg.enabled === false`) and Bento hosted on the bottom bar; whether IPC is intentionally limited to top bars is not stated anywhere.
- **How to verify**: Disable the top bar and put the Bento module on a bottom bar, then call `chameleon bento home` and check whether a panel appears; also check as a script against `focusedBar()` with only the bottom bar active.

#### [I-002] Privacy panel swallows backend failures and stays on "READING SENSORS…"
- **File**: `modules/PrivacyPanel.qml:68`
- **Category**: A7. Logic & Wiring
- **Confidence**: 75/100
- **Finding**: `stater` has no `onExited`/error handling and its collector does `try { root.st = JSON.parse(text) } catch (e) {}`. If `~/.config/waybar/scripts/privacy-backend.py` is missing or exits non-zero, `st` stays `null` forever, so the panel renders only the "READING SENSORS…" label with no rows and no diagnosis, while the 3 s timer keeps re-polling silently. `SetupsPanel` shows the intended pattern (it surfaces an error string on a failed list call).
- **Unverified because**: The failure frequency of the external backend (and whether it can exit non-zero with valid JSON) is outside the root.
- **How to verify**: Temporarily rename the backend script, open the panel with Super+O, and confirm it is stuck on "READING SENSORS…" with no error; then add an `onExited` error state mirroring `SetupsPanel`.

#### [I-003] First ready screen commits the shared wallpaper swap
- **File**: `modules/WallpaperTransition.qml:33`
- **Category**: Logic & Wiring
- **Confidence**: 64/100
- **Finding**: Each screen's transition layer calls `WallpaperService.commitShader()` as soon as *its own* from/to images are `Image.Ready`, but `commitShader` is a single global one-shot (`shaderJob.committed`). With multiple screens, the first output to finish decoding triggers awww's instant swap on every output, so a slower output can show the new wallpaper before its overlay has the old picture, then pop the old image in and replay the effect.
- **Unverified because**: Whether the glitch is visible depends on decode timing and on all `Variants` layers being created in the same frame; the service comment ("every screen's layer calls this once it shows the old picture") implies an all-ready coordination that is not implemented.
- **How to verify**: On two monitors with differently sized wallpapers, trigger PIXELS/DISSOLVE and watch the slower monitor; if it flashes the new wallpaper before the effect, gate the commit on a per-output ready count in `WallpaperService`.

#### [I-004] Music event-peek is wired to a model list-change signal, so play/pause never triggers it
- **File**: `modules/bar/ExpanderModule.qml:175`
- **Category**: Logic & Wiring
- **Confidence**: 66/100
- **Finding**: `Connections { target: Mpris.players; function onValuesChanged() { exp.triggerEventPeek("music") } }` listens to `UntypedObjectModel.valuesChanged`. That property is a `QObjectList` whose notify fires when the model's contents change (the model only exposes `objectInsertedPre/Post` and `objectRemovedPre/Post`); a player's own `isPlaying`/track changes do not modify the list, so `peekOnEvents: ["music"]` appears to be dead for the normal case of a player starting/stopping playback. The same wiring exists at `modules/DynamicBar.qml:243` and `modules/bar/NotchMotionHost.qml:98`, so three "music" event peeks share it.
- **Unverified because**: Quickshell's `model.hpp` implementation is not in the repo; the qmltypes only prove the notify property and the insert/remove signals, not whether the C++ side also re-emits `valuesChanged` for member property changes. It is also possible the feature is exercised only by player add/remove on purpose.
- **How to verify**: With a player mounted, press play/pause (no player add/remove) and watch whether the expander/notch music peek fires and whether the console-side counter advances; or read `UntypedObjectModel::update()` in the installed Quickshell source. If it does not fire, bind to the existing `MprisService.playingChanged` (or `MprisService.players` element `isPlayingChanged`) instead, in all three files.

#### [I-005] Updates refcount follows the module's own `visible`, not effective visibility
- **File**: `modules/bar/UpdatesModule.qml:26`
- **Category**: Logic & Wiring
- **Confidence**: 70/100
- **Finding**: `UsersDemand { service: UpdatesService; active: root.visible }` tracks only the module item's own `visible` property. A bar module is hidden by its slot (`BarModuleSlot.qml:37` sets `visible: !overflowHidden && ...`) or by the bar window when the bar is not active, and none of those changes touch this module's `visible`; `UpdatesService.users` therefore stays > 0 and the 30-minute timer / first-user refresh keeps running while the module sits in the `+N` overflow badge or behind a hidden bar. That contradicts this file's own contract ("Checks run only while this module is shown").
- **Unverified because**: whether an overflowed slot stays instantiated (it is "still measured") and how often `overflowHidden`/inactive-bar states occur at runtime.
- **How to verify**: push `updates` into the section's `+N` badge (SideFit) or hide the bar, then watch `UpdatesService.users` and the `check-updates.sh` process over 30 minutes.

#### [I-006] Notch direct manipulation is capped at six notch items, silently
- **File**: `modules/editor/EditPerimeterOverlay.qml:236`
- **Category**: A7. Logic & Wiring
- **Confidence**: 68/100
- **Finding**: the notch layer is a fixed `Repeater { model: 6 }`, and `PDrag.buildEditMaskRects` stops collecting after six items (`i < list.length && grips.length < 6`, `modules/editor/PerimeterDrag.js:361`), which also feeds the 36-slot `EditMaskPool` mask. Any 7th+ notch — easily produced with `NotchToolbar`'s duplicate or `addNotchToBar`'s five positions per bar plus a second bar — gets no grip, no resize handles and no mask area, so it cannot be selected or edited by direct manipulation (selection only comes from these grips, plus the one-shot selection right after creation).
- **Unverified because**: whether more than six notches across all four rails is a supported configuration or an accepted hard cap; `Ui.barRects` iteration order (top bar first) decides which six win.
- **How to verify**: add five notches to the top bar and two to the bottom, enter edit mode, and compare `Ui.notchItems.length` with the six delegates in `notchRepeater`; try to grab the bottom-bar notches.

#### [I-007] Full trace dataset is rebuilt every tick even while the TRACE tab is hidden
- **File**: `modules/herdr/HerdrTraceView.qml:15`
- **Category**: A6. Performance & Code Quality
- **Confidence**: 64/100
- **Finding**: `td` calls `HerdrService.traceData(windowSec, historyRevision)` — i.e. `HerdrHistory.buildTrace` over the retained history and every agent's spans — and re-evaluates on each `historyRevision` increment, which happens every HerdrService tick. `HerdrWorkspacesView` and `HerdrTraceView` are both children of a `StackLayout`, so the trace bindings stay live (and `buildTrace` runs) while the WORKSPACES tab is the one being shown; the data is only consumed when the TRACE tab is current.
- **Unverified because**: the real cost depends on the number of spans in the 24 h history at runtime, and the StackLayout instantiation lives in `modules/HerdrDrawer.qml:169-181`, outside this shard.
- **How to verify**: profile the drawer while resting on the WORKSPACES tab, or gate `td`/`lanes` on the trace view being the active tab and compare CPU samples.

#### [I-008] Aborting and restarting the Wi-Fi Process lets the old run clobber the new request
- **File**: `services/NetworkService.qml:77`
- **Category**: Logic & Wiring
- **Confidence**: 70/100
- **Finding**: `connect()` and `disconnectWifi()` kill a running `wifiConnectProc` by setting `running = false`, then set `_pendingPassword`, `stdinEnabled`, `command` and `running = true` on the same object. The killed run still emits `onExited` (248), whose handler unconditionally clears `connectingSsid` and `_pendingPassword` and may set `lastError` from the killed process's non-zero code. Those values now belong to the new run: the password can be cleared before the new `onStarted` (247) writes it, and a spurious error can be reported.
- **Unverified because**: whether Quickshell emits `exited` for a process terminated by setting `running = false`, and whether that signal can arrive after the replacement run has started, cannot be confirmed from the source.
- **How to verify**: while a password-protected AP is connecting, trigger a second connect/disconnect; check that the second AP actually receives its secret, that `connectingSsid` survives, and that no stale "Failed to connect" error appears. A per-request Process or a generation counter on the handler would remove the coupling.

#### [I-009] Successful Lens text reads can be reported as crop failures
- **File**: `services/LensService.qml:93`
- **Category**: Logic & Wiring
- **Confidence**: 72/100
- **Finding**: `textProc.onExited` reports "LENS CROP FAILED" whenever `got` is false, with no check of the exit code and no ordering guarantee that the collector has delivered stdout first. The `captureProc` directly above documents that `exited` can arrive before `StdioCollector.onStreamFinished` ("the exit signal can arrive before the collector delivers the path"), which is exactly the situation in which `got` is still false at exit time; the collector then delivers the path and opens the launcher, so the user sees a failure toast alongside a successful read.
- **Unverified because**: the actual ordering of `Process.onExited` and `StdioCollector` delivery is runtime behaviour.
- **How to verify**: run TEXT on a valid region repeatedly and look for an error toast next to the launcher opening; or timestamp both handlers. Make the failure branch key off `code !== 0` (and/or wait for the collector), mirroring `captureProc`.

#### [I-010] Abort-and-restart of a running `Process` can deliver the previous run's stdout
- **File**: `services/WallhavenService.qml:48`
- **Category**: A7 Logic & Wiring
- **Confidence**: 68/100
- **Finding**: `fetch()` sets `searchProc.running = false` and immediately reuses the same `Process` (same `StdioCollector`) for the next page. If the terminated run's stream finishes after the new run starts, its (partial) output is parsed by `onStreamFinished`, which clears `loading` and can overwrite `page`/`items`/`error` for the new request. The same abort/restart pattern is used in `saveApiKey()`/`clearApiKey()` (94-113) and could clear `_pendingKey` at the wrong time.
- **Unverified because**: Quickshell's `Process`/`StdioCollector` behaviour when `running` is toggled false→true in one call (whether the old stream flush is delivered, dropped, or delivered before the new `onStarted`) is not visible in QML.
- **How to verify**: Log `onStarted`/`onStreamFinished` with a sequence counter and toggle sorting/query twice in quick succession against a slow network; or test `saveApiKey` twice rapidly and check the stored key.

---

## Appendix — remaining investigation targets


| File | Finding | Conf |
|---|---|---|
| `components/Decoder.qml:32` | Decode timing ignores the themed animation speed | 68 |
| `components/DotVisualizer.qml:109` | Per-frame allocation in the spectrum smoothing loop | 66 |
| `components/ParametricSlider.qml:171` | Slider reset arrow's hit area is overlapped by the value-drag area | 75 |
| `components/HudFrame.qml:52` | HUD scrim ignores a bar/global fill of "none" | 76 |
| `components/HudFrame.qml:84` | panelOpacity floor makes the opacity setting a no-op and its fallback unreachable | 66 |
| `components/HerdrMark.qml:15` | HerdrMark never stops its ring/halo animation when its window is hidden | 65 |
| `modules/CaptureToast.qml:152` | Screenshot toast's "COPY" action copies the path, not the image | 66 |
| `lock/LockAuth.qml:25` | `PamContext.start()` failure leaves the lock stuck on "VERIFYING…" | 63 |
| `modules/LiveBarEditor.qml:185` | Unreferenced editor aliases widen the public surface | 63 |
| `modules/SideRailBar.qml:292` | Rail islands can grow wider than the panel surface and get clipped | 68 |
| `modules/SideRailBar.qml:68` | Rail Bento host omits `bentoOpener`, so focus is not returned after a keyboard-opened Bento | 65 |
| `modules/WindowFocusOverlay.qml:181` | Frame geometry animates width/height per window | 70 |
| `modules/bar/ExpanderStrip.qml:95` | Repeater delegate reaches outer ids without `pragma ComponentBehavior: Bound`, unlike its sibling | 62 |
| `modules/bar/OverflowBadge.qml:55` | Overflow sheet vanishing skips shelf-focus release | 70 |
| `modules/bar/OverflowBadge.qml:216` | Modules behind +N lose their per-module accent | 72 |
| `modules/bar/Module.qml:13` | `Module.shapeOverride` is written but never read | 65 |
| `modules/bento/BentoHome.qml:6` | `BentoHome` is an unused stub with a latent null dereference | 68 |
| `modules/bento/BentoBay.qml:238` | Card `Loader` has no error path, so a failed card silently collapses | 70 |
| `modules/bento/cards/ControlsCard.qml:14` | `glassTile` calls `Repeater.itemAt(-1)` whenever GLASS is not pinned | 66 |
| `modules/bento/BentoSeam.qml:46` | Seam's double-bevel predicate uses the bar height, not the chassis body height | 62 |
| `modules/bento/cards/TelemetryCard.qml:140` | CORES bar row can overflow a narrow card | 68 |
| `modules/bento/cards/WorkspacesCard.qml:145` | Workspace tile's "+N" badge overflows the tile | 72 |
| `modules/bento/cards/TelemetryCard.qml:30` | Telemetry fault line can never show a network error | 64 |
| `modules/bento/cards/MediaCard.qml:17` | MediaCard exposes a `busy` state nobody reads | 62 |
| `modules/customizer/SettingsPanel.qml:97` | Focus grab on panel open is attached to a property that never changes | 64 |
| `modules/customizer/ModuleListCard.qml:318` | "Stashed" module strip offers modules already living inside an expander | 75 |
| `modules/cyber/CyberBarContent.qml:267` | Telemetry deck reveals its footer first and slides downward | 65 |
| `modules/dashboard/DashboardOverlay.qml:25` | Advertised dashboard shortcuts need a mouse click first | 70 |
| `modules/cyber/CyberPwr.qml:48` | Low battery is signalled in the nominal (healthy) accent | 64 |
| `modules/dashboard/DashboardOverlay.qml:8` | DashboardOverlay is not mounted anywhere | 66 |
| `modules/editor/EditPerimeterOverlay.qml:225` | Cancel commits a body/grip notch drag but reverts a handle drag | 68 |
| `modules/editor/EditPerimeterOverlay.qml:34` | Mask rectangles are rebuilt on every pointer move during a notch drag, while the mask is null | 62 |
| `modules/herdr/HerdrDetailCard.qml:131` | Detail card hover selection is never released | 68 |
| `modules/editor/ExpanderInspectorTab.qml:91` | Expander membership chips for expanders are clickable but inert | 64 |
| `modules/herdr/HerdrTraceView.qml:202` | Shared dwell state cancels the hover dwell when moving between lanes of the same space | 62 |
| `modules/island/IslandPopup.qml:58` | `IslandPopup` exposes `pwTargetSsid`/`changed` that nothing emits or reads | 68 |
| `modules/launcher/LauncherWindow.qml:332` | Clipboard delete steals keyboard focus and does not give it back | 72 |
| `modules/launcher/LauncherLensPreview.qml:30` | Lens preview image has no load-failure handling | 64 |
| `modules/lens/LensOverlay.qml:25` | Lens overlay advertises Esc/C/E/T keys but opens with on-demand keyboard focus | 76 |
| `modules/lens/LensOverlay.qml:45` | Click-to-pick a window uses a mouse position that is never set on press | 72 |
| `modules/notif/NotifToasts.qml:12` | The last toast disappears without the leave animation the file implements | 75 |
| `modules/notif/NotifToasts.qml:119` | Hover pausing fails over the toast's action buttons | 66 |
| `modules/overview/WorkspacePeek.qml:9` | `WorkspacePeek` has no host — the workspace hover peek never appears | 70 |
| `modules/overview/OverviewThumb.qml:16` | `OverviewThumb.selected` is computed but never read | 66 |
| `modules/overview/SelectionBracket.qml:17` | Selection-bracket springs stiffen the trailing edge, opposite to the documented stretch | 70 |
| `modules/overview/OverviewStage.qml:32` | `OverviewStage.show()` resets `swap` mid-animation, snapping the outgoing mini to full opacity | 72 |
| `modules/relay/RelayBarContent.qml:81` | Network card only holds rate demand; its Bluetooth row is stale while open | 70 |
| `modules/relay/RelayCardBody.qml:38` | Reloading Component blocks reach outer ids without `ComponentBehavior: Bound` | 70 |
| `modules/reactor/ReactorMain.qml:135` | Transport buttons are never disabled when the player lacks the capability | 65 |
| `modules/relay/RelayBanks.qml:151` | Tag rows under the meter banks can overlap the centre badge on narrower bars | 62 |
| `modules/relay/RelayRd.qml:28` | Hover and focus disagree over the holo card | 72 |
| `modules/wallpaper/StudioCard.qml:34` | Wallpaper thumbnail has no load-failure handling | 64 |
| `modules/relay/RelaySlider.qml:12` | RelaySlider forces parent width instead of offering implicitWidth | 62 |
| `modules/wallpaper/WallpaperFilmstrip.qml:49` | ListView highlight-range settings are inert under NoHighlightRange | 70 |
| `services/AppCatalog.qml:41` | AppCatalog exposes two helpers nothing calls | 65 |
| `modules/wallpaper/WallpaperCarouselCard.qml:38` | Remote thumbnail failures deliberately skipped, leaving a blank card | 62 |
| `services/DeckService.qml:90` | A second help request is dropped while one is loading | 70 |
| `services/ControlCenterService.qml:257` | Late layout load can overwrite edits made before the file finished loading | 65 |
| `services/HerdrService.qml:323` | Herdr/Deck state writes assume the state directory already exists | 62 |
| `services/LensService.qml:28` | Crop scaling and hit-testing can come from a different monitor than the capture | 66 |
| `services/ShellState.qml:237` | Adding an expander can duplicate the tray module | 66 |
| `services/NightLightService.qml:16` | Night-light warmth setter is never called | 62 |
| `services/WallhavenService.qml:172` | Search has no `onExited` fallback, so `loading` can stay true forever | 62 |
| `services/WallpaperService.qml:98` | Wallpaper directory is re-scanned by a process every 2.2 s for the whole session | 72 |
| `services/TimeService.qml:90` | Reminder one-shot is restarted on every clock tick | 62 |
| `services/hypr/WindowQuery.qml:32` | Empty or failed hypr query wipes window and clients state | 72 |
| `services/state/StateParser.qml:11` | StateParser accepts a top-level JSON array as whole state | 70 |
| `services/state/StateParser.qml:22` | Backup copy result ignored while the notification asserts it exists | 62 |
| `services/net/NetParse.js:73` | `ssid()` leaves nmcli terse escapes in the active SSID | 70 |
| `services/herdr/HerdrParse.js:69` | `HerdrParse.layout` dereferences null tab/terminal entries | 62 |
| `services/phone/PhoneSendLogic.js:18` | `buildCommand` omits the `--timeout` argument its contract test expects | 60 |

---

## Full confirmed findings

#### [D-001] Bevel holds the light from hidden windows
- **File**: `components/DropletBevel.qml:25`
- **Category**: A6. Performance & Code Quality
- **Confidence**: 88/100
- **Finding**: `drawing` tests only the item's own `visible`, not the enclosing window's visibility, so a bevel inside a hidden PanelWindow stays "drawing" and `_hold()` keeps `Light.users` above zero indefinitely. The sibling implementations all guard on the window: `PrismRim.qml:30`, `SpectrumVis.qml:42`, `HerdrReticle.qml:17`, `RelayBarContent.qml:20`. `Light.users > 0` makes `Light.wanted` true, which increments `Hypr.windowUsers` and keeps the window-query `WindowQuery` alive (`services/Light.qml:61-66`, `services/Hypr.qml:384-391`), and lets the light's `Behavior on _pos` animate — the "zero idle cost / resting bevel adds no frames" promise in the file header is broken.
- **Trace**: AdaptiveContainer's only bevel Loader (lines 148-159) is active from `prismBevel`; `DynamicBar.qml:547` sets `prismBevel: win.prismRimOn` (not gated on `activeBar`) while the window itself is hidden by `visible: ShellState.barGeometryReady && activeBar` (`DynamicBar.qml:327`), leaving the Item visible inside an invisible window.
- **Mitigation**: Add the enclosing Window's visible flag to the `drawing` condition so `_hold` releases `Light.users` whenever the surface is not on screen, matching PrismRim, and keep the release path in `onDrawingChanged`/`Component.onDestruction`.

#### [D-002] Same outline rebuilt once per ShapePath, per frame
- **File**: `components/ChassisShape.qml:21`
- **Category**: A6. Performance & Code Quality
- **Confidence**: 80/100
- **Finding**: Every ShapePath computes its own `PathSvg.path` by calling `box.pathFor(inset)`. `pathFor` allocates a merged options object and runs the full polygon builder (four notch normalisations, fillet generation, string concatenation), and five paths use the identical `borderSize / 2` inset (lines 21, 27, 37, 44, 54). While AdaptiveContainer animates corner radius/chamfer (Behaviors at lines 206-208) or a notch changes, all of these bindings re-run on every frame, multiplied by every container instance (each bar island, drawer, HUD card, popout).
- **Trace**: `AdaptiveContainer.pathFor(inset)` → `Geometry.path(w, h, opts)` (Geometry.js:60) calls `normalizeNotches` four times and rebuilds the whole point list/string; `shapeOpts` is a new object literal each evaluation; the bevel/bridge path adds a further `G.bevelBridgePath` build.
- **Mitigation**: Derive the few distinct inset outlines once as readonly properties on the container (or memoise `pathFor` by inset) and have ChassisShape read those instead of recomputing the same geometry per ShapePath.

#### [D-003] `follow` is dead and its dependency cannot work
- **File**: `components/GlassRefraction.qml:77`
- **Category**: A7. Logic & Wiring
- **Confidence**: 85/100
- **Finding**: The public `follow` property (line 18) is never assigned anywhere under the root; its only reference is the `void root.follow` inside the `itemPos` binding. That forces a dependency on the property *value* only, so even if a consumer assigned an item, `itemPos` would not update when that item moves or resizes — the documented/intended "follow" behaviour never happens, and today the property is pure dead surface.
- **Trace**: Grepped all `*.qml` under the root for `follow` — only `GlassRefraction.qml:18` and `:77` reference it (other hits are Hyprland `follow_focus`/comments). The sole instantiation, `AdaptiveContainer.qml:107-110`, passes target, screen, sourceMode, windowOrigin, radius, chamfer and strength, never follow.
- **Mitigation**: Either delete `follow` and the `void` reference, or make the binding actually read the followed item's position/size/mapped origin so a consumer gains tracking, and use it from AdaptiveContainer if that is the intent.

#### [D-004] `snapTo()` is never called and skips selection sync
- **File**: `components/FilmstripWheel.qml:55`
- **Category**: A7. Logic & Wiring
- **Confidence**: 85/100
- **Finding**: `snapTo(index)` is declared but not called anywhere under the root; the only consumer, `modules/wallpaper/WallpaperFilmstrip.qml:148`, uses `finish()`, `bend`, `startX`, `pitch`, `scrolling` and `moving`. It is also inconsistent with the rest of the component: it writes `view.contentX` directly without updating the ListView's `currentIndex`, so had it been used the selection card (`WallpaperFilmstrip.qml:152-155`) would stay on the previous item while the strip jumps.
- **Trace**: Grepped `snapTo(` across all `*.qml` — no call sites; `glideTo` is used by `onCurrentIndexChanged`/`finish`, `cancel` by `onVisibleChanged`, `scroll`/`step` by the WheelHandler.
- **Mitigation**: Remove it, or route it through the same guarded current-index update and clear `gliding`/`_vel`/`_wheelMode` so position and selection cannot diverge.

#### [D-005] HudFrame never renders the footer hint line its callers pass
- **File**: `components/HudFrame.qml:54`
- **Category**: Logic & Wiring
- **Confidence**: 90/100
- **Finding**: `footerH` is hard-coded to `0` and `footerText` is never read anywhere in the component, so the footer band, its label and the `showFooter` flag are inert. Four panels still set `showFooter: true` together with a keyboard-hint string, so those hints are silently dropped.
- **Trace**: Read all 142 lines: `showFooter`/`footerText` appear only as declarations (41-43) and in the comment at 54; neither is referenced by any binding or child. `bodySlot.height` (139) subtracts `footerH`, so no space is reserved either. Grep for the hint strings finds them only as `footerText:` values — `modules/SetupsPanel.qml:82-83` ("↑↓ / JK NAV · ⏎ LAUNCH · ESC"), `modules/PrivacyPanel.qml:111-112`, `modules/PowerMenu.qml:131-132` ("←→ / HJKL NAV · ⏎ EXEC · ESC"), `modules/launcher/LauncherWindow.qml:47-50` ("ITEMS · ENTER COPY · DEL REMOVE · ESC") — and nowhere are those strings drawn.
- **Mitigation**: Either implement the footer for real (derive a non-zero `footerH` when `footerText` is non-empty, draw a hairline plus a muted text line below `bodySlot`) or remove `showFooter`/`footerText` and the four call sites, so panels stop promising hints they never show.

#### [D-006] Toggle reset arrow is buried under the toggle's own MouseArea and flips the setting instead of resetting
- **File**: `components/TacticalToggle.qml:184`
- **Category**: Logic & Wiring
- **Confidence**: 88/100
- **Finding**: The ↺ erase control (`Text resetText` at 87 with its `MouseArea` at 97-104, inside the `Item` at 62) is declared before the component-wide `MouseArea` at 184 that fills the toggle. Later siblings stack above earlier ones for input, so the outer area consumes every press: `root.resetNow()` is unreachable and pressing the arrow runs `activate()`, i.e. it toggles the very value the user asked to reset. The child MouseArea still advertises `Accessible.role: Button` / "Reset <label>" at 101-102, so assistive tech exposes a button that cannot act.
- **Trace**: Child order root → `Item`(62){Row{`Text`(87)+`MouseArea`(97)}} → `MouseArea`(184, `anchors.fill: parent`); no `z` is set on any of them. `showReset` (26) only becomes true after `emitToggled()` records the state path via `Touched.begin/end` (28-33, `services/settings/Touched.js:10-12`), which happens for the `settingsRow: true` rows that write ShellState in `onToggled` — e.g. `modules/customizer/DecalsFxCard.qml:44` (`ShellState.set("hud","pet.enabled", …)`), and the `settingsRow: true` toggles in `BarDecalsTab.qml:172,180`, `ThemeTab.qml:18,91`, `BarMotionCard.qml:92`.
- **Mitigation**: Give the reset target priority over the toggle surface (positive `z`, or move the full-size press area behind it and clamp its hit rect so it excludes the glyph), or move the reset affordance outside the toggle's own hit area entirely.

#### [D-007] CornerPod never defines `inset`, so corner-module popups anchor at NaN
- **File**: `modules/CornerDock.qml:32`
- **Category**: Logic & Wiring
- **Confidence**: 84/100
- **Finding**: `CornerPod` is the `barWin` for corner modules and implements most of the bar surface contract (`barId`, `shape`, `attach`, `barH`, `rawInset`, `isBottom`, `isRight`, `vertical`, `bezelMerged`), but it never defines `inset`. `Module.hostInfo()` reads `b.inset` unconditionally (`modules/bar/Module.qml:38`, and again in the returned `inset` field), so for any module hosted in a corner it computes `edgeGap = undefined` → `T = NaN`, `x1 = undefined`, `x2 = NaN`. `IslandPopupHost` explicitly supports corner docks (its header comment and `useStage === false` path open an isolated `IslandPopup`), and `IslandPopup`'s anchor for bottom corners is `Math.round(host.T - implicitHeight)` (`modules/island/IslandPopup.qml:75`, reached because `bar.isCorner && !host.bottom` is false for `bl`/`br`). A popup-capable module (clock/net/volume/player) dropped into `bl`/`br` via `EditPerimeterOverlay`'s corner zones therefore opens its popup at y = NaN (also `Theme.barPopoutFill(bar, host.T, …)` receives NaN and can yield a NaN gradient stop when the bezel is merged). `hostInfo()` returns a truthy object, so `IslandPopup`'s fallback geometry is not used.
- **Trace**: `modules/bar/BarModuleSlot.qml` `onLoaded` sets `item.bar = slot.barWin` (the pod) and `section: pod.cornerId`; `Module.hostInfo()` reads `b.inset` in `edgeGap`; `grep -n "inset" modules/CornerDock.qml` shows only `inset:` keys inside `cornerPath()` option literals, never a property; no `name: "inset"` exists in Quickshell's Wayland qmltypes, so the read resolves to `undefined`; `modules/island/IslandPopupHost.qml:6,44-71` routes corner-hosted modules to `IslandPopup`; `modules/island/IslandPopup.qml:74-75` selects the NaN branch for bottom corners; `modules/editor/EditPerimeterOverlay.qml:101-140` accepts any dragged module into `tl/tr/bl/br`.
- **Mitigation**: Give `CornerPod` the bar-surface metrics its modules consume — at minimum an `inset` (the pod's own gap from the screen/frame edge, or 0 when it hugs the corner) - or make `Module.hostInfo()` tolerant (`Number(b.inset) || 0`, `Number(b.barH) || 32`) so a host that omits a metric yields usable geometry. Also give the bottom-corner popup an anchor based on the pod's top edge (mirroring the top-corner branch) instead of `host.T`.

#### [D-008] `BentoControlCenter.home` and `pageItem()` are never read
- **File**: `modules/BentoControlCenter.qml:107`
- **Category**: Logic & Wiring
- **Confidence**: 86/100
- **Finding**: `readonly property var home` performs six `slab.findCardControl(...)` lookups at panel construction (eager binding evaluation) and is only returned by `pageItem(n)` at line 148; nothing in the tree calls `panel.pageItem()` or reads `panel.home`. `BentoSlab.pageItem()` / `BentoBay.pageItem()` are separate implementations used internally, so the panel-level accessor is an orphan: it costs work on every Bento build and cannot be reached by any UI path.
- **Trace**: `grep -rn "pageItem\|panel\.home" --include=*.qml --include=*.mjs --include=*.js .` yields only `BentoControlCenter.qml:148` (definition), `BentoSlab.qml:69-71` and `BentoBay.qml:97-98,293` (their own functions); the `panel.*` accessor list collected from `modules/bento/**` contains `home`/`pageItem` nowhere. `docs/reviews/2026-12-02-dead-code.md` lists other BentoControlCenter members as flagged, not these.
- **Mitigation**: Remove `home` and `pageItem` (or make `focusView`/`back` actually use them). If they are meant to stay as an external/QA hook, mark them as such next to the existing QA hooks so the next dead-code sweep does not re-flag or silently drift.

#### [D-009] `UnlockWipe.launched` is written but never read
- **File**: `lock/UnlockWipe.qml:24`
- **Category**: Logic & Wiring
- **Confidence**: 92/100
- **Finding**: `property bool launched` is set to `true` in `delay.onTriggered` (line 39) and back to `false` in the `onActiveChanged` reset (line 33), but no expression or handler ever reads it. The stagger is driven entirely by the `delay`/`slide` animations, so the flag is dead state that suggests a missing reset/gate (for example, it would be the natural guard for `slide.restart()` or for skipping a re-triggered wipe).
- **Trace**: `grep -rn "launched" --include=*.qml .` returns only `UnlockWipe.qml:24,33,39`; `UnlockWipe` itself is instantiated only in `lock/shell.qml:270`, which does not bind or read `launched`.
- **Mitigation**: Delete the flag, or put it to its evident purpose — gate the delayed `slide.restart()` and the reset in the `active` handler on it — so the file carries no misleading state.

#### [D-010] SPLIT ALL / MERGE ALL cannot touch rail modules
- **File**: `modules/LiveBarEditor.qml:162`
- **Category**: Logic & Wiring
- **Confidence**: 85/100
- **Finding**: The dock's SPLIT ALL and MERGE ALL chips call `ShellState.splitAllModules(root.barId, …)`, but that function iterates the hardcoded horizontal sections `left/center/right`. Left/right rails store modules under `top/center/bottom`, so on a rail MERGE ALL changes nothing (it only re-saves an identical layout) and SPLIT ALL never sets or clears a per-module split flag, although both chips are always shown.
- **Trace**: `LiveBarEditor.barId` comes from `Ui.selected.barId`, which `modules/bar/BarModuleSlot.qml:167` sets to `"left"`/`"right"` for rail modules; `ShellState.splitAllModules` (`services/ShellState.qml:205`) loops `["left","center","right"]` only; `ModuleCatalog.sectionsFor("left")` returns `verticalSections = ["top","center","bottom"]`; `SideRailBar` renders `cfg.top/center/bottom` columns. Therefore the loop finds no modules on a rail.
- **Mitigation**: have `splitAllModules` iterate `ModuleCatalog.sectionsFor(barId)` instead of the literal horizontal list, or hide the split/merge chips when the selected bar is vertical.

#### [D-011] Section move collapses L and R to the same rail section
- **File**: `modules/LiveBarEditor.qml:85`
- **Category**: Logic & Wiring
- **Confidence**: 82/100
- **Finding**: `moveToSection()` forwards the horizontal section ids straight to `Catalog.moveModuleAnywhere`. For a rail bar the valid sections are `top/center/bottom`, so `moveModuleAnywhere` silently falls back to `validSecs[0]`: moving a module with the L chip and the R chip both land it in `top`, and `bottom` is unreachable from the inspector.
- **Trace**: `ModuleInspector.qml:292-298` always offers `[{v:"left"},{v:"center"},{v:"right"}]` plus notch bays and calls `editor.moveToSection(sel, v)`; `LiveBarEditor.moveToSection` builds `{ kind:"bar", barId:root.barId, section:toSec }` (line 87) and passes it to `ModuleCatalog.moveModuleAnywhere`, which does `validSecs.indexOf(target.section) >= 0 ? target.section : validSecs[0]`; `sectionsFor("left") = ["top","center","bottom"]`.
- **Mitigation**: translate `left/center/right` to `top/center/bottom` when the selected bar is vertical (or have the source of the section chips emit the bar's own section ids), so each chip maps to a distinct rail slot.

#### [D-012] Query resets never clear the visible launcher field
- **File**: `modules/Launcher.qml:208`
- **Category**: Logic & Wiring
- **Confidence**: 82/100
- **Finding**: Every `root.query = ""` path (switchMode, launcher open, mode change; also the Escape handler in LauncherWindow) only resets the model, not the input. `LauncherWindow` binds `TextInput.text: win.launcher.query` and mirrors `onTextChanged: win.launcher.query = text`; the first user keystroke writes `text` from the editor internals, which destroys that binding, so subsequent `query = ""` writes no longer propagate. Switching APPS→CLIP therefore filters on an empty query while the field still shows the old text, and reopening the persistent PanelWindow shows the stale query.
- **Trace**: `modules/launcher/LauncherWindow.qml:82-87` (TextInput text binding + mirror), `:12` (`visible: Ui.launcherOpen`, item persists across close); resets at `modules/Launcher.qml:208`, `:219`, `:227`.
- **Mitigation**: clear the field explicitly when resetting the query (assign `win.searchField.text` on the reset paths), or drive the field from the model without a two-way binding.

#### [D-013] `Ui.launcherLensPending` is written but never read
- **File**: `modules/Launcher.qml:257`
- **Category**: Logic & Wiring
- **Confidence**: 80/100
- **Finding**: The launcher clears `Ui.launcherLensPending` when a Lens read finishes, and `CaptureToast` sets it before starting the read, but nothing under the root ever reads the flag, so the promised "reopen the launcher with the Lens results when the read finishes" state gates no behaviour.
- **Trace**: grep for `launcherLensPending` finds only `services/Ui.qml:92` (declaration), `modules/CaptureToast.qml:158` (set true) and this clear; no read in any `.qml` or `.js` under the shell.
- **Mitigation**: consume the flag where launcher visibility is decided after a Lens read (reopen / keep open), or remove the flag and its writes to avoid a misleading state.

#### [D-014] `volumeShown` tests for a popup-id format that never occurs
- **File**: `modules/Osd.qml:19`
- **Category**: A7. Logic & Wiring
- **Confidence**: 88/100
- **Finding**: `volumeShown: Ui.islandPopup.indexOf(".volume#") >= 0` can never be true, so the OSD is never suppressed while the Volume island popup is open — the opposite of the file's stated contract ("Stays quiet about volume while the Volume island popup is open"). The only writer of `Ui.islandPopup` is `IslandPopupHost.popupId`/`BarPopoutStage`, which build `outputName + "/" + barId + "/" + moduleKey + "#" + instanceTag`, and the module key for the volume module is plain `volume` (`modules/bar/ModuleCatalog.js:7,18`) — so the real string is `DP-1/top/volume#0`, matching `/volume#`, never `.volume#`.
- **Trace**: Grepped every `islandPopup` assignment (`services/Ui.qml:19,132`, `IslandPopupHost.qml:49,58`, `BarPopoutStage.qml:124-125`) and the only id producer `IslandPopupHost.qml:13`; grepped the literal `volume#` repo-wide — the search string exists only here. Also confirmed `Osd`'s two callers (`shell.qml` `osd()` and the `osdBri` timer) both funnel into `volumeShown` via `onVolumeChanged`/`onMutedChanged`.
- **Mitigation**: Match the actual id scheme (test for `/volume#`, or better compare against the popup id prefix `<output>/<barId>/volume#`) so the volume OSD defers to the open popup as documented.

#### [D-015] `warning` meter variant is unreachable
- **File**: `modules/Osd.qml:63`
- **Category**: A7. Logic & Wiring
- **Confidence**: 85/100
- **Finding**: `variant: win.value > 1 ? "warning" : "signal"` can never select `"warning"`: `value` is only ever written from `AudioService.volume` (clamped to 0..1 in `services/AudioService.qml:14-16`) and `BrightnessService.brightness` (0..1, `services/BrightnessService.qml:4-12`), and the same line already clamps with `Math.min(1, win.value)`. The over-range/amber feedback the branch implies does not exist.
- **Trace**: Traced every producer of `win.value`: `Osd.show()` from `VolumenChanged`/`MutedChanged` handlers, `shell.qml`'s `osd()` IPC (`AudioService.volume`) and the `osdBri` timer (`BrightnessService.brightness`); checked both services' clamps. `SegmentedMeter` also clamps internally (`components/SegmentedMeter.qml:23`).
- **Mitigation**: Either drop the dead ternary and pass `"signal"`, or introduce a real over-range value path (unclamped volume) if >100% is meant to read as a fault.

#### [D-016] `gapsIn` / `gapsOut` in the customizer host are computed and never read
- **File**: `modules/RuntimeCustomizer.qml:75`
- **Category**: A7. Logic & Wiring
- **Confidence**: 82/100
- **Finding**: `readonly property int gapsOut: Hypr.baselineGaps` and `readonly property int gapsIn: Hypr.edgeValue(Hypr.decorationValue("gaps_in", 6), "top")` are part of the `ctx` contract handed to every customizer tab, but no tab reads them. `HyprTab` now resolves both inline (`HyprTab.qml:144-149`); the old "INNER GAPS"/"OUTER GAPS" sliders that used `ctx.gapsIn`/`ctx.gapsOut` are gone. These bindings re-evaluate `Hypr` state for nothing and the gap controls they belonged to no longer exist in SYS.CFG.
- **Trace**: Grepped `ctx.gapsIn`, `ctx.gapsOut`, `host.gapsIn`, `gapsOut`/`gapsIn` across `modules/customizer/*.qml` — only `BarDecalsTab`'s unrelated bar-level `ctx.bar().gapsOut` is used; the Hyprland gap sliders in `HyprTab` read `Hypr.decorationValue` directly. `rounding`/`roundingPower`/`borderSize` are still consumed, so only these two are orphaned.
- **Mitigation**: Remove the two properties, or re-point HyprTab's gap sliders at them so the host contract and its consumer agree again.

#### [D-017] Accessibility press builds the inspector rect in local coordinates
- **File**: `modules/bar/BarModuleSlot.qml:122`
- **Category**: Logic & Wiring
- **Confidence**: 90/100
- **Finding**: The `Accessible.onPressAction` branch creates `Ui.selected` with `x: 0` and `y: slot.height`, while the mouse branch (`onReleased`, lines 163-168) maps the slot with `slot.mapToItem(null, 0, 0)` and adds `barWin.screenOriginX/Y`. `ModuleInspector` positions its panel from `sel.x/sel.y/sel.w/sel.h` (`modules/editor/ModuleInspector.qml:22-24`), so activating a module through the accessibility action opens the inspector at the screen's top-left / only a module-height down instead of under the module. The a11y branch also omits the `Ui.selectedNotch = null` reset that the mouse branch performs.
- **Trace**: Followed both `Ui.selected` producers in this file; read the consumer `ModuleInspector` margins and `FrameAttachSection`'s `sel.screen`; compared the two object literals field by field.
- **Mitigation**: Build the selection rect in one helper (screen coordinates, including `w`, `h`, `screen`, and the notch reset) and call it from both the accessible action and `onReleased`.

#### [D-018] Stage drop silently ignores the dropped coordinates
- **File**: `modules/WorkspaceOverview.qml:107`
- **Category**: Logic & Wiring
- **Confidence**: 90/100
- **Finding**: `typeof Hypr.moveWindowTo === "function"` can never be true: a grep of the whole tree finds only `moveWindowToWorkspace` in `services/Hypr.qml:366` plus these two lines, so `onPlaceWindow` always falls through to `Hypr.moveWindowToWorkspace(addr, ws, false)`. `modules/overview/OverviewContent.qml:104-112` emits `placeWindow(addr, ws, x, y)` for a floating window dropped on the stage and lands the drag ghost at the drop point, so the UI reports an exact placement that never happens.
- **Trace**: `placeWindow` signal (OverviewContent:26), its emission with computed stage coordinates (OverviewContent:106-110), the handler here, and a repo-wide grep for `moveWindowTo`; the comment on line 106 acknowledges the missing API.
- **Mitigation**: Implement `Hypr.moveWindowTo` (float the window at the mapped screen coordinates before/after moving it to the workspace) or stop promising exact placement — e.g. only move the workspace and animate/land the ghost on the workspace thumbnail instead of the stage point.

#### [D-019] Window switcher selection can leave the viewport
- **File**: `modules/WindowSwitcher.qml:114`
- **Category**: ListView & Delegates
- **Confidence**: 85/100
- **Finding**: `currentIndex: win.selectedIndex` is the only link between the keyboard selection and the list; there is no `positionViewAtIndex` and no `highlightRangeMode`, so the default `NoHighlightRange` applies. `QQuickListViewPrivate::updateHighlight()` only moves a `highlight` component and WindowSwitcher defines none, so arrowing/Shift-Tabbing past the visible rows (the 410 px frame leaves room for ~12 rows of 28 px + 2 px spacing) changes `selectedIndex` off-screen with no visual feedback about what Enter will activate.
- **Trace**: Delegate height/spacing (lines 126-127), frame height (line 70), key handler `move()` (34-37, 81-93), the `currentIndex` binding and delegate `selected` binding; checked Qt's ListView implementation for what `setCurrentIndex` does without a highlight and without a highlight range.
- **Mitigation**: Call `positionViewAtIndex(win.selectedIndex, ListView.Contain)` after selection changes (or set `highlightRangeMode: ListView.StrictlyEnforceRange` with a highlight), so keyboard selection scrolls into view.

#### [D-020] Filmstrip refactor left dead properties and ids in the picker host
- **File**: `modules/WallpaperPickerHost.qml:31`
- **Category**: Performance & Code Quality
- **Confidence**: 92/100
- **Finding**: `skew`, `cardW` and `cardH` (lines 31-33) and the ids `whBar` (line 217) and `colorRow` (line 219) are never read in this file or by its two wrappers; they are remnants of the old inline filmstrip (`git diff` shows the old `WallpaperSwitcher` used them for the skewed cards and the strip's y offset, and the new `WallpaperFilmstrip` carries its own copies). They are dead bindings/properties and unreferenced ids, adding maintenance surface and duplicate-id risk.
- **Trace**: Grepped each name in `WallpaperPickerHost.qml` (only the declaration matches), grepped both wrappers (`WallpaperSwitcher.qml`, `WallpaperCarouselSwitcher.qml` use only `opened`/`carouselMode`), and compared against the pre-refactor file in the working tree.
- **Mitigation**: Delete the three properties and the two unused ids.

#### [D-021] `limitedLink` is computed and never read — the ruler's limited-link state is never drawn
- **File**: `modules/bar/BarRulerOverlay.qml:19`
- **Category**: Logic & Wiring
- **Confidence**: 86/100
- **Finding**: `readonly property bool limitedLink: NetworkService.state === "limited"` is the only reference to `limitedLink` in the repository and nothing in the file reads it (the ticks, the baseline colour, the centre plate and the `HORIZON // 1PX` label all use `Theme.*` and `fused` only). A grep for `limitedLink` returns exactly one hit — its own declaration. Every other consumer of the limited state (`modules/bar/NetModule.qml:11`, `modules/island/NetBody.qml:20`, `modules/relay/RelayWingRight.qml:15`) paints it; the ruler does not, so the pipeline this property belongs to (mark the bottom ruler when the link is limited) is a no-op.
- **Trace**: `grep -rn limitedLink` over the whole root → 1 hit (declaration). Checked `NetworkService.state` exists (`services/NetworkService.qml:16`, values `"ok"|"offline"|"limited"`), so the binding itself is live but its result is unused; also verified `BarDotVisualizer` (the only other consumer of the ruler's `chassis.*` API) reads `chassis.borderSize`/`borderMode`, not `limitedLink`.
- **Mitigation**: Decide which is intended. To keep the feature, tint something user-visible on the ruler (the baseline/ticks or the `HORIZON // 1PX` label) from `limitedLink`, matching the `[!]` + amber convention used by `NetModule`. Otherwise delete the property so the file stops advertising an unimplemented state.

#### [D-022] Capture refcount incremented twice at component creation
- **File**: `modules/bar/IslandActivitySource.qml:21`
- **Category**: A7. Logic & Wiring
- **Confidence**: 88/100
- **Finding**: `holdCapture` is a bound `readonly` property. Its change handler fires during initial binding evaluation when the component is created while recording and the record module is not shown, incrementing `CaptureService.users`; `Component.onCompleted` (line 22) then increments again for the same true value. Only one decrement ever follows (on true→false or destruction), so the service stays demanded permanently after the first such creation: the 0→1 re-probe in `CaptureService` never happens again and the elapsed timer's user gate is wrong.
- **Trace**: handler line 21 vs `Component.onCompleted` line 22; `CaptureService.users` consumed at `services/CaptureService.qml:36` (probe on 0→1) and `:121` (timer `running`). Change-handler-before-completed behaviour for a bound bool verified with a minimal Qt 6.12 `qml` run. Compared with the guarded, correct patterns in `components/UsersDemand.qml:8-14` and `modules/bar/PlayerModule.qml:16-22` (held flag + equality short-circuit), which this file lacks.
- **Mitigation**: Track a private "held" flag and increment only on false→true / decrement only on true→false, removing the extra increment in `Component.onCompleted`, as `UsersDemand` does.

#### [D-023] Tab EVENT extension can never fire
- **File**: `modules/bar/SectionStrip.qml:163`
- **Category**: A7. Logic & Wiring
- **Confidence**: 86/100
- **Finding**: `FrameTabReporter.eventPeek` is fed only by `cl.win.notchEventPeek`, and that property is written only by NotchMotionHost bay 0's `eventPeek` (`NotchMotionHost.qml:154`). A bay is dynamic only when it has a notch config or is the center-flush island slot; in `frameMode === "tabs"` `rawNotches` is forced to `[]` (`DynamicBar.qml:112`) and `attach` resolves to `flush`, so `centerFlush` is false and no bay is ever dynamic. `FrameTabReporter.active` comes from `isTab`, i.e. only tabs mode, so the per-island "HOVER EXTEND → EVENT" option is dead: it can never extend a tab.
- **Trace**: `SectionStrip.qml:162-165` (eventPeek binding, active), `FrameTabReporter.qml:25` (`extend === "event" && eventPeek`), `NotchMotionHost.qml:113,117` (`isDyn` requires `cfg !== null || islandSlot`), `NotchMotionHost.qml:154` (only writer of `notchEventPeek`), `DynamicBar.qml:112` (`rawNotches` empty for tabs), `DynamicBar.qml:89` (`centerFlush`), `BarGeometry.js:47-53` (merged → attach `flush`). Grep confirms no other writer of `notchEventPeek`.
- **Mitigation**: Feed the reporter from the bar's event signal directly (pass an event flag/kind owned by DynamicBar, or a per-island event flag) instead of the notch-motion-only `notchEventPeek`, or permit dynamic bays in tabs mode so the flag has a writer.

#### [D-024] Delegate reaches outer scope without `pragma ComponentBehavior: Bound`
- **File**: `modules/bar/RollingLabel.qml:32`
- **Category**: A1. Bindings & Properties
- **Confidence**: 80/100
- **Finding**: The Repeater delegate (`cell`, lines 34-79) reads outer-scope members directly (`root._plan`, `root._before`, `_dir`, `strong`, `Theme`), but the file has no `pragma ComponentBehavior: Bound`. It is the only delegate-bearing bar file missing it (`SectionStrip`, `OverflowBadge`, `PinnedAppsModule`, `NotchMotionHost`, `BarSection`, `BarModuleSlot` all declare it), so it depends on dynamic context lookup and will break when `Bound` becomes the default.
- **Trace**: `RollingLabel.qml:1` has no pragma; delegate at 34-79 uses `root`/`Theme`; `required property int index` is already present on the delegate (line 36), so only the pragma is missing.
- **Mitigation**: Add `pragma ComponentBehavior: Bound` at the top and keep the delegate data flowing through the existing required index and property bindings.

#### [D-025] Workspace snap capsule and underline do not track the animated edges
- **File**: `modules/bar/WorkspacesModule.qml:59`
- **Category**: Logic & Wiring
- **Confidence**: 87/100
- **Finding**: `snapPill`/`snapRect` are fixed-width items (width = target width) scaled about their centre and translated by `snap.l`. The rendered edges are `l + W(1-s)/2` and `l + W(1+s)/2` with `s = (r-l)/W`, which equal the real edges `l`/`r` only when `r-l` already equals `W`. `MT.snapEdges` deliberately gives the two edges different durations (lead = 60% of base, i.e. 132 ms vs 220 ms for the default), so during every move the capsule/underline sits between the true edges and never on them. A jump across several pills (e.g. ws 1 → ws 9) displaces the drawn shape by tens of pixels while `restW` also jumps immediately to the new pill's width.
- **Trace**: `move()` lines 36-43, `tL`/`tR` 31-32, `la`/`ra` 46-47, `snapPill` transform 59-65, `snapRect` transform 77-83; `snapEdges` in `components/MotionText.js:27-31` returns `{ leftMs: base, rightMs: lead }` for a rightward move.
- **Mitigation**: stop centre-scaling a target-sized item. Bind the shape's `x` to `snap.l` and its `width` to `Math.max(1, snap.r - snap.l)` (height/axis variant in vertical mode), or set `transformOrigin: Item.Left`/`Top` and compute the scale and offset so the leading edge lands on `l`. Keep the two animations; derive geometry from both edges every frame.

#### [D-026] Repeater delegate relies on dynamic scope without `pragma ComponentBehavior: Bound`
- **File**: `modules/bar/WorkspacesModule.qml:1`
- **Category**: Bindings & Properties
- **Confidence**: 88/100
- **Finding**: The file contains a `Repeater` delegate (line 99) that reads outer-scope ids/properties directly (`root.activeId`, `root.pillStyle`, `root.chevrons`, `root.density`, `root.frameless`, `root.accentColor`, `root.barCr`/`barCh`, plus `Hypr` and `Ui`), but the file declares no `pragma ComponentBehavior: Bound`. That is exactly the case the pragma exists for: with `Bound` the delegate must receive data through `required property`, and without it the component keeps using the dynamic scope, which blocks compiled execution and will change behaviour when `Bound` becomes the default. Every other delegate-bearing file in this shard (`TrayModule.qml:1`, `BentoBay.qml:1`, `BentoAgenda.qml:1`, `BentoLyrics.qml:1`) already declares it.
- **Trace**: header lines 1-6, delegate lines 96-178; compared headers of the other shard files with delegates.
- **Mitigation**: add `pragma ComponentBehavior: Bound` and surface the values the delegate needs (ws id, active id, style flags, vertical/density) as `required property`s from the injection site, or expose a single bound read-only alias, so the delegate no longer resolves `root` through the dynamic scope.

#### [D-027] Calendar clock never refreshes on reopen and polls 15 s off the minute boundary
- **File**: `modules/bento/cards/CalendarCard.qml:143`
- **Category**: A7. Logic & Wiring
- **Confidence**: 82/100
- **Finding**: `now` (line 14) is only advanced by the Timer, and the Timer is `triggeredOnStart: false` with `interval: root.hasSeconds ? 1000 : 15000`, gated on `root.visible && root.panel.visible`. With the default `clockFormat` `"hh:mm AP"` (no `s`), the card polls every 15 s from an arbitrary phase, so the displayed time is the previous minute for up to 15 s of every minute. Worse, the Bento panel is kept parked (`BentoControlCenter.visible: !pop.parked`) for ~20 s after closing; while parked the timer stops and `now` is not touched, so on reopening the clock keeps showing the time from the moment it was last closed until the first 15 s tick fires — up to ~35 s of a visibly wrong clock in a view whose whole header is a clock.
- **Trace**: `CalendarCard.now` has no other writer (grep `now =` under `modules/bento`); `BentoControlCenter.visible: !pop.parked` and `BentoPark.sleep()` only stop the timer; the sibling bar clock uses a purpose-built `SystemClock { precision: format.indexOf("s") >= 0 ? Seconds : Minutes }` (`modules/bar/ClockModule.qml:28`) which ticks exactly on the boundary, so the panel clock diverges from the bar.
- **Mitigation**: Recompute `now` when the card becomes visible again (e.g. an `onVisibleChanged`/`onPanelVisibleChanged` that sets `now = new Date()`), and schedule the tick on the next minute (or second) edge instead of a fixed 15 s interval — the same contract the bar clock already gets from `SystemClock`. The `hasSeconds` branch can stay, but the first tick after becoming visible must be immediate.

#### [D-028] Per-row connect result is read from a global error, so a superseded connect reports OK
- **File**: `modules/connections/ConnWifiList.qml:85`
- **Category**: A7. Logic & Wiring
- **Confidence**: 84/100
- **Finding**: Each row's success/failure chip is derived from `NetworkService.lastError`, which is one global field shared by every network operation. When the user starts a connect on row A and then clicks row B, `NetworkService.connect()` clears `lastError` and reassigns `connectingSsid` to B (NetworkService.qml:74-75) while killing A's process. A's `isBusy` therefore flips `true -> false`, `onIsBusyChanged` schedules a deferred read, and `MT.connectResult(was, false, NetworkService.lastError)` returns `"ok"` because `lastError` is now empty (MotionText.js:35-38). Row A shows a success chip for a connection that was abandoned, and row B's own outcome can be attributed to A if the aborted process sets `lastError`. `disconnectWifi()` also sets `connectingSsid = root.ssid` (NetworkService.qml:85), so the active row flashes the same chip after a disconnect.
- **Trace**: `isBusy` (ConnWifiList:75) -> `onIsBusyChanged` (79-88) -> `Qt.callLater` -> `MT.connectResult(was,false,lastError)`. Cross-checked `NetworkService.connect()` (72-82), `disconnectWifi()` (83-89) and the `wifiConnectProc.onExited` handler (245-258), which clears `connectingSsid` for whatever target is current. `MT.connectResult` (MotionText.js:35) treats any empty error as success.
- **Mitigation**: Make the result per-request: have the service publish the completed target together with an error (or a request token), and apply the chip only to the row whose target matches that completed request. At minimum, capture the target at connect time and ignore a completion when `connectingSsid` has since moved to another SSID.

#### [D-029] ConnLabel uses AutoText for externally supplied SSIDs and device names
- **File**: `modules/connections/ConnLabel.qml:5`
- **Category**: A6. Performance & Code Quality
- **Confidence**: 85/100
- **Finding**: `ConnLabel` is a bare `Text` with the default `textFormat: Text.AutoText`. It is the component that renders Wi-Fi SSIDs (ConnWifiList:118) and Bluetooth device names (ConnBtList:71) — strings broadcast by third parties, not authored text. AutoText runs rich-text detection on them: an SSID such as `AB<b>CD</b>` is parsed and rendered as markup (verified: implicit width 53px rich vs 131px plain), and an SSID containing `<img src="http://...">` would make `Text` issue a network request. `BentoLabel` already sets `Text.PlainText` precisely for this reason, so the two label types disagree on untrusted content.
- **Trace**: Text default format is `AutoText`; `ConnLabel` never sets `textFormat`. Grepped all users of `ConnLabel`: ConnWifiList (SSID), ConnBtList (device name), ConnSectionHeader (static labels). Compared with BentoLabel.qml:6 which sets `Text.PlainText` with the comment "shows external text (titles, SSIDs, agent names): never parse markup".
- **Mitigation**: Set `textFormat: Text.PlainText` in `ConnLabel` (matching `BentoLabel`), so SSIDs and device names are always treated as literal text.

#### [D-030] showTools checks activeFocus on chips that can never hold focus
- **File**: `modules/bento/cards/ProfileCard.qml:40`
- **Category**: A7. Logic & Wiring
- **Confidence**: 82/100
- **Finding**: `showTools` includes `bannerBtn.activeFocus || syncBtn.activeFocus`, but `bannerBtn`/`syncBtn` are `ProfileChip` instances — plain `Rectangle`s whose only focusable child is the inner `PanelAction` (a `MouseArea` with `activeFocusOnTab: enabled` that calls `forceActiveFocus()` on click). A Rectangle has `activeFocusOnTab: false` and no focus binding, so its `activeFocus` is permanently false. The condition can never fire: tabbing to/or clicking BANNER or SYNC leaves the tools row at `opacity 0.65` even though the focused chip draws a signal border (`chipAct.activeFocus`, line 272). The same line's `avatarBtn.activeFocus` does work, because `avatarBtn` *is* a `PanelAction`, which shows the two chip terms were meant to work too.
- **Trace**: ProfileChip definition (263-275): `PanelAction { id: chipAct; onActivated: chip.activated() }`; PanelAction.qml sets `activeFocusOnTab: enabled` and `forceActiveFocus()` on click. Verified with a minimal offscreen Qt test: with a child MouseArea focused, the parent Rectangle's `activeFocus` stays false. `showTools` feeds only `opacity` (line 156).
- **Mitigation**: Expose the focus state from `ProfileChip` (e.g. `readonly property alias activeFocus: chipAct.activeFocus`) and test that, or include `chipAct.activeFocus` in `showTools`.

#### [D-031] Reset on multi-key controls only reverts the last written path
- **File**: `modules/customizer/FramesTab.qml:85`
- **Category**: Logic & Wiring
- **Confidence**: 88/100
- **Finding**: Several controls here change two state keys per interaction, but the shared reset mechanism can only undo one. `setCorner` (lines 43-47) writes `bezel.innerChamfer` then `bezel.innerRadius`; the ACTIVE FRAME MODE picker writes `frame.activeFrameMode` then `windowFocus.mode` (176-179); the Stroke slider writes `windowFocus.thickness` then `frame.frameStrokeWidth` (212-213). `Touched.last` keeps only the most recent `ShellState.set`, so `CustomizerPicker.resetNow`/`CustomizerSlider.resetNow` resets that one key. The consumers still read the key that was left changed (corner style prefers `bezelInnerChamfer`, `frameMode` prefers `frame.activeFrameMode`, `windowFocusStroke` prefers `wf.thickness`), so the ↺ glyph appears, hides after the reset, and the setting does not revert (e.g. choosing CUT cannot be reset; the slider reset is a visible no-op).
- **Trace**: `Touched.begin/end` and `ShellState.set` → `Touched.note(file,path)` (`services/ShellState.qml:162-166`) plus the single `Touched.last` var (`services/settings/Touched.js:10-13`); `CustomizerPicker.emitChose` copies only `Touched.last` into `settingFile/settingPath` (`CustomizerPicker.qml:15-21`) and `resetNow` calls `resetValue` for that one path; `ParametricSlider` does the same (`components/ParametricSlider.qml:29-34`). Checked every write in the three FramesTab handlers.
- **Mitigation**: record all paths a control writes and reset them together (or reset the whole subgroup, e.g. `bezel`/`frame`/`windowFocus`), or make one key authoritative and derive the mirrored key instead of writing both.

#### [D-032] Per-bar attachment picker is a no-op for frameless bars
- **File**: `modules/customizer/FrameModeCard.qml:41`
- **Category**: Logic & Wiring
- **Confidence**: 82/100
- **Finding**: For a bar whose shape/mode is `frameless`, `ShellState.frameModeOf()` returns `"floating"` unconditionally once a bezel is on, bypassing `bezel.frameModes`. The FUSED/TABS options this picker offers are therefore written to `bezel.frameModes.<id>` but never take effect: `current` reads back `"floating"` immediately and the shell keeps drawing the bar as floating. The options are not disabled or explained for that bar state, so the control appears to ignore clicks.
- **Trace**: `FrameModeCard.qml:41-45` (`current: ShellState.frameModeOf(...)`, `onChose` writes `bezel.frameModes.<id>`) → `services/ShellState.qml:58` short-circuits to `"floating"` when `bezelWidth > 0` and `bar(id).shape === "frameless"` (top) / `mode === "frameless"` (bottom), so `BarGeometry.frameMode` (`modules/bar/BarGeometry.js:42-46`), which would honor `frameModes`, is never reached. `BarDecalsTab` offers FRAMELESS as a shape/mode and `FramesTab` shows `FrameModeCard` whenever `bezelCard.housed`.
- **Mitigation**: disable/hide FUSED and TABS with an explanation when the bar is frameless, or remove the frameless short-circuit and let `frameModes` decide so the stored choice is honored.

#### [D-033] Notch-bay module list orphans modules on bars that cannot render a notch bay
- **File**: `modules/customizer/BarMotionCard.qml:194`
- **Category**: Logic & Wiring
- **Confidence**: 80/100
- **Finding**: The NOTCH BAY MODULES list is always shown and enabled for the selected bar. Its handler calls `ShellState.toggleNotchModule(barId, key, true)`, which appends the key to `bar.notchMotion.modules` and removes it from `left/center/right`. That list is only rendered inside the single-bar body and only for a bar with at least one notch bay (`shape === "notch"`); on islands/pill/full/frameless/center-flush bars the module is removed from the bar and rendered nowhere. It also cannot be recovered from the customizer: `BarDecalsTab.activeMods` only walks sections, and `Catalog.locate` reports `notchMotion.modules` as bay 0 so it is not offered as unused.
- **Trace**: `BarMotionCard.qml:190-200` (label, `Flow`, `Repeater model: root.tab.allModKeys`, `onPicked: ShellState.toggleNotchModule(..., true)`) → `services/ShellState.qml:261-276` (pushes to `nm.modules`, filters sections) → `modules/DynamicBar.qml:213` (`nmModules`) merged into bay keys at `:620`; that `Repeater` lives under `singleBox` (`visible: win.single`, `DynamicBar.qml:529`) and its model is `win.notchList`, which is empty unless `BarGeometry.notches` returns bays (`modules/bar/BarGeometry.js`, requires `bar.single && shape === "notch"`). `Catalog.locate` (`modules/bar/ModuleCatalog.js:65-75`) treats `notchMotion.modules` as present.
- **Mitigation**: gate the list on a single notch bar (or on `canMorph` plus a live notch bay), do not remove the module from its section until the notch can actually render it, or include `notchMotion.modules` in the ACTIVE list so an orphaned module can be moved back.

#### [D-034] Divider above the stashed-module chips collapses to zero height
- **File**: `modules/customizer/ModuleListCard.qml:314`
- **Category**: Layout & Anchoring
- **Confidence**: 88/100
- **Finding**: The hairline separator above the "stashed modules" Flow is declared with `Layout.fillWidth: true; height: 1` as a direct child of the root `CustomizerCard`, so it becomes a child of the card's inner `ColumnLayout`. The layout sizes its children from `Layout.preferredHeight`/`implicitHeight`, so the explicit `height: 1` is overwritten by the Rectangle's implicit height of 0 and the divider is never drawn.
- **Trace**: `CustomizerCard.qml:14` (`default property alias body: controls.data`) + `CustomizerCard.qml:110` (`ColumnLayout { id: controls }`) place every root-level child of ModuleListCard in that ColumnLayout; ModuleListCard lines 13/21/314/315 all close at root level (validated the brace nesting at 308-315). The same file uses the correct form (`Layout.preferredHeight: 1`) at line 250, and qmllint independently reports the identical construct in the SYS.CFG content column, confirming the mechanism.
- **Mitigation**: Give the divider `Layout.preferredHeight: 1` (or an `implicitHeight`) instead of `height`, and sweep the other dividers that are direct children of ColumnLayouts for the same construct.

#### [D-035] Home quick switch and the LOOK-tab switch disagree about the visualiser
- **File**: `modules/customizer/HomeTab.qml:20`
- **Category**: Logic & Wiring
- **Confidence**: 87/100
- **Finding**: The Home "Visualiser" switch reports ON when a `visualizer` module is in the top **or** bottom bar, but turning it ON only ever inserts the module into `bars.top.center` (lines 67-75). The canonical control, `DecalsFxCard`'s "Visualiser on top bar", reads and writes only the top bar. With the shipped layout (`bars.bottom.center = ["visualizer"]`, `bars.top.center = ["bento","clock"]`, bottom bar off) the Home switch shows ON while the LOOK switch shows OFF; toggling the LOOK one off leaves Home stuck on ON, and on a setup with the top bar disabled Home turns "on" with nothing drawn. The `secs` ternary at line 69 is constant (`bid` is always "top"/"bottom"), so the vertical-bar branch was never wired either.
- **Trace**: `services/state/LayoutState.qml` bottom default `center: ["visualizer"]`; `DecalsFxCard.qml:80-89` (top-bar-only read/write, label "Visualiser on top bar"); `HomeTab.qml:20` (reads both bars) vs `HomeTab.qml:66-75` (writes only top center); both cards are visible in simple mode, so a user can see both switches at once.
- **Mitigation**: Pick one definition — normally "on the top bar" — and make the Home switch use the same predicate and the same write target as the LOOK control (or have Home delegate to the same helper), and remove the unreachable vertical-section branch.

#### [D-036] Themed-shell controls write state that no surface consumes
- **File**: `modules/customizer/pen/PenShellCard.qml:22`
- **Category**: A7 Logic & Wiring
- **Confidence**: 88/100
- **Finding**: The `BAR STYLE` picker, the `SKIN` picker, the `CRT intensity` slider and the `Desk HUD` toggle write `layout.barStyle`, `layout.skin`, `layout.crt` and `layout.deskHud`, but nothing in the running shell reads `barStyle`, `crt` or `deskHud` at all, and `skin` only tints the reactor/overview ink. A grep of the whole root shows the only consumers are `modules/cyber/CyberBar.qml`, `modules/cyber/CrtOverlay.qml`, `modules/relay/RelayBar.qml` and `modules/relay/RelayDesk.qml`, and none of those files is instantiated anywhere (`shell.qml` only builds `DynamicBar` for top/bottom). This matters because `presets/neon-noir.json` sets `barStyle:"cyber"`, `skin:"cyber"`, `crt:0.55`, `wallProcedural:"grid"` **and** `bars.top.enabled:false`, and `presets/overcast-relay.json` does the same for relay + `deskHud:true`; `PenLooksCard` exposes both under "Neon Noir"/"Overcast Relay", so previewing either preset disables the classic top bar (DynamicBar `visible` requires `cfg.enabled !== false`) and no rail replaces it. Secondary mismatch: `value: Number(card.lay.crt) || 0` shows 0 while the unset default used by `CrtOverlay` is 0.55.
- **Trace**: grepped `CyberBar`, `CrtOverlay`, `RelayBar`, `RelayDesk`, `barStyle`, `deskHud`, `\bcrt\b` under the root (excluding `.worktrees`): only their own modules, `tools/pen-cyclic-check.mjs`/`pen-wall-check.mjs`, `LayoutState.qml`, `StateValidator.js`, `SelectionBracket.qml`, `OverviewStage.qml`, `ReactorContent.qml` and this card. `shell.qml:31-49` creates only `DynamicBar`; `DynamicBar.qml:85,327` hides the bar on `cfg.enabled === false`; `PenShellCard` lines 24/30/37/44 write the four keys.
- **Mitigation**: Either host the themed surfaces in `shell.qml` (`LazyLoader { active: ShellState.layout.barStyle === "cyber" … }` plus the CRT and relay-desk overlay) as the components' own headers prescribe, or keep these controls disabled/annotated until the hosts exist. Align the CRT slider's fallback with whatever default the overlay uses.

#### [D-037] Search popup is one row shorter than the result list it renders
- **File**: `modules/customizer/SettingsSearchPopup.qml:21`
- **Category**: A2 Layout & Anchoring
- **Confidence**: 82/100
- **Finding**: `height` budgets at most 7 rows (`Math.min(7, …) * 26 + 10` = 192 px), but `SettingsIndex.search()` returns up to 8 entries and the `Repeater` renders all of them into a `Column` that is `anchors.fill` of the 182 px inner area. With 8 results the last delegate (24 px + 2 px spacing) extends ~19 px below the popup's border and over the settings card underneath, and its `MouseArea` still takes clicks there — the popup's rectangle does not clip.
- **Trace**: `modules/customizer/SettingsIndex.js:54` caps `res.length < 8`; `SettingsSearchPopup.qml:21` caps the height at 7 rows; `SettingsSearchPopup.qml:54-57,61-67` gives the Column `anchors.fill` + 5 px margins and each delegate `height: 24` with `spacing: 2` (7 rows = 180 px fits, 8 rows = 206 px does not). A query like "a" reaches 8 results.
- **Mitigation**: Make the cap consistent — raise the height formula to 8 rows (or cap `search()` at 7), and clamp/scroll the column when the count exceeds the visible budget.

#### [D-038] NET scope samples only on rxRate, so tx is one sample stale
- **File**: `modules/cyber/CyberNet.qml:18`
- **Category**: A7. Logic & Wiring
- **Confidence**: 85/100
- **Finding**: The `Connections` handler samples only on `onRxRateChanged`, but `NetworkService` writes both rates back to back (`root.rxRate = r.rx; root.txRate = r.tx`). Property-change signals are synchronous, so `sample()` runs after the rx assignment and reads the *previous* tx. Every sample is `rx(new) + tx(old)`, and an update where only tx changes produces no sample at all, so the scope freezes during upload-only traffic.
- **Trace**: `sample()` at :23-29 reads `NetworkService.rxRate + NetworkService.txRate`; `services/NetworkService.qml:123` assigns rx then tx inside the same `nmStatusProc` stream handler; no other call site invokes `sample()`, and there is no `onTxRateChanged`.
- **Mitigation**: sample on both rate changes and coalesce the pair (a zero-interval/`Qt.callLater` one-shot or a single "rates updated" notification) so one sample is taken per poll with both values current.

#### [D-039] LINK CHECK logs the state from before the check
- **File**: `modules/cyber/CyberDeck.qml:191`
- **Category**: A7. Logic & Wiring
- **Confidence**: 85/100
- **Finding**: The handler calls `NetworkService.refreshStatus()` and then immediately logs `NetworkService.state`/`ssid`. `refreshStatus()` only starts the nmcli probe; `state` is assigned later when that `Process` finishes. The event log therefore always records the pre-refresh status, and if a probe is already running the log can report a stale "offline" for a healthy link.
- **Trace**: `services/NetworkService.qml:57` `refreshStatus` → `:128` `_pollNetwork` (`if (!nmStatusProc.running) running = true`) → `:186-195` `StdioCollector.onStreamFinished` sets `root.state`/`connected`/`ssid`. No completion callback is used by CyberDeck.
- **Mitigation**: log from the probe's completion (e.g. connect to `stateChanged` with a pending-flavor flag), or log the current snapshot without implying it is the result of the check.

#### [D-040] `dragKey` is written but never read
- **File**: `modules/dashboard/DashboardBoard.qml:39`
- **Category**: A7. Logic & Wiring
- **Confidence**: 85/100
- **Finding**: `dragKey` is set in `onDragStarted` (:143) and cleared in `onEditingChanged`/`endDrag` (:45, :57), but nothing ever reads it. The dragged widget is not hidden, dimmed or excluded from hit-testing via this property; drag feedback is only the single drop-hint line, so the property and its handler are dead state.
- **Trace**: repo-wide grep for `dragKey` finds only `BarModuleSlot.qml`, `DynamicBar.qml`, `SideRailBar.qml` and `PerimeterDrag.js` (unrelated components); `DashboardSlot.qml` emits `dragStarted(key)` but reads no board-level key, and `moveDrag`/`endDrag` ignore it.
- **Mitigation**: either use it (e.g. tell the dragged `DashboardSlot` to lower its opacity/z while dragging) or remove the property and the `onDragStarted` binding.

#### [D-041] INSTALL PACK installs a theme pack but never applies it
- **File**: `modules/dashboard/DashboardPanel.qml:62`
- **Category**: A7. Logic & Wiring
- **Confidence**: 84/100
- **Finding**: `installThemeUrl` validates the URL, runs `tools/theme-install.sh` and copies the script's stdout into `themeInstallStatus`. Nothing reads the downloaded file or calls `parseThemePack` on it, so `parsedTheme` stays `null` and `metrics`/`shapeCfg` keep their hardcoded defaults — radius, gap, page width, border, labels and alpha never change, and the "Active pack: …" line can never appear. The only writer of `parsedTheme`, `loadSamplePack`, has no caller in the shell (its sole caller is `tools/dashboard-proto-check.mjs`), so the whole THEME PACK tab is display-only.
- **Trace**: `:62-69` install → `installProc` `:71-75` (StdioCollectors only); `:21-24` `parsedTheme`/`metrics`/`shapeCfg`; `:57-61` `loadSamplePack`; grep over the root finds `loadSamplePack` only in `tools/dashboard-proto-check.mjs:150`; `ThemePack.parseThemePack` returns `{error, name, metrics, shape, …}` and the script prints `OK <name> <path>`.
- **Mitigation**: parse the printed path (via FileView or a read-back process) into `loadSamplePack`, keep the last choice in ShellState, and separate exit status from the "OK" text so a failed install cannot look successful.

#### [D-042] Reveal animates the wrapper's height instead of a transform
- **File**: `modules/dashboard/DashboardOverlay.qml:42`
- **Category**: A6. Performance & Code Quality
- **Confidence**: 80/100
- **Finding**: The reveal is driven by the `progress` Behavior, and the clipping wrapper's `height` is bound to `progress * 1.12`. For the whole 280 ms every frame rewrites a layout property and rebuilds the item's scissor/clip rect, while the panel inside already animates opacity plus `Translate`. This is the exact pattern the project forbids (animate opacity/Translate/scale, never width/height/margins); the clip mask could be a static full-size item or a `ShaderEffect`/mask revealed by transform with no geometry churn.
- **Trace**: `:14-17` `Behavior on progress`; `:42` `height: … * Math.min(1, win.progress * 1.12)` with `clip: true` at :43; `:50-51` opacity + `Translate { y: (1 - progress) * -36 }`. `DashboardPanel.height` (:49) does not read `progress`, so the cost is the per-frame geometry/clip update rather than a subtree relayout.
- **Mitigation**: keep the wrapper at full size and reveal with `Translate` (and, if needed, a clip whose height is set once at open), so the animation touches only transform and opacity.

#### [D-043] Edit ribbon's 110×110 hit area swallows clicks meant for the last card
- **File**: `modules/dashboard/DashboardPanel.qml:227`
- **Category**: A7. Logic & Wiring
- **Confidence**: 82/100
- **Finding**: The ribbon draws a 44×44 triangle inside a 110×110 `Item`, but its `PanelAction` is anchored to the entire `Item` and the `Item` is declared after the `RowLayout`, so it stacks above the pages host. Any click in the bottom-right 110×110 square — including over the calendar/telemetry card that fills that corner — toggles edit mode instead of reaching the card, and hovering there lights the ribbon (`opacity 0.25 → 1`) while the pointer is over a card.
- **Trace**: `:203-235` ribbon at the panel's bottom-right; `:210-220` triangle path `(110,66)-(110,110)-(66,110)`; `:227-234` `PanelAction anchors.fill` with `hoverEnabled`; the `RowLayout` pages host fills the panel minus `gap` and `DashboardBoard` fills that host, with `computeSlots` stretching the last column to the board height.
- **Mitigation**: confine the action to the triangle (a 44×44 `PanelAction` over the corner or a masked pointer handler) so the rest of the square passes clicks through to the card underneath.

#### [D-044] Entrance animation handler watches the wrong item's visibility
- **File**: `modules/dashboard/DashboardSlot.qml:60`
- **Category**: A7. Logic & Wiring
- **Confidence**: 85/100
- **Finding**: `onVisibleChanged` is declared inside `entrance` (an `Item` whose `visible` is never assigned), so it watches `entrance.visible`, not the wrapper's. Its own condition (`wrapper.active && wrapper.visible`) shows it was meant to catch the slot becoming visible. A slot that turns visible while `active` is unchanged — a widget re-added to the board, or `slot.w/h` going from 0 to a real size — therefore never replays the staggered entrance; only the `Component.onCompleted` and `Connections.onActiveChanged` paths at lines 61–65 ever call `play()`.
- **Trace**: every write to a visibility property in the file (`entrance` sets only `opacity`/`enterTr.y`; `wrapper.visible` is bound at line 34); `play()` call sites are 57, 61, 64 only; Qt keeps a child's `visible` untouched when its parent hides (only effective visibility changes).
- **Mitigation**: move the handler to the wrapper (root `onVisibleChanged`, guarded by `active`), or use `Connections { target: wrapper; function onVisibleChanged() {...} }`, and drop the handler on `entrance`. Note `play()` also writes `opacity` imperatively (already covered by the BND-2 lint row for line 58), so restore it with a binding if reduced motion can toggle at runtime.

#### [D-045] Tab delegate reaches an outer id in a file without `ComponentBehavior: Bound`
- **File**: `modules/deck/DeckSearch.qml:34`
- **Category**: A1. Bindings & Properties
- **Confidence**: 80/100
- **Finding**: the tab `Repeater`'s delegate calls `input.forceActiveFocus()` (and touches the `Ui` singleton) from the enclosing component, but `DeckSearch.qml` has no `pragma ComponentBehavior: Bound` — it starts at line 1 with `import QtQuick`. The lookup goes through the dynamic scope chain, prevents the delegate from being compiled as its own type by `qmlsc`, and diverges from every other file in `modules/deck`. Adding the pragma is safe: delegates keep access to enclosing ids, only context-property roles need `required property`.
- **Trace**: DeckSearch.qml line 1 (no pragma), delegate lines 22–36 with `input` declared at line 44; `CommandDeck.qml:1`, `DeckBlade.qml:1`, `DeckInspector.qml:1`, `DeckList.qml:1`, `DeckRuler.qml:1` all declare the pragma. Verified with a Qt 6.12 test that a `Bound` delegate can still read an enclosing id.
- **Mitigation**: add `pragma ComponentBehavior: Bound` as the first line; no extra `required property` is needed because the delegate already declares `required property string modelData`.

#### [D-046] Unreferenced ids on the deck's Loader, Scope, list, ruler and needle
- **File**: `modules/deck/CommandDeck.qml:15`
- **Category**: A6. Performance & Code Quality
- **Confidence**: 82/100
- **Finding**: `id: deck` (root `Scope`, line 15) and `id: gate` (the gating `Loader`, line 18) are never referenced; the same is true for `id: ruler` and `id: list` in `modules/deck/DeckBlade.qml:21,35` and `id: needle` in `modules/deck/DeckRuler.qml:46`. Unused ids put entries in the component's id table and add duplicate-id risk for future edits; the project's lint does not check this.
- **Trace**: grepped each name across `modules/deck`, `modules/editor`, `modules/dashboard` and `shell.qml`; the only hits are the declaration lines (`ruler`/`list` are used inside their own component files via their internal ids, not the DeckBlade ids).
- **Mitigation**: delete the unused ids; where an id is only kept for debugging, use `objectName` instead.

#### [D-047] Corner preset chips never show as selected
- **File**: `modules/editor/ModuleInspector.qml:226`
- **Category**: A7. Logic & Wiring
- **Confidence**: 92/100
- **Finding**: The CORNERS row passes display labels as the chip identity, but `EditorRow` activates a chip with `modelData.t === row.value`, while `row.value` is the derived geometry string from `insp.shapeName()`. `shapeName(8,0)` returns `"Round 8px"` and `shapeName(0,8)` returns `"Chamfer 8px"`, `shapeName(6,8)` returns `"Fillet 8/6"`, whereas the presets are labelled `"Soft 8"`, `"Chamfer"`, `"Fillet"`. Three of the five presets therefore never highlight, so the row reads as "nothing selected" even though a preset is applied.
- **Trace**: `ModuleInspector.qml:221-227` builds `value: insp.shapeName(cur("cornerRadius"), cur("chamferSize"))` and `options: [{t:"Square"…},{t:"Soft 8"…},{t:"Pill"…},{t:"Chamfer"…},{t:"Fillet"…}]`; `EditorRow.qml:38` compares `modelData.t === row.value`; `ModuleInspector.qml:46` defines `shapeName(r,c)` returning `"Fillet "+c+"/"+r`, `"Chamfer "+c+"px"`, `"Round "+r+"px"`, `"Pill"`, `"Square"`. Square and Pill match by accident only.
- **Mitigation**: Make the active test compare the underlying geometry (radius/chamfer pair) with the preset's `r`/`c` rather than the formatted label — either pass the preset values through `EditorRow.options` and let it take an explicit "selected" predicate, or compute the value string to exactly equal the labels. Keep the descriptive value text separate from the matching key.

#### [D-048] Inspector's "one piece" test ignores the bottom bar's `mode`
- **File**: `modules/editor/ModuleInspector.qml:38`
- **Category**: A7. Logic & Wiring
- **Confidence**: 88/100
- **Finding**: `singleBar` reads only `ShellState.bar(bid).shape`. For the bottom bar the effective shape comes from `mode` (`dock` → `full`, `notched` → `notch`), which `BarGeometry.metrics()` performs, so with `bars.bottom.mode = "dock"` or `"notched"` the bar is genuinely one piece but `singleBar` stays false. The inspector then keeps SPLIT APART enabled and the EDGE/quick-look rows visible, hides the "This bar is one piece…" explanation, and lets the user write `split: true` that `ownsIsland()`/`resolveAttach()` will never honour (because `single` is true there). The bay picker at line 293 has the same fault: it gates on `shape === "notch"`, so a bottom bar in `notched` mode never offers its bays.
- **Trace**: `ModuleInspector.qml:38` `["pill","notch","full"].indexOf(ShellState.bar(bid).shape)`; `bid` is `sel.barId`, which is `"bottom"` for bottom-bar modules (`BarModuleSlot.qml:122`); `services/state/LayoutState.qml:37-49` shows the bottom bar carries `mode` (default `"off"`) plus `shape: "islands"`; `modules/bar/BarGeometry.js:19-26` derives `shape` from `mode` for `bottom` and sets `single` from it; `modules/editor/FrameAttachSection.qml:66/74` uses `placement.bar.single` from that resolver, so the two halves of the UI disagree; `FrameAttachSection.qml:69` itself special-cases `bid === "bottom"` → `.mode`, confirming the author knows the key differs.
- **Mitigation**: Derive `singleBar` (and the bay picker's visibility) from the same resolution used by the frame code — read `mode` for the bottom bar (or call into `BarGeometry.metrics`/`resolveAttach` and use `.bar.single`/`.bar.shape`) instead of `ShellState.bar(bid).shape` alone.

#### [D-049] HerdrRow's right-hand column is top-aligned inside Row positioners
- **File**: `modules/herdr/HerdrRow.qml:76`
- **Category**: A2. Layout & Anchoring
- **Confidence**: 85/100
- **Finding**: Three items in the row's right-hand stack rely on vertical centring inside `Row` positioners, where anchors and `y` are not honoured. Line 76 puts `anchors.verticalCenter: parent.verticalCenter` on the agent-dots `Row`, which is a child of the `side` Row (Qt warns "Cannot specify … verticalCenter … anchors for items inside Row" and ignores it); line 90 does the same for the `+N` label inside that dots Row; line 96 does the same for the age label inside `side`; and line 83 sets `y: (6 - d) / 2` on the dot delegates, which the dots Row overwrites when it positions its children. Result: the dots, the `+N` counter and the age readout sit at the top of the 22/38 px row instead of vertically centred, and two QML warnings are logged per visible row.
- **Trace**: `HerdrRow.qml:70-101` — `Row { id: side }` with children `Row { … anchors.verticalCenter: parent.verticalCenter }`, `HerdrLabel { anchors.verticalCenter: parent.verticalCenter }` (age), and inside the dots Row a Repeater whose delegate sets `y: (6 - d) / 2` plus a `HerdrLabel` with `anchors.verticalCenter`. Positioners set x/y for their children and reject anchors; `HerdrRow.qml:51-68` correctly uses a `Column` with anchors against the parent `Item`, which is legal, so only the two Rows are affected.
- **Mitigation**: Replace the positioner-child centring with layout structure: give `side` a fixed row height and use `anchors.verticalCenter` only on items parented to `HerdrRow` itself, or switch the dots group to a `RowLayout`/`Item` container whose own `anchors.verticalCenter` is set on the `side` Row's parent. Remove the per-delegate `y` and centre the dots by container alignment.

#### [D-050] Popout panel animates width and height, re-laying out the whole body every frame
- **File**: `modules/island/BarPopoutStage.qml:309`
- **Category**: A6. Performance & Code Quality
- **Confidence**: 86/100
- **Finding**: `panel.width` is bound to `root.page.implicitWidth` and `panel.height` to `root.page.implicitHeight`, and both have `Behavior on width` / `Behavior on height` (lines 329-330). Whenever the shown page or its body resizes while the panel is open, the 450 ms `Theme.animPanel` animation re-evaluates `BarPopoutPage` anchors, the Loader/Flickable sizes, `M.clampedCenterX` (panel.x), `M.panelSvg` for `outlineSvg`, and the seam's cut geometry on every frame. Animating width/height is full layout thrash and contradicts the repo motion rule (animate transforms/opacity, never width/height/margins).
- **Trace**: panel 306-330; width/height bindings 309-310; page sizes `modules/island/BarPopoutPage.qml:25-31`; `outlineSvg` 95; `M.clampedCenterX` 311; Behaviors 329-330 enabled when `reveal > 0 && !instant && !reducedMotion`.
- **Mitigation**: Keep the panel at its target size and carry the revealed motion with a `Scale`/`Translate` transform (the stage already has a `Scale`), or snap the size when a page swaps and animate only the reveal transform, so layout runs once per swap instead of once per frame.

#### [D-051] `panelFill` is computed but never used
- **File**: `modules/island/BarPopoutStage.qml:73`
- **Category**: A7. Logic & Wiring
- **Confidence**: 88/100
- **Finding**: `readonly property color panelFill` runs `ShellState.barValue` and the always-true `typeof Theme.popupFill === "function"` ternary (calling `Theme.popupFill`) on every dependency change, but nothing under the root reads it. The panel actually paints from `fillSpec`/`panelSpec`, so the whole legacy fill computation is dead.
- **Trace**: repo-wide grep for `panelFill` returns only this declaration; `PopoutOutline` gets `root.panelSpec` (line 296) and `IslandPopup` keeps its own inline copy; `Theme.popupFill` is a function (Theme.qml:114) so the fallback branch of the ternary can never run.
- **Mitigation**: Delete `panelFill` and its legacy `fillSpec`/`popupFill` fallback; keep `fillSpec`/`panelSpec` as the single fill source.

#### [D-052] `currentHost` is stored but never read
- **File**: `modules/island/BarPopoutStage.qml:191`
- **Category**: A7. Logic & Wiring
- **Confidence**: 82/100
- **Finding**: `show()` assigns `currentHost = host`, but no code reads `currentHost`. The host used for geometry is derived from `currentItem` (`hostBounds`), so the stored host is write-only; it also is not reset in `close()`, so it can hold a stale host object.
- **Trace**: `currentHost` appears only at the property declaration (line 62) and this assignment (line 191); repo-wide grep finds no reader; `close()` (242-245) does not touch it.
- **Mitigation**: Either consume the stored host (e.g. when resolving `syncUiId`/trigger lookups) and clear it in `close()`, or remove the property and the assignment.

#### [D-053] Keyboard selection index drifts from the id-based highlight when the workspace list reorders
- **File**: `modules/herdr/HerdrWorkspacesView.qml:63`
- **Category**: A7. Logic & Wiring
- **Confidence**: 84/100
- **Finding**: The highlight and inspected workspace are tracked by id (`activeWorkspace`, `inspectedWorkspace`), but the keyboard path uses a position `flat[selectedIndex]`. `flat`/`machineGroups` is rebuilt and re-sorted on every HerdrService tick (ranked by state and wait time, idle rows filtered), while `selectedIndex` is only refreshed by `seed()` when it starts inspecting, or by hover/click. After any reorder — exactly when an agent starts needing you — `activate()` (Enter) and `move()` (j/k) act on `flat[selectedIndex]`, which can be a different workspace than the highlighted/inspected one, and j/k resumes from the wrong row.
- **Trace**: `selectedIndex` 14; `move` 57-61; `activate` 62-67; `seed` 69-74 (does not resync when `inspectedWorkspace` exists); `onFlatChanged` 76; `services/HerdrService.qml:300` tick → `recompute`; `services/herdr/HerdrParse.js:86-90` compare and 143/151 sorts.
- **Mitigation**: Resolve `selectedIndex` from `activeWorkspace` via `indexOf` at the start of `move()`/`activate()`/`onFlatChanged`, or make `selectedIndex` a derived value from the inspected workspace id so the keyboard and the highlight cannot diverge.

#### [D-054] `fillSpec` is always an object, so the `_legacy` fill is computed and discarded
- **File**: `modules/island/IslandPopup.qml:52`
- **Category**: A7. Logic & Wiring
- **Confidence**: 82/100
- **Finding**: `outlineFill` computes `_legacy` behind `typeof Theme.popupFill === "function" ? ... : Theme.fill(...)` (always the first branch) and then returns `fillSpec ? fillSpec.start : _legacy`. `fillSpec` is `Theme.barPopoutFill(...)`, which always returns `{ gradient, start, end }`, so the expression always returns `fillSpec.start` and `_legacy` is never used.
- **Trace**: `outlineFill` 48-53; `fillSpec` 46 (`Theme.barPopoutFill`); `services/Theme.qml:148-188` returns an object on every branch; `Theme.popupFill` exists at 114.
- **Mitigation**: Return `fillSpec.start` directly and remove the constant `typeof` test and `_legacy` computation.

#### [D-055] Clipboard rows announce a model field that does not exist
- **File**: `modules/launcher/LauncherWindow.qml:214`
- **Category**: A4. ListView & Delegates
- **Confidence**: 92/100
- **Finding**: The delegate's `Accessible.name` reads `modelData.preview` in clip mode, but clip entries are built as `{ id, raw, text, isImage, imgMeta }` — there is no `preview` role, so every clipboard row is announced as the literal "Clipboard entry" instead of its content. The app branch's `modelData.title` fallback is likewise a role no result defines (apps carry `name`).
- **Trace**: `modules/Launcher.qml:90-103` builds `clipEntries` with `id/raw/text/isImage/imgMeta`; `Launcher.qml:147-205` builds app/smart results with `name/sub/icon/...`; delegate at `LauncherWindow.qml:204-214` reads `preview`/`title`.
- **Mitigation**: use `modelData.text` for the clip branch (and drop the `title` fallback), so screen readers hear the actual clipboard text.

#### [D-056] `cockpit` density is plumbed into three popups that never read it
- **File**: `modules/island/NetBody.qml:15`
- **Category**: A7. Logic & Wiring
- **Confidence**: 88/100
- **Finding**: `NetBody`, `TimeBody` and `PlayerBody` each declare `property bool cockpit`, and both call sites assign it (`NetPopup/TimePopup/PlayerPopup` via `root.cockpit`, and `BarPopoutStage.qml:343-348`), but nothing in these files or in the components they host reads it. The notch ("cockpit") density therefore never changes the network, clock or player popups; only `VolumeBody` actually consumes it (`striped: root.cockpit`).
- **Trace**: grep for `.cockpit`/`cockpit:` across `modules/island`, `modules/connections`, `modules/mixer`, `modules/bento` → only `VolumeBody.qml:47`, `MixerStreamList.qml:126`, plus `ControlsCard`/`BentoViews`/`BentoSlab` for the Bento panel. `ConnWifiList`, `ConnBtList`, `BentoVpnList`, `TimeCalendar`, `TimeStopwatch`, `TimeTimers`, `MediaCard` and `ShardPlayerCard` never read a `cockpit` property.
- **Mitigation**: either wire `cockpit` to something that really changes with density (slider striping, hazard footer, spacing) in those three bodies, or delete the property and its assignments.

#### [D-057] `TimeBody` accepts `popouts` but never uses it
- **File**: `modules/island/TimeBody.qml:11`
- **Category**: A7. Logic & Wiring
- **Confidence**: 90/100
- **Finding**: `BarPopoutStage.qml:343` passes `popouts: root` into `TimeBody`, but no code in `TimeBody` reads `root.popouts` (unlike `NetBody`'s `pin()` and `PlayerBody`/`VolumeBody`'s `setBusy()` calls). The input is dead, so the clock popup has no busy/pin participation although it is constructed as if it did.
- **Trace**: `grep -n popouts modules/island/TimeBody.qml` → declaration only; `BarPopoutStage.qml:343` assigns it; the other three bodies each call `popouts.pin()`/`setBusy()`.
- **Mitigation**: remove the property and the stage assignment, or use it (e.g. pin while a reminder/timer field has focus and the panel would otherwise close).

#### [D-058] `changed()` signals on the four island bodies are never emitted or connected
- **File**: `modules/island/NetBody.qml:24`
- **Category**: A7. Logic & Wiring
- **Confidence**: 86/100
- **Finding**: `NetBody`, `PlayerBody`, `TimeBody` and `VolumeBody` each declare `signal changed()`, but none of them emits it and no consumer connects to it. The page/stage read `panelW`, `title`, `meta`, `metaColor` and `metaCol` as plain properties, so the signal is a no-op API.
- **Trace**: `grep -rn "onChanged:"`/`"\.changed()"` over the tree: the only producer/consumer pair is `BentoControlCenter` (its own `changed()` signal, `BentoControlCenter.qml:114,189` and the Bento cards) — nothing targets these four bodies; `BarPopoutPage.qml:19-22` binds properties directly.
- **Mitigation**: delete the signals, or emit them from the state changes that were meant to trigger a panel relayout/resize.

#### [D-059] Notification summary/body rendered with default AutoText
- **File**: `modules/notif/NotifToasts.qml:170` (summary at :148, action labels at :201)
- **Category**: Performance & Code Quality
- **Confidence**: 86/100
- **Finding**: Toast copy comes straight from a freedesktop notification (`modelData.body`, `modelData.summary`, `actBtn.modelData.label`) and lands in `Text` items that never set `textFormat`, so it defaults to `Text.AutoText`. Every toast therefore runs the rich-text sniffer over untrusted sender strings, and any markup a sender includes (many do even when the capability is not advertised) is rendered as HTML instead of shown literally. `services/NotificationService.qml:132` sets only `bodySupported: true` and never sets `bodyMarkupSupported`, so the service explicitly promises plain bodies while the UI auto-detects markup.
- **Trace**: `NotificationService.onNotification` builds `body: String(n.body || "")` / `summary: String(n.summary || "")`; `NotifToasts` `HudFrame` delegate renders them in `Text { text: toastCard.modelData.body ... }` and `NotifLabel { text: ...summary... }` with no `textFormat`; `NotifLabel.qml` is a bare `Text` subclass with no `textFormat`. Compare `modules/overview/MiniWindow.qml:59` and `DragGhost.qml:71`, which already set `Text.PlainText` for external strings.
- **Mitigation**: Set `textFormat: Text.PlainText` on the toast summary, body, action-label and reply-placeholder texts (or on `NotifLabel` itself), and only opt into `RichText` behind an explicit markup-capability check.

#### [D-060] Notification history text also defaults to AutoText
- **File**: `modules/notif/NotifHistory.qml:250` (summary at :234, action labels at :279)
- **Category**: Performance & Code Quality
- **Confidence**: 84/100
- **Finding**: The history drawer repeats the same pattern: `histCard.modelData.body`, `summary` and action labels are assigned to `Text`/`NotifLabel` without `textFormat`, so untrusted notification markup is parsed and rendered as HTML and every label pays the auto-format detection cost. The plain-text default already used elsewhere in this repo (`MiniWindow.qml:59`) is missing here too.
- **Trace**: `NotificationsDrawer.appGroups` copies snapshots from `NotificationService.activeNotifications` unchanged; `NotifHistory` renders `modelData.body` in `Text` (:250), `summary || appName` in `NotifLabel` (:234) and `hAct.modelData.label` in `NotifLabel` (:279); none sets `textFormat`.
- **Mitigation**: Same as the toasts: force `Text.PlainText` on these body/summary/action strings, ideally at the `NotifLabel` component so all notification text is covered by one change.

#### [D-061] Corner Reactor is never instantiated — the setting that enables it does nothing
- **File**: `modules/reactor/CornerReactor.qml:11`
- **Category**: Logic & Wiring
- **Confidence**: 92/100
- **Finding**: No file under the root creates `CornerReactor` (or references it by path), so the whole reactor subsystem — dial, panel, pin state, Alt+M — never appears. `ShellState.layout.reactor.enabled` is written by `modules/customizer/pen/PenShellCard.qml:51` and `modules/customizer/pen/PenEventsCard.qml:35`, and presets ship a `reactor` block, but nothing reads `enabled`; `ReactorContent` only reads `cfg.corner`/`cfg.size`. The comment in `ReactorState.qml:5` promises `qs ipc call chameleon reactor`, but `shell.qml`'s `IpcHandler` has no `reactor` function. Enabling "Corner reactor" in SYS.CFG is therefore a no-op, and `CornerReactor.toggle()`/`ReactorState` are dead.
- **Trace**: grepped `CornerReactor`/`modules/reactor` (and `"reactor"` in all `*.qml`/`*.js`/`*.json`) over the whole root: only matches are the file itself and comments inside `modules/reactor/`. `shell.qml` loads `DynamicBar`, overlays and panels but no reactor; `IpcHandler` functions listed at `shell.qml:118-194` contain no `reactor`. `PenShellCard`/`PenEventsCard` write `layout.reactor.enabled`; `LayoutState.qml:115` defaults it; no reader found.
- **Mitigation**: Add a per-screen `Variants`/`LazyLoader` host in `shell.qml` gated on `layout.reactor.enabled` (like `DeskPet`/`WindowFocusOverlay`), add the `reactor` IPC function that calls `ReactorState.toggle(focused monitor)`, and have `CornerReactor`/the loader honour `enabled`; otherwise remove the toggle and preset keys so the UI stops promising a dial that cannot appear.

#### [D-062] `SelectionBracket.from` / `.to` are declared but never used
- **File**: `modules/overview/SelectionBracket.qml:9`
- **Category**: Logic & Wiring
- **Confidence**: 90/100
- **Finding**: `property real from` and `property real to` (documented as "target left/right edge") are never read or written anywhere. `place(a, b, snap)` uses its arguments directly, and the single consumer (`OverviewContent.qml:205`) only calls `bracket.place(...)` and sets `height`, `live`, `opacity`. The two properties are leftover state that misleads callers into thinking the bracket can be positioned by assignment.
- **Trace**: grepped `SelectionBracket` (one instantiation, `OverviewContent.qml:205`) and `bracket.`/`sel.from`/`sel.to`; `OverviewContent.qml:52` and `:149` call `place()` with `view.thumbX(...)`; `x`/`width` come from `sa.value`/`sb.value`, never from `from`/`to`.
- **Mitigation**: Delete `from`/`to`, or make `place()` read them (and the consumer assign them) so there is a single source of truth for the target edges.

#### [D-063] Relay bar never requests keyboard focus, so its tab/keys controls are unreachable
- **File**: `modules/relay/RelayBar.qml:23`
- **Category**: A7. Logic & Wiring
- **Confidence**: 82/100
- **Finding**: The layer-shell window sets only `WlrLayershell.namespace` and `WlrLayershell.layer`. Quickshell's `WlrLayershell.keyboardFocus` defaults to `WlrKeyboardFocus.None`, so this surface can never receive keyboard focus. Every keyboard affordance in the bar is therefore dead: `RelayBanks` cells/tags (`activeFocusOnTab`, `Keys.onReturnPressed`/`SpacePressed`), `RelayCentre`'s track (`activeFocusOnTab`, `Keys.onReturnPressed`/`SpacePressed`), the clock/emblem in `RelayWingLeft`, and the volume slider in `RelayCardBody`. Pointer input still works, but Tab navigation, keyboard activation and focus rings never fire.
- **Trace**: Read `RelayBar.qml` (PanelWindow, anchors, mask, layer/namespace only) and `RelayBanks.qml`/`RelayCentre.qml`/`RelayCardBody.qml` (`activeFocusOnTab`, `Keys.on*`). Grepped `WlrLayershell.keyboardFocus` under `modules/relay` — no occurrence. Compared with `modules/cyber/CyberBar.qml:20` and `modules/DynamicBar.qml:347`, both of which set `WlrKeyboardFocus.OnDemand`/`Exclusive`; Quickshell docs confirm the default is `KeyboardFocus.None`.
- **Mitigation**: Add an explicit `WlrLayershell.keyboardFocus` (e.g. `OnDemand`, or gated on a card/keyboard mode like CyberBar does) so the bar's focusable controls are reachable, or remove the keyboard affordances if the bar is deliberately pointer-only.

#### [D-064] Hover-exit hides the holo card even while the readout is keyboard-focused
- **File**: `modules/relay/RelayCentre.qml:56`
- **Category**: A7. Logic & Wiring
- **Confidence**: 84/100
- **Finding**: `track` opens the audio card on `activeFocus` (line 31) and the `MouseArea` opens it on hover, but `onContainsMouseChanged` unconditionally calls `host.hideCard()` when the pointer leaves. Keyboard-focusing the track shows the card, then merely passing the mouse over the track and away schedules `cardKey = ""` 220 ms later, so the card disappears while the track still has active focus. The two handlers disagree about the card's owner; the same pattern exists in the wing readouts (`RelayWingLeft`/`RelayWingRight`) and `RelayRd`.
- **Trace**: Read `RelayCentre.qml` lines 25–31 (`activeFocusOnTab`, `onActiveFocusChanged ? showCard : hideCard`) and 50–57 (`onContainsMouseChanged ? showCard : hideCard`). Grepped the same `onContainsMouseChanged ... hideCard()` pattern in `modules/relay/RelayRd.qml:52`, `RelayWingLeft.qml:100`, `RelayWingRight.qml`. The `RelayCard` `HoverHandler` only keeps the card while the pointer is over the card itself.
- **Mitigation**: Make card visibility a host-level state with an owner (pointer or focused readout) and only hide when neither is active; do not let a pointer-leave cancel a focus-opened card.

#### [D-065] Time card's /proc/uptime is read once and never refreshed
- **File**: `modules/relay/RelayCardBody.qml:44`
- **Category**: A7. Logic & Wiring
- **Confidence**: 85/100
- **Finding**: The Time card reads `/proc/uptime` in a `FileView` with `blockLoading: true` and handles `onLoaded` once. `watchChanges` is not set (Quickshell default `false`) and nothing calls `reload()`, so the `UPTIME` row freezes at the value sampled when the Time card component was first created. Worse, `RelayCard` keeps its `key` ("time") while the card is hidden, so reopening the clock card shows the same stale value instead of a fresh uptime, while DATE/UTC in the same card keep updating from `host.now`.
- **Trace**: Read `RelayCardBody.qml:34-50` (`FileView{path:"/proc/uptime"}` + `onLoaded`); searched the file for `reload`/`Timer` — none. Quickshell `FileView` docs: `watchChanges` defaults to false and must be enabled plus `onFileChanged: reload()`. Grepped `CyberClock.qml:22` and `SystemStats.qml` — every other `/proc` reader calls `reload()` from its timer, confirming procfs needs an explicit reload.
- **Mitigation**: Reload the uptime `FileView` from a 1 s timer while the Time card is visible (or on card/visibility change), as `CyberClock` does, or source uptime from a service property that ticks with `host.now`.

#### [D-066] Delegates and inline Label use outer ids without `ComponentBehavior: Bound`
- **File**: `modules/relay/RelayBanks.qml:19`
- **Category**: A1. Bindings & Properties
- **Confidence**: 82/100
- **Finding**: The file has an inline `component Label` and two `Repeater` delegates that reference outer ids (`root.host`, `root.skewM`, `wsBank.step`, `wsMouse.containsMouse/hoverIdx`) but no `pragma ComponentBehavior: Bound`. Under the current `Unbound` default this works, but it is the exact pattern the pragma exists to make type-safe (and Qt intends `Bound` as the default); qmllint emits the "Set pragma ComponentBehavior: Bound..." info twice for this file. A local property that shadows `root` would silently change these bindings today.
- **Trace**: Read `RelayBanks.qml` lines 19, 32–56, 118–146; no `pragma` in the file. Ran `qmllint modules/relay/RelayBanks.qml`; it reports the outer-id capture at the inline `Label` and at the workspace delegate. Checked `ReactorMain`/`ReactorLyrics`/`ReactorOrbit`, which do declare the pragma.
- **Mitigation**: Add `pragma ComponentBehavior: Bound` at the top of `RelayBanks.qml` (the same-file ids remain accessible), or pass `required property` values into the delegates/inline component.

#### [D-067] RelayTag content overflows its own border
- **File**: `modules/relay/RelayTag.qml:15`
- **Category**: A2. Layout & Anchoring
- **Confidence**: 88/100
- **Finding**: `implicitWidth: row.implicitWidth + 2`, but the content `Row` is positioned at `x: 7` (line 39). The root is therefore 5 px narrower than 7 + row width, and the outlined background `Rectangle { anchors.fill: parent }` (line 30) ends before the key chip. Every tag renders its text/key block past the right border.
- **Trace**: root width (line 15) → background rect anchored to root (lines 30-36) → Row `x: 7` with `implicitWidth` (lines 37-66). Consumers: `modules/relay/RelayBanks.qml:155,156,162,163` (LAUNCH/OVERVIEW/WALLS/AUDIO tags), so the overflow is visible in the shipped relay bar.
- **Mitigation**: account for the left inset when sizing the root (row implicit width plus both paddings), or anchor the Row with symmetric small margins and derive the width from it.

#### [D-068] Procedural wallpaper setting is never rendered
- **File**: `modules/wallpaper/ProceduralWallpaper.qml:8`
- **Category**: A7. Logic & Wiring
- **Confidence**: 90/100
- **Finding**: The header says "shell.qml creates one per screen only while layout.wallProcedural is set", but no file under the root instantiates `ProceduralWallpaper` (or `ProceduralWallpaperContent` outside the pen check tool). `PenWallCard` writes `layout.wallProcedural` / `wallProceduralParams` and promises "Every value redraws live", so the whole procedural-wallpaper control is a no-op at runtime.
- **Trace**: `grep -rn ProceduralWallpaper` → only the component itself plus `tools/pen-wall-check.mjs` (offscreen test); `shell.qml` contains only the `WallpaperTransition` shader LazyLoader (line 90-93) and no per-screen `Variants` for this component. Writing side: `modules/customizer/pen/PenWallCard.qml:11-13,28`, `services/state/LayoutState.qml:116`.
- **Mitigation**: add a `LazyLoader` + `Variants { model: Quickshell.screens }` in `shell.qml`, active while `ShellState.layout.wallProcedural` is non-empty, mirroring the `WallpaperTransition` block.

#### [D-069] Desk HUD toggle and preset have no consumer
- **File**: `modules/relay/RelayDesk.qml:9`
- **Category**: A7. Logic & Wiring
- **Confidence**: 86/100
- **Finding**: The comment documents the `LazyLoader { active: ShellState.layout.deskHud === true; … RelayDesk { … } }` wiring, but `RelayDesk` is not referenced anywhere in the tree. `layout.deskHud` is persisted, toggled from `PenShellCard`, and set `true` by `presets/overcast-relay.json`, yet nothing ever creates the Desk HUD (and `RelayDial`/`RelayRing` have no other consumers either), so the toggle and preset produce no visible change.
- **Trace**: `grep -rn "deskHud"` → `services/state/LayoutState.qml:114`, `modules/customizer/pen/PenShellCard.qml:44-45`, `state/layout.json:158`, `presets/overcast-relay.json:42`; `grep -rn RelayDesk` → only this file and its own comment. `shell.qml` has no `RelayDesk`/`Variants` block.
- **Mitigation**: add the per-screen LazyLoader/Variants gated on `layout.deskHud` in `shell.qml` (and resolve the missing `RelayDeskContent` already reported by qmllint before the module can load at all).

#### [D-070] Escape never closes the stash drawer on open
- **File**: `modules/stash/StashDrawer.qml:65`
- **Category**: A7. Logic & Wiring
- **Confidence**: 88/100
- **Finding**: `Keys.onEscapePressed` is attached to the `ColumnLayout`, but nothing in the drawer takes active focus when it opens (no `focus: true`, no `forceActiveFocus`). The layer surface's `WlrKeyboardFocus.Exclusive` only grabs the keyboard; key events are dropped while `activeFocusItem` is null, so Escape does nothing until the user happens to click the phone field (whose own `onEscapePressed` sets `accepted = false` and lets the event bubble).
- **Trace**: `StashDrawer.qml` has `WlrLayershell.keyboardFocus: Exclusive` (line 43) and the handler at 65, but no focus owner; every comparable panel puts `focus: true` on the element carrying the key handler — `modules/notif/NotifHistory.qml:37`, `modules/PrivacyPanel.qml:118`, `modules/SetupsPanel.qml:89`, `modules/PowerMenu.qml:138`.
- **Mitigation**: give the drawer's root content `focus: true` (or force active focus on open) so the Escape handler is in the focus chain.

#### [D-071] RelayHold loses a refcount when target or key changes
- **File**: `modules/relay/RelayHold.qml:19`
- **Category**: A7. Logic & Wiring
- **Confidence**: 82/100
- **Finding**: `onTargetChanged: sync()` cannot transfer a hold: with `held` already true and `when` true, `sync()` matches neither branch, so the old `target[key]` is never decremented and the new target is never incremented — yet `Component.onDestruction` decrements the *new* target, permanently unbalancing both refcounts. `key` has no change handler at all, so changing it while held has the same effect.
- **Trace**: `sync()` lines 13-17 (`if (when && !held)` / `else if (!when && held)`), handlers 18-19, destructor 21; consumers `modules/relay/RelayBarContent.qml:77-82` set `target`/`key` only at creation, which is why this never shows today.
- **Mitigation**: release against the previously held target/key before acquiring the new one (remember the held pair), or make `target`/`key` creation-only properties and drop the pointless `onTargetChanged`.

#### [D-072] MultiEffect draws a second copy of the palm because the source image stays visible
- **File**: `modules/wallpaper/WallpaperCarousel.qml:182`
- **Category**: Performance & Code Quality
- **Confidence**: 90/100
- **Finding**: `MultiEffect { source: hand; ... }` uses the sibling `Image { id: hand }` (lines 171-180) as its source, but `hand` is never hidden. Qt documents that MultiEffect "renders a new visual item alongside the source item" and that the source must be set `visible: false` (or `opacity: 0`) to avoid rendering it twice. Here the effect mirrors `visible`/`opacity`/geometry of the hand and is drawn at `z: 4` above it (`hand` is `z: 3`), so the 760×640 PNG with alpha is rasterised twice per frame, a proxy `ShaderEffectSource` texture is generated on top, and the hand's alpha is composited twice (0.96 over 0.96 ≈ 0.998) while the colorisation/saturation correction only covers ~96 % of it.
- **Trace**: Followed `source: hand` → `Image { id: hand }` (line 171) with `visible` set by `status === Image.Ready`, not hidden; read the MultiEffect documentation for `source`/the "hide the source item" note. Checked there is no `opacity: 0`/`visible: false` on the Image and no `layer.effect` usage.
- **Mitigation**: Keep `hand` as the texture source but hide it (set `visible: false`, or `opacity: 0` if it must keep receiving input) and let the MultiEffect be the only rendered copy; alternatively move the effect onto `layer.effect` of the hand and drop the separate MultiEffect item.

#### [D-073] Frame-mode border override ignores the persisted active-border key
- **File**: `services/Hypr.qml:338`
- **Category**: Logic & Wiring
- **Confidence**: 96/100
- **Finding**: The guard that is supposed to leave a user-chosen Hyprland active border alone looks up `extra["general:col.active_border"]` (dot after `col`), but the only UI writer of that override, `RuntimeCustomizer.applyHyprBorder()`, persists the key as `general:col:active_border` (colon after `col`) and `Hypr.persist()` stores it verbatim. The lookup therefore never matches, so whenever a frame is active (`overlayRing`), `tree.general.col.active_border` is unconditionally overwritten with `rgba(00000000)`. `state/geometry.json` currently holds `"general:col:active_border": "rgba(ffb4aaed)"` while the generated `~/.config/hypr/chameleon-runtime.lua` contains `active_border = "rgba(00000000)"`, confirming the user's border is silently discarded.
- **Trace**: Read `Hypr.writeRuntimeLua()` (extra merge at 332-337, override at 338), `RuntimeCustomizer.qml:91` (key construction), `Hypr.persist()` (verbatim key storage), and compared `state/geometry.json` with the emitted `chameleon-runtime.lua`.
- **Mitigation**: Use one canonical spelling for this option everywhere; check the same key that `persist` writes (or test the resolved `tree.general.col.active_border`) before forcing the transparent ring. Note the same block also only ever executes on the Lua backend, so on a non-Lua Hyprland the overlay focus ring never suppresses the compositor border at all.

#### [D-074] Lens and Song ID run concurrently and overwrite each other's results
- **File**: `services/CaptureService.qml:173`
- **Category**: Logic & Wiring
- **Confidence**: 85/100
- **Finding**: `songId()` only guards on `songProc.running`, and `readLens()` only on `lensProc.running`; neither stops or defers to the other. Their completion handlers both assign `root.rows` (`songProc.onExited` at 186-196, `lensProc.onExited` at 153-169), and `readLens()`/`lensProc` also rewrite `lensFile`/`lastShot`. Starting Song ID while a Lens OCR/QR read is in flight (or vice versa) leaves whichever process finishes last clobbering the other's rows, and `songId()` clears `lensFile` under the live preview only to have `lensProc` set it again. `clearRows()` checks `!reading && !listening`, showing the two modes are meant to be exclusive, but the start paths never enforce it.
- **Trace**: Followed `Launcher.smart()` (Alt+2 → `LensService.openLens`/`CaptureService.lens`, Alt+3 → `CaptureService.songId`), the two Process exit handlers, `reading`/`listening` flags, and `clearRows()`.
- **Mitigation**: Make the two modes mutually exclusive: refuse or cancel one when the other is active, and have each exit handler only apply its result if its own mode still owns the rows.

#### [D-075] Layout state save failures are silent and drop the pending change
- **File**: `services/ControlCenterService.qml:198`
- **Category**: Logic & Wiring
- **Confidence**: 82/100
- **Finding**: `_writePending()` clears `_layoutDirty` before calling `layoutFile.setText(...)`, and `layoutFile` has neither `onSaved` nor `onSaveFailed`. If the write fails (unreadable directory, disk full, permission change) the edit is gone from memory and never retried. `notesFile` implements exactly the opposite contract — `onSaveFailed` restores `_notesDirty` and surfaces `noteSaveError` — so the two persisted stores disagree on failure handling.
- **Trace**: Read `_writePending()` (198-218), the two FileView declarations (252-295), and confirmed `FileView.saveFailed` exists in the Quickshell Io qmltypes.
- **Mitigation**: Clear the dirty flag only after a successful save (or restore it in `onSaveFailed`), and surface a layout/settings save error the same way notes do.

#### [D-076] Two Herdr service members are written but never read
- **File**: `services/HerdrService.qml:27`, `services/HerdrService.qml:128`
- **Category**: Logic & Wiring
- **Confidence**: 85/100
- **Finding**: `property var machines` is assigned on every `recompute()` (`machines = m.machines`, line 136) but nothing under the root ever reads it, so it is recomputed on every 3 s tick for no consumer. `function fmtAge(ms)` is a wrapper that is never called, internally or externally (`fmtWait` is used by `HerdrModule`/`HerdrRow`, `fmtAge` is not).
- **Trace**: Grepped `HerdrService.machines`, `.machines` across `modules/`, `components/`, `services/`, and `fmtAge` across all QML; only the definitions/assignments match.
- **Mitigation**: Delete `machines` from the state updates (or wire it to the consumer that was intended) and drop `fmtAge` if no UI needs it.

#### [D-077] Cleared lyrics are never refetched after a key change while unobserved
- **File**: `services/LyricsService.qml:24`
- **Category**: Logic & Wiring
- **Confidence**: 88/100
- **Finding**: `onKeyChanged` clears `synced`, `plain` and `index` but leaves `_loadedKey` pointing at the last fetched track. `onWantedChanged` only starts a fetch when `key !== _loadedKey`. If the track changes (or the player stops, making `key` empty) while nobody holds `users`, a later track change back to the last successfully fetched track finds `key === _loadedKey`, starts nothing, and the `synced`/`plain` arrays are still empty — the lyric line/popup stays blank until the track changes again. The 250 ms tick timer cannot recover it either because it requires `synced.length > 0`.
- **Trace**: `onKeyChanged` (24) resets the data but not `_loadedKey`; `_loadedKey` is written only after a successful fetch (54) and read only in `onWantedChanged` (25); the tick timer's `running` guard (63) depends on `synced.length`. No other code repopulates `synced`.
- **Mitigation**: Clear the load marker (or a separate "loaded" flag) together with the data in `onKeyChanged`, or relax `onWantedChanged` so it refetches whenever `wanted` turns on and there is no data (`synced` empty, `plain` empty, `none` false).

#### [D-078] Shader wallpaper transition is torn down by the first screen to finish
- **File**: `services/WallpaperService.qml:272`
- **Category**: A7 Logic & Wiring
- **Confidence**: 88/100
- **Finding**: `shaderJob` is a single global job, but `finishShader()` (which nulls it) is called by every per-screen `WallpaperTransition` after its own animation. The first screen to finish sets `shaderJob = null`, which makes `shell.qml`'s `LazyLoader { active: shaderJob !== null }` inactive and destroys all transition layers mid-animation. On a multi-screen setup with different image-decode times, every slower screen's shader is cut off (and a screen that has not yet started never plays at all).
- **Trace**: `apply()` sets `root.shaderJob` (263) → `shell.qml:90-93` `Variants { model: Quickshell.screens; WallpaperTransition {} }` creates one layer per screen → `WallpaperTransition.qml:30-34` `start()` calls the global `commitShader()` once, `:77` duration is shared → `:82` each instance's `hold` Timer calls `WallpaperService.finishShader()` → `WallpaperService.qml:272` nulls the one shared job.
- **Mitigation**: Make completion per-screen: record each screen name (the layer already has `modelData`) in the job and only clear it once every screen that can play has reported, or move the teardown into one coordinator layer that waits for all screens. Do not let a single screen unilaterally clear the shared job.

#### [D-079] Large image drops are base64-encoded on the GUI thread
- **File**: `services/StashService.qml:40`
- **Category**: A6 Performance & Code Quality
- **Finding**: `encodeImage()` walks the dropped file byte-by-byte (3 bytes per loop iteration) building a base64 string, and `drop()` accepts images up to 20 MB. That is up to ~7 million interpreted iterations plus a ~27 MB string and a `JSON.stringify` of it, all synchronously inside the drop handler, so the whole shell freezes for the duration of the encode.
- **Trace**: `drop()` line 67-68 takes `getDataAsArrayBuffer(type)` with a 20 * 1024 * 1024 limit → `run("add", JSON.stringify([{ kind: type, value: encodeImage(bytes) }]))` (76) → `encodeImage` loop 44-53 with `chunks.join("")` at 55.
- **Mitigation**: Hand the raw bytes to an external helper (e.g. write to a temp file and let `stash-box.py`/`base64` do the encoding), or lower the cap and reject earlier; keep the byte loop off the QML main thread.

#### [D-080] `WallhavenService.total` is stored but never consumed
- **File**: `services/WallhavenService.qml:24`
- **Category**: A7 Logic & Wiring
- **Finding**: `total` is parsed from every search response (`root.total = Number(res.total) || 0`, line 185) but nothing under the root reads it. The Wallhaven bar shows `page / lastPage` instead, so the reported result count is a dead pipeline.
- **Trace**: Grep across the repo for `WallhavenService` shows consumers of `items`, `loading`, `hasMore`, `page`, `lastPage`, `error`, `keyPanelOpen`, `hasApiKey`, `sorting`, `sfw/sketchy/nsfw`, `downloadingId`, but no read of `total`; the only other `total` hits are `UpdatesService.total`.
- **Mitigation**: Surface it where the result count belongs (e.g. the header/`+ MORE` line) or delete the property and its assignment so the service does not carry unused state.

#### [D-081] Pending NSFW intent survives closing the API-key panel
- **File**: `services/WallhavenService.qml:81`
- **Category**: A7 Logic & Wiring
- **Finding**: Clicking NSFW without a key sets `_enableNsfwOnSave = true` and opens the key panel, but that flag is only cleared on a *successful* key save (line 157-158) or `clearApiKey()` (107). If the user dismisses the panel ("CLOSE" only sets `keyPanelOpen = false`), the flag stays set, and the next unrelated key save silently appends NSFW to the purity string.
- **Trace**: Set at 81; consumed at 157-162 (`root.purity = root.purity.slice(0, 2) + "1"`); cleared only at 107 and 158. `modules/wallpaper/WallhavenBar.qml` closes the panel at line 140 and toggles the key panel at 84 without touching the flag; `saveApiKey()` (94-103) does not check how the save was initiated.
- **Mitigation**: Reset `_enableNsfwOnSave` whenever the key panel closes or is opened without the NSFW toggle, and only honour the flag when the save was started from that toggle (pass an intent argument to `saveApiKey`).

#### [D-082] Purity fallback expression cannot vary
- **File**: `services/WallhavenService.qml:89`
- **Category**: A7 Logic & Wiring
- **Finding**: The fallback for `next === "000"` reads as three different outcomes but always resolves to `"100"`: inside that branch all chars are `"0"`, so `chars[0] === "1"` is impossible, and `"1" + next.slice(1)` on `"000"` is also `"100"`. The middle branch and the slice are dead.
- **Trace**: `next` is built from `chars` at 86-89; the guard is only entered when the joined string is `"000"`, i.e. `chars[0]`, `chars[1]`, `chars[2]` are all `"0"`.
- **Mitigation**: Collapse the expression to the single intended rule (`next = "100"`), or, if the intent was to preserve a different purity, base the decision on the pre-toggle values instead of the already-zeroed chars.

#### [D-083] Panel preview process closes make-panels.sh's stdout and fails on its success line
- **File**: `services/WallpaperStudioService.qml:308`
- **Category**: Logic & Wiring
- **Confidence**: 88/100
- **Finding**: `previewProc` declares neither `stdout` nor `stderr`, so Quickshell calls `QProcess::closeReadChannel` for both when the process starts (`src/io/process.cpp`, `startProcessIfReady`). `tools/make-panels.sh` prints `Created <mode> panel …` to stdout after composing (`tools/make-panels.sh:172`) and writes its errors to stderr. With both read ends closed the child gets EPIPE/SIGPIPE (the Python heredoc raises BrokenPipeError), so it exits non-zero. `previewProc.onExited` assigns `panelPreviewPath` only when `code === 0`, so the preview JPEG is never published, `panelPreviewRunning` silently flips back, and no error is reported.
- **Trace**: `renderPanelPreview` (75-86) builds the command and starts `previewProc` (308-322); `make-panels.sh:165-172` runs magick then prints; Quickshell closes unread channels on start; `modules/wallpaper/StudioInspector.qml:190-214` requires a non-empty `panelPreviewPath` to show anything.
- **Mitigation**: give `previewProc` a `stdout` parser (empty `SplitParser {}` is enough) and a `stderr` collector wired into `statusLine`, or make the tool log to stderr instead of stdout; treat the produced file as success rather than relying on exit code alone.

#### [D-084] A tool that fails to start leaves busy/scanning/preview flags stuck forever
- **File**: `services/WallpaperStudioService.qml:323`
- **Category**: Logic & Wiring
- **Confidence**: 84/100
- **Finding**: Every action clears its flag only from `onExited`, but Quickshell's `Process` emits `exited` only from `QProcess::finished`; on `FailedToStart` it emits `runningChanged` alone (`src/io/process.cpp`, `onErrorOccurred`) and no `exited`. Nothing here handles `onRunningChanged` or the failed-start case. `runGalleryDl` invokes `gallery-dl` directly (an optional external binary); when it is absent, `jobProc` never exits, so `busy` stays true with `busyAction` = "gallery" and every guarded action (check, upscale, panels, import, index) returns early for the rest of the session. The same leak applies to `scanProc.scanning`, `panelPreviewRunning`, and `dropScanProc.pending`/`running` when python or a tool script is missing.
- **Trace**: `runGalleryDl` 222-228 sets `busy` before `jobProc.running`; `jobProc.onExited` 328-334 is the only place clearing `busy`; guards at 181, 191, 201, 211, 224, 230; `scan()` 134-140 sets `scanning`; `renderPanelPreview` 81 sets `panelPreviewRunning`.
- **Mitigation**: add `onRunningChanged`/failed-start handling that clears the flag, resets `busyAction`/`progress`, and reports "tool not found"; probe the binary before starting.

#### [D-085] Plain-object key map lets prototype-named SSIDs skip removal
- **File**: `modules/connections/NetListSync.js:12`
- **Category**: JS reliability
- **Confidence**: 80/100
- **Finding**: `wanted` is a bare `{}`. For a key such as `"constructor"`, `"toString"` or `"__proto__"`, `wanted[key]` is already truthy from `Object.prototype`, so the "gone rows first" pass at line 15 never removes it. Failing input verified: `plan(["constructor","a"], ["a"])` returns only `[{op:"move",from:1,to:0}]`; `apply()` yields `["a","constructor"]`, which is not the requested new list. The QML applier therefore leaves a phantom Wi-Fi row that survives every scan.
- **Trace**: `plan` → `const wanted = {}` (12) → `wanted[next[i]] = true` (13) → `if (!wanted[cur[i]])` (15); reference `apply` (27–35).
- **Mitigation**: Use a `Set`, `Object.create(null)`, or `Object.prototype.hasOwnProperty.call(wanted, key)` before treating an entry as present.

#### [D-086] Wi-Fi list map keyed by SSID drops or corrupts prototype-named networks
- **File**: `services/net/NetParse.js:93`
- **Category**: JS reliability
- **Confidence**: 80/100
- **Finding**: `bySsid = {}` is indexed with the SSID (104/106). For an inactive AP named `"constructor"` or `"toString"`, `prev` is an inherited `Object.prototype` function, so `prev.active` is `undefined` and `sig > prev.signal` is false; the line is skipped and the network never reaches `Object.keys(bySsid)`. For `"__proto__"`, `bySsid["__proto__"] = {...}` sets the map's prototype instead of creating an enumerable key, so the network is also missing (and its `saved` lookup returns a function). SSIDs are external, attacker-controllable input. Verified: `wifiList(" :constructor:50:WPA2\n :toString:60:WPA2\n :__proto__:70:WPA2\n *:normal:80:WPA2", {})` returns only `normal`.
- **Trace**: `wifiList` → `bySsid[name]` (104) → assignment (106) → `Object.keys(bySsid).map(...)` (116); caller `NetworkService._parseWifiList` → `root.networks`.
- **Mitigation**: Use `Object.create(null)`/`Map` for `bySsid`, and only treat a name as seen when it is an own enumerable key.

#### [D-087] `checkKey` throws a TypeError for keys that collide with `Object.prototype`
- **File**: `services/state/StateValidator.js:52`
- **Category**: JS reliability
- **Confidence**: 85/100
- **Finding**: `ranges[key]` and `enums[key]` (52, 57) are plain-object lookups. A key of `"toString"`, `"valueOf"`, `"hasOwnProperty"`, etc. resolves to an inherited function, which is truthy; with a numeric value the `ranges` check passes (`typeof value === "number"`) and the `enums` branch then evaluates `e.join("|")` on a function at line 59 → `TypeError: e.join is not a function`. This breaks the function's documented contract ("returns '' or an 'ERR: …' string"). Verified reachable from `TokensApply.plan('{"layout":{"toString":5}}', "all")`, which throws out of the QML handler instead of returning `{ error }`.
- **Trace**: `TokensApply.plan` → `V.checkValue` → `_walk` → `checkKey` (52–59); `ShellState.setModuleMany` (ShellState.qml:186) → `V.checkPatch` → `_walk("layout", k, …)`; IPC `set` is protected only by the try/catch in `shell.write`.
- **Mitigation**: Look up `ranges`/`enums` with `Object.prototype.hasOwnProperty.call(...)` and treat inherited members as absent; build the enum error message only after confirming the entry is an array.

#### [D-088] Cyber clock day-of-year is one day behind during DST
- **File**: `modules/cyber/CyberMath.js:73`
- **Category**: JS reliability
- **Confidence**: 78/100
- **Finding**: `doy = floor((d - new Date(y,0,0)) / 864e5)` subtracts two local midnights over a fixed 24 h day. In a DST zone, after spring-forward the elapsed time is one hour short, so during the first hour after local midnight the result is one less than the calendar day. Verified with `TZ=Europe/Madrid`: `2026-07-15T00:30` → `195` (calendar day is 196), while `02:00` → 196. `clockParts(0, now).d` is rendered by `modules/cyber/CyberClock.qml:57`, and `now` ticks every second. `modules/relay/RelayGeom.js:72` has the same formula (currently unused).
- **Trace**: `clockParts` mode 0 → `new Date(d.getFullYear(), 0, 0)` (73) → `parts.d` binding in `CyberClock.qml`.
- **Mitigation**: Compute day-of-year from UTC parts, e.g. `Math.floor((Date.UTC(y, m, day) - Date.UTC(y, 0, 0)) / 864e5)`, or derive it by walking `getDate()`.

#### [D-089] Validator accepts non-object/non-array containers; a string `notches` breaks a QML binding
- **File**: `services/state/StateValidator.js:65`
- **Category**: JS reliability
- **Confidence**: 72/100
- **Finding**: `checkValue`/`_walk` type-check only leaf keys present in `ranges`/`enums`; any other key accepts any JSON type. Verified: `checkValue("layout","bars",{top:{shape:"notch",notches:"x"}})` returns `""`. A Tokens-editor paste of `{"layout":{"bars":{"top":{"notches":"x"}}}}` is therefore accepted and deep-merged over the live layout; with the top bar's existing `shape:"notch"`, `ShellState.topBarReservedHeight` then evaluates `b.notches.reduce(...)` (ShellState.qml:132–133) on a string → `TypeError: b.notches.reduce is not a function` inside a property binding. The same gap lets `bars` be replaced by a string.
- **Trace**: `TokensApply.plan` → `V.checkValue`/`_walk` (65–79); `ShellState.set`/`setModuleMany`; `ShellState.topBarReservedHeight` binding.
- **Mitigation**: Validate container shapes for known keys (e.g. `bars` must be an object, each bar's `notches`/`left`/`center`/`right`/`top`/`bottom` must be arrays) and reject writes that replace an object with a non-object.
