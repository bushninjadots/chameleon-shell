# Chameleon Shell — Autonomous Deployment & Architectural Lock-In Protocol

> **ATTENTION AI CODING AGENT (Claude Code / Antigravity / opencode):**
> The user has handed you this complete refactored archive and instructed you to execute everything in this file **literally and completely**. Do not skip any step, do not ask unnecessary questions, and verify every step before reporting completion.

---

## Phase 1 — Safe Backup & Deployment to `~/.config/quickshell/chameleon`

1. **Preserve Live User State:**
   Before modifying `~/.config/quickshell/chameleon`, back up any existing runtime state files so the user's saved theme, layout, or launcher history are never lost:
   ```bash
   mkdir -p /tmp/chameleon-backup-$(date +%s)
   cp -rn ~/.config/quickshell/chameleon/state /tmp/chameleon-backup-$(date +%s)/ 2>/dev/null || true
   ```
2. **Sync All Refactored Files Into `~/.config/quickshell/chameleon`:**
   Copy/rsync the entire contents of this unpacked `chameleon-shell-main/` directory into `~/.config/quickshell/chameleon/` (preserving the user's existing `state/*.json` files):
   ```bash
   rsync -av --exclude='state/' ./ ~/.config/quickshell/chameleon/
   ```
3. **Set Executable Permissions on All `tools/` Scripts:**
   ```bash
   chmod +x ~/.config/quickshell/chameleon/tools/*.sh ~/.config/quickshell/chameleon/tools/*.py
   ```

---

## Phase 2 — Live Verification & Smoke Test

4. **Verify Zero QML Syntax, Import, or Runtime Errors:**
   - Check if `chameleon.service` is active (`systemctl --user is-active chameleon.service`).
   - Run a live test launch or restart (`systemctl --user restart chameleon.service` or `qs -p ~/.config/quickshell/chameleon`) and inspect logs/stderr (`journalctl --user -u chameleon.service -n 40 --no-pager` or process output) to verify:
     - `ShellState` loads `services/state/{ThemeState,GeometryState,LayoutState,HudState}.qml` and `StateHelpers.js` cleanly.
     - `Hypr.qml` connects to Hyprland IPC (`tools/hypr-query.sh`) and `WindowFocusOverlay` / `WorkspaceMatrixWidget` receive `windowsUpdated()`.
     - `ScreenBezelLayer.qml` (`QtQuick.Shapes`) and `DotMatrixText.qml` (`Repeater`) render without warnings.
     - `DynamicBar.qml`, `CornerArcWidget.qml`, `RadialHub.qml`, and `RuntimeCustomizer.qml` load all modular sub-components cleanly.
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
