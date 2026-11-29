# Chameleon Shell — Autonomous Deployment & Architectural Lock-In Protocol

> This note records the original archive import and verification. The numbered phases describe that import. For current project guidance, see [AGENTS.md](AGENTS.md) and [ARCHITECTURE.md](ARCHITECTURE.md).

---

## Phase 1 — Safe Backup & Deployment to `~/.config/quickshell/chameleon`

1. **Preserve Live User State (one timestamp, one folder):**
   ```bash
   BK="$HOME/.local/state/chameleon-backup-$(date +%Y%m%d-%H%M%S)"
   mkdir -p "$BK" && cp -a ~/.config/quickshell/chameleon/state "$BK"/ 2>/dev/null || true
   ```
   (The old snippet called `date +%s` twice, so the copy could target a folder that was never created, and `/tmp` is wiped on reboot.)
2. **Deploy through git, not rsync:** `~/.config/quickshell/chameleon` is the git checkout and `state/*.json` is gitignored, so state is never touched.
   ```bash
   cd ~/.config/quickshell/chameleon
   git status --short            # must be clean; commit or stash local edits first
   git switch -c refactor/zip-waves
   git am ~/Downloads/chameleon-zip-waves.mbox      # 2 commits: zip as delivered + load-blocker fixes
   ```
   Rollback is `git switch main` and a shell restart.
3. **Executable bits** are committed in git (`tools/*.sh`, `tools/*.py`); only re-run `chmod +x tools/*.sh tools/*.py` if a checkout lost them.

---

## Phase 2 — Live Verification & Smoke Test

4. **Verify Zero QML Syntax, Import, or Runtime Errors:**
   - Check if `chameleon.service` is active (`systemctl --user is-active chameleon.service`).
   - Run a live test launch or restart (`systemctl --user restart chameleon.service` or `qs -p ~/.config/quickshell/chameleon`) and inspect logs/stderr (`journalctl --user -u chameleon.service -n 40 --no-pager` or process output) to verify:
     - `ShellState` loads `services/state/{ThemeState,GeometryState,LayoutState,HudState}.qml` and `StateHelpers.js` cleanly.
     - `Hypr.qml` connects to Hyprland IPC (`tools/hypr-query.sh`) and `WindowFocusOverlay` / `WorkspaceMatrixWidget` receive `windowsUpdated()`.
     - `ScreenBezelLayer.qml` (`QtQuick.Shapes`) renders without warnings.
     - `DynamicBar.qml` and `RuntimeCustomizer.qml` load all modular sub-components cleanly.
   - If any QML path, import, or permission error appears, fix it immediately while strictly obeying `ARCHITECTURE.md`.

---

## Phase 3 — Permanent Architectural Guardrails (Never Drift)

5. **Lock In `ARCHITECTURE.md` and `AGENTS.md`:**
   - Confirm that `ARCHITECTURE.md`, `DESIGN.md`, `PRODUCT.md`, and `AGENTS.md` are all present in `~/.config/quickshell/chameleon/`.
   - From this moment onward, on **every** future prompt in this workspace:
     1. Read `ARCHITECTURE.md`, `DESIGN.md`, `PRODUCT.md`, and `AGENTS.md` in full before editing or creating any file.
     2. Enforce all Folder Boundaries (`services/`, `components/`, `modules/`, `tools/`, `lock/`) and File Size Ceilings (`≤ 300–350 lines` per standard QML file).
     3. Never write inline `sh -c` strings or inline Python scripts in QML—always use argument arrays calling `tools/*.sh` or `tools/*.py`.
     4. Never hardcode hex colors outside `Theme.qml`, `ThemeState.qml`, and `presets/*.json`.

---

## Appendix — Complete Log of Refactors Already Applied in This Archive

The appendix describes the archive at import time. The rectilinear-only refactor in `69876f3` later removed `modules/RadialHub.qml`, `modules/CornerArcWidget.qml`, `modules/radial/`, `components/radial/`, `DotMatrixText.qml`, and the `WeatherService`, `FolderService`, and `GitHubService` singletons. References below describe their former implementation.

### Wave 1 — State & Persistence Modularization
- **Decomposed `services/ShellState.qml` (562L → 268L):** Extracted default schemas and tier resolution into focused state slices under `services/state/` (`ThemeState.qml`, `GeometryState.qml`, `LayoutState.qml`, `HudState.qml`) plus recursive `clone()`/`merge()` in `services/state/StateHelpers.js` (replacing `JSON.parse(JSON.stringify(...))`).
- **Preserved 100% of `ShellState`'s Public API:** All properties and methods (`resolve()`, `barValue()`, `sourceOf()`, `set()`, `setModule()`, `applyPreset()`, `resetSafe()`) behave identically.
- **Hardened Corrupt-JSON Backup & Alerting:** Replaced `sh -c` in `ShellState.parse()` with direct `cp` and `notify-send` argument arrays.

### Wave 2 — Security & Compositor IPC Hardening
- **Eliminated Inline Python & `sh -c` Strings in QML:**
  - Extracted inline Python from `FolderService.qml` and `GitHubService.qml` into `tools/scan-folders.py` and `tools/poll-github.py`.
  - Replaced `sh -c` interpolation in `WallpaperService.qml`, `NetworkService.qml`, `Launcher.qml`, `CaptureToast.qml`, and `RuntimeCustomizer.qml` with direct argument arrays calling `tools/apply-wallpaper.sh`, `tools/wall-probe.sh`, `tools/net-probe.sh`, `tools/clip-action.sh`, `tools/edit-capture.sh`, and `tools/hypr-query.sh`.
- **Consolidated Hyprland IPC:** Centralized `activeWorkspace`, `activeWindow`, `clients`, and `windowsUpdated()` inside `services/Hypr.qml`, removing duplicate `hyprctl` polling processes from `WindowFocusOverlay.qml` and `WorkspaceMatrixWidget.qml`.

### Wave 3 — GPU Scenegraph Migration, Token Scrub & UI Decomposition
- **GPU Shapes & Repeaters:** Migrated `modules/ScreenBezelLayer.qml` from CPU `Canvas` to GPU `QtQuick.Shapes` (`CurveRenderer` + `OddEvenFill`) and `components/DotMatrixText.qml` from CPU `Canvas` to declarative `Repeater` items.
- **Token Centralization:** Moved inline rainbow gradient hex stops in `components/ParametricSlider.qml` into `Theme.hueColors` in `services/Theme.qml`.
- **Decomposed Monolithic UI Files:**
  - `modules/customizer/BarDecalsTab.qml` (638L → 164L) → `BarMotionCard.qml`, `ModuleListCard.qml`, `DecalsFxCard.qml`.
  - `modules/CornerArcWidget.qml` (849L → 462L) → `modules/arc/ArcCompositeFace.qml`, `ArcChronoFace.qml`, `ArcMediaCalNotifFaces.qml`.
  - `modules/DynamicBar.qml` (886L → 713L) → `modules/bar/BarModuleSlot.qml`, `BarRulerOverlay.qml`.
  - `modules/RadialHub.qml` (1,099L → 745L) → `modules/radial/RadialHudBackdrop.qml`, `RadialCalloutOverlay.qml`.

### Wave 4 — Impeccable Operate-Mode Polish, Contrast & Design Codification
- **Codified `DESIGN.md` & `PRODUCT.md`:** Documented the Operate-mode surface contract, `Theme.*` color ladder, `sizeXs–Xl` typographic scale, chamfer clamping, GPU-first geometry rules, and anti-AI-slop guardrails.
- **Eliminated Remaining `sh -c` Pipelines:** Extracted `SystemStats.qml` hwmon probe and `WeatherService.qml` Open-Meteo fetch into `tools/hwmon-probe.sh` and `tools/weather-fetch.sh`, and converted `lock/shell.qml` to a direct argument array.
- **WCAG Contrast Upgrade (`Theme.muted` → `Theme.textSecondary`):** Promoted interactive chips, close buttons, and secondary action labels in `Launcher.qml`, `LiveBarEditor.qml`, `ConnectionsDrawer.qml`, `NotificationsDrawer.qml`, `TacticalIsland.qml`, and `PowerMenu.qml` from passive muted gray (`~4.3:1`) to `Theme.textSecondary` (`~9.8:1`).
- **Reduced-Motion Parity (`Theme.animMs`):** Added `Theme.reducedMotion` and `Theme.animMs(ms)` in `services/Theme.qml` and wired all 11 animated QML components/modules (`AdaptiveContainer`, `SegmentedMeter`, `TacticalToggle`, `CornerArcWidget`, `DecalLayer`, `DynamicBar`, `HudFramesLayer`, `WallpaperSwitcher`, `WindowFocusOverlay`, `ExpanderModule`, `WorkspacesModule`) to respect reduced-motion preferences with `Easing.OutCubic`.

### Wave 5 — Load-Blocker Fixes & Contract Gaps (reviewed against live `def7172`)
- **Fixed 5 files that did not parse** (the bar, radial hub and customizer could not load): stray closing braces in `modules/bar/BarModuleSlot.qml`, `modules/bar/BarRulerOverlay.qml`, `modules/customizer/ModuleListCard.qml`, `modules/radial/RadialCalloutOverlay.qml`; the quadrant-tab `Repeater` was split across `RadialHub.qml` and `RadialCalloutOverlay.qml` and is now whole in the overlay.
- **Fixed wrong relative imports** in `modules/radial/*.qml` (`../components/radial/` → `../../components/radial/`).
- **Removed the last `bash -c`** (`AudioService` cava): static `tools/cava-raw.conf` passed with `cava -p`.
- **`tools/hypr-query.sh`** always emits `\n---\n` between `hyprctl -j` outputs, so `split("\n---\n")` in `Hypr.qml` / `RuntimeCustomizer.qml` cannot collapse when a JSON block lacks a trailing newline.
- **One tool path convention:** `SystemStats` and `WeatherService` use `Quickshell.shellDir + "/tools/…"` like every other service.
- **Lock follows the live theme:** `lock/shell.qml` reads `state/theme.json` relative to its own folder and applies Matugen colors when `theme.source === "matugen"`; `tools/lock.sh` resolves `lock/shell.qml` from its own location instead of a hardcoded `~/.config` path.
- **Failed bar modules stay visible** as an amber `[!] KEY` tag instead of vanishing; the warning log now names the source file.
- Parse-checked every QML file (`qmlformat`), every shell script (`bash -n`) and every Python tool (`py_compile`).


### Wave 6 — Remaining Contract Gaps
- **Refcounted Hyprland window feed:** `Hypr.windowUsers` / `Hypr.windowsWanted`. `hyprctl` window queries run only while `WindowFocusOverlay` has a frame mode on or the HUD.05 `WorkspaceMatrixWidget` is shown; with both off, window events spawn nothing.
- **Lock applies the theme's HSL shift** (hue/saturation on signal + nominal, contrast on all tokens), so the lock matches the shell exactly in static, Matugen and shifted modes.
- **`tools/edit-capture.sh`** sends a notification and exits 1 when satty is missing instead of silently doing nothing.
- File Size Ceilings: closed in Wave 7.

### Wave 7 — File Size Ceilings Closed (every file now within `ARCHITECTURE.md` §2)
| File | Before → After | Moved to |
| :--- | :--- | :--- |
| `services/NetworkService.qml` | 497 → 338 | `services/net/NetParse.js` (pure nmcli / bluetoothctl / `/proc/net/dev` parsers, unit-tested) |
| `modules/RadialHub.qml` | 740 → 626 | `modules/radial/RadialItems.js` (search + per-quadrant item builders, unit-tested; services passed in so bindings stay live) |
| `modules/ConnectionsDrawer.qml` | 585 → 243 | `modules/connections/{ConnWifiList,ConnBtList,ConnLabel,ConnSectionHeader,ConnSignalBars}.qml` |
| `modules/Launcher.qml` | 551 → 234 | `modules/launcher/{LauncherWindow,LauncherLabel}.qml` (window exposes `searchField` / `resultList`) |
| `modules/NotificationsDrawer.qml` | 538 → 45 | `modules/notif/{NotifToasts,NotifHistory,NotifLabel}.qml` |
| `modules/LiveBarEditor.qml` | 536 → 150 | `modules/editor/{ModuleInspector,EditorLabel,EditorChip,EditorRow}.qml` |
| `modules/DecalLayer.qml` | 481 → 326 | `modules/decals/{DecalTopLeft,DecalTopRight,DecalText}.qml` |
| `modules/MixerDrawer.qml` | 385 → 233 | `modules/mixer/{MixerStreamList,MixerLabel,MixerSectionHeader}.qml` |
| `modules/HudFramesLayer.qml` | 367 → 345 | `modules/hud/{HudText,HudMicroGauge}.qml` |
| `modules/hud/OpticalGaugeWidget.qml` | 358 → 349 | `modules/hud/GaugeMono.qml` |

Extraction contract used for every split: the moved subtree becomes the new file's root with one `required property var <host>`; `root.`/`pop.`/`win.` references become `<host>.`; the instance in the parent keeps the subtree's original `id`. Checked per split: brace balance, `qmlformat` parse, no parent-only ids used in the child, no child ids used by the parent, `qmllint` unqualified-name scan.

### Wave 8 — Review Fixes & Smoke Test
- **Review fixes:** an unreadable `nmcli general status` keeps the last Wi-Fi state and SSID (live behavior); a second screen's `WindowFocusOverlay` syncs from the shared Hyprland feed as soon as it takes a ref; `WallpaperService` header docs restored.
- **Verified unchanged:** every `ShellState` default (theme, geometry, layout, hud, decals, radial, hypr) is value-identical to live `def7172`; the GitHub poller in `tools/poll-github.py` matches the old inline Python line for line; no file outside the edited ones used a removed root member.
- **`tools/smoke.sh [--lock]`:** stops `chameleon.service`, starts the shell, opens and closes every IPC surface (launcher, clipboard, notifications, edit mode, tactical island, radial hub, wallpapers, keys, privacy, setups, power, all six SYS.CFG tabs), optionally previews the lock, greps the log for QML errors grouped by step, then restores the service. Never writes state.

