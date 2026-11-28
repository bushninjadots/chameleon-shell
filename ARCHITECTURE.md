# Chameleon Shell — Architectural Blueprint & Coding Standards

> **SINGLE SOURCE OF TRUTH FOR ALL AGENTS (Claude Code, Antigravity, opencode)**
> Read this file alongside `AGENTS.md` before planning, creating, or modifying any file.
> When visual design questions arise, `design/chameleon.fig` and `design/screens/slice-01..06` win.

---

## 1. Subsystem Architectural Audit & Industry Benchmark

| Subsystem | Current Implementation & Architecture | Pain Points / Tech Debt Resolved | Target Architecture & Tools | Industry Reference & Justification |
| :--- | :--- | :--- | :--- | :--- |
| **Entry & IPC Router** | `shell.qml` (176L) — `ShellRoot` with multi-monitor `Variants` (`Quickshell.screens`) + `IpcHandler` (`chameleon`) & `RuntimeCustomizer` (`cfg`). | Clean entry point; manages bezel/HUD perimeter gap sync on startup/destruction. | Keep `shell.qml` ≤ 200L as pure composition root; route all compositor actions via `services/Hypr.qml`. | **Quickshell `ShellRoot` + `Variants` Pattern** — Isolates per-monitor Wayland surfaces while keeping global IPC singletons deterministic. |
| **State & Persistence Engine** | `services/ShellState.qml` (268L facade) + `services/state/{ThemeState,GeometryState,LayoutState,HudState}.qml` + `StateHelpers.js`. | Previously a 562L monolith using `JSON.parse(JSON.stringify(...))` deep cloning and `sh -c` `notify-send` calls. | **Modular State Slices + Recursive Clone/Merge** with 200ms debounced atomic `FileView` writes and 3-tier inheritance (`module -> bar -> global`). | **Redux/Pinia-style Sliced Reactive Store** — Prevents cross-domain binding invalidations and eliminates main-thread JSON serialization spikes. |
| **Design Token & Matugen Pipeline** | `services/Theme.qml` (116L) + `matugen/{chameleon.json,hypr-colors.lua,kitty.conf}` + `presets/*.json` (9 profiles). | Previously had inline rainbow hex stops in `ParametricSlider.qml` and `#hex` doc notes in `Module.qml`. | Centralized `Theme.*` tokens, `Theme.hueColors`, and HSL runtime color-shift helpers; zero inline hex in UI components. | **W3C Design Tokens + Material You (Matugen)** — Guarantees strict contrast, dynamic wallpaper adaptation, and instant preset morphing without restarts. |
| **Compositor Bridge (Hyprland)** | `services/Hypr.qml` (407L) + `tools/hypr-query.sh` — Dual-mode Hyprland 0.55+/0.57+ Lua (`hl.config` / `hyprctl eval`) & classic `hyprlang` engine + atomic `chameleon-runtime.lua`. | Previously duplicated `hyprctl` JSON queries across `WindowFocusOverlay.qml`, `WorkspaceMatrixWidget.qml`, and `RuntimeCustomizer.qml`. | **Single Source of Truth Compositor Service** — `Hypr.qml` owns all `hyprctl` queries and emits `windowsUpdated()` to overlays/widgets. | **Wayland Compositor IPC Facade** — Halves subprocess spawns during rapid window focus/move events on Hyprland. |
| **Parametric Geometry & GPU Shapes** | `components/Geometry.js` (170L) + `AdaptiveContainer.qml` (179L) + `ScreenBezelLayer.qml` + `DotMatrixText.qml`. | `ScreenBezelLayer.qml` and `DotMatrixText.qml` previously used CPU 2D `Canvas` rendering (`destination-out` compositing). | **GPU Scenegraph Vector & Instanced Primitives** — `QtQuick.Shapes` (`CurveRenderer` + `OddEvenFill`) and declarative `Repeater` items. | **Qt6 Scenegraph `CurveRenderer` (GPU SDF/Curve Rasterization)** — Offloads anti-aliased paths and bezels to the GPU with zero main-thread CPU redraw cost. |
| **Top & Bottom Parametric Bars** | `modules/DynamicBar.qml` (713L) + `modules/bar/{BarModuleSlot,BarRulerOverlay,WorkspacesModule,ClockModule,NetModule,VolumeModule,ExpanderModule,...}.qml` (20 files). | Previously an 886L monolith with inline `ModuleSlot` and `rulerBar` definitions. | Modular bar shell delegating isolated module loading to `BarModuleSlot.qml` and bottom vernier strip to `BarRulerOverlay.qml`. | **Slot-Based Micro-Frontend Shell Pattern** — Isolates module failures via `Loader` boundaries and enables live drag-and-drop reordering. |
| **Radial Orbital Hub (CHAM-20)** | `modules/RadialHub.qml` + `modules/radial/{RadialHudBackdrop,RadialCalloutOverlay}.qml` + `components/radial/{polarMath,polarMotion,polarPaint}.mjs`. | Previously a 1,099L single QML file mixing kinetic physics, backdrop grid, callout pills, and center hub UI. | **Headless JS Physics/Math + Layered Canvas + Declarative Overlays** — Pure `.mjs` solvers (`polarMath`, `polarMotion`, `polarPaint`) paired with modular QML overlays. | **Immediate-Mode Canvas + Retained QML Hybrid** — Keeps 60fps spring-damper dislocation and 120-bin 360° audio rendering crisp while preserving accessible QML hit-targets. |
| **Corner Arc Hardware Dial** | `modules/CornerArcWidget.qml` (462L) + `modules/arc/{ArcCompositeFace,ArcChronoFace,ArcMediaCalNotifFaces}.qml`. | Previously an 849L monolith containing all 5 instrument faces inline. | **Quarter-Circle Host + Modular Face Views** — `CornerArcWidget.qml` manages dwell/retract physics & quarter-circle arc; faces live in `modules/arc/`. | **View-State Multiplexer Pattern** — Keeps each instrument face (`Composite`, `Chrono`, `Vinyl`, `Calendar`, `Notifications`) independently maintainable. |
| **Live Customizer (`SYS.CFG`)** | `modules/RuntimeCustomizer.qml` (259L) + `modules/customizer/{BarDecalsTab,BarMotionCard,ModuleListCard,DecalsFxCard,GeometryTab,ThemeTab,FramesTab,HyprTab,RadialHubTab}.qml`. | `BarDecalsTab.qml` was previously 638L with deeply nested expander and module override editors. | **Tabbed Inspector with 10s Auto-Revert Safety Net** — Sub-cards under `modules/customizer/` bound to `ShellState` with `snapshot` rollback. | **Transactional Configuration UI** — Prevents unrecoverable UI states (e.g. invisible bars or zero opacity) via automatic 10-second rollback. |
| **System Telemetry & External Tools** | `NetworkService.qml`, `WallpaperService.qml`, `FolderService.qml`, `GitHubService.qml`, `AudioService.qml`, `SystemStats.qml`, `WeatherService.qml`, `ChronoService.qml`, `BrightnessService.qml`, `GeoBridge.qml` + `tools/*.{sh,py}`. | Previously contained inline `sh -c` command strings and embedded Python scripts inside QML files. | **Strict Process Argument Arrays + Externalized `tools/` Scripts** — Refcounted (`users > 0`) polling; zero idle CPU when drawers/hubs are closed. | **CWE-78 Command Injection Prevention + Refcounted Polling** — Eliminates shell parsing vulnerabilities and cuts idle battery/CPU drain to near zero. |
| **Session Lock & Capture Pipeline** | `lock/shell.qml` (252L) + `tools/lock.sh` + `modules/CaptureToast.qml` (281L) + `tools/{screenshot.sh,edit-capture.sh}`. | `lock/shell.qml` is intentionally self-contained (zero `qs.*` imports) with a 4s `WlSessionLock.secure` watchdog fallback to `hyprlock`. | Keep `lock/shell.qml` 100% isolated from `qs.*` imports; route screenshot/satty actions through `tools/screenshot.sh` and `tools/edit-capture.sh`. | **Fail-Safe Wayland `ext-session-lock-v1` Contract** — Guarantees a QML error can never leave the session unlocked or permanently frozen. |

---

## 2. Folder Boundaries & File Size Ceilings

1. **`services/` (`≤ 350 lines` per file, except `Hypr.qml ≤ 420 lines`):**
   - `pragma Singleton` state stores, hardware bridges, and compositor IPC only. **Never** import UI components (`qs.modules`, `QtQuick.Controls`).
   - State schemas live in `services/state/*.qml` and are composed solely through `services/ShellState.qml`.
2. **`components/` (`≤ 250 lines` per QML file; pure `.mjs` math/renderers `≤ 480 lines`):**
   - Reusable, stateless visual primitives (`AdaptiveContainer`, `HudFrame`, `ParametricSlider`, `HazardBar`, `SegmentedMeter`, `TacticalToggle`, `CornerBrackets`, `BarcodeStamp`, `DotMatrixText`, `SpectrumVis`).
   - Must read colors/typography exclusively from `Theme` (`qs.services`).
3. **`modules/` (`≤ 350 lines` per file; complex multi-layer hosts `≤ 720 lines`):**
   - Top-level Wayland `PanelWindow` overlays, bars, drawers, and sub-directories (`modules/bar/`, `modules/arc/`, `modules/radial/`, `modules/customizer/`, `modules/hud/`, `modules/editor/`, `modules/notif/`, `modules/launcher/`, `modules/connections/`, `modules/mixer/`, `modules/decals/`).
   - Complex multi-layer hosts (`≤ 720 lines`): `DynamicBar.qml`, `RadialHub.qml`, `CornerArcWidget.qml` only.
   - Pure item builders / parsers live beside their owner as `.pragma library` JS (`modules/radial/RadialItems.js`, `services/net/NetParse.js`).
4. **`tools/` (`chmod +x` executable `.sh` and `.py` scripts):**
   - All multi-step shell pipelines, filesystem scans, git/GitHub API queries, wallpaper indexing, and `hyprctl` batch probes live here—never inline in QML.
5. **`lock/shell.qml` (`≤ 280 lines`):**
   - Must remain 100% self-contained with **zero** `qs.*` imports so lockscreen reliability never depends on the main shell.

---

## 3. Strict Coding Standards (Mandatory for All Agents)

- **Zero `sh -c` / Inline Script Strings in UI Modules:** Never construct shell commands via string concatenation in QML. Pass argument arrays (`["/path/to/tool.sh", arg1, arg2]`) to `Quickshell.execDetached` or `Process`.
- **Zero Hardcoded Hex Colors in Components/Modules:** Every color must resolve through `Theme.*` (`Theme.base`, `Theme.surface`, `Theme.elevated`, `Theme.hairline`, `Theme.text`, `Theme.textSecondary`, `Theme.muted`, `Theme.signal`, `Theme.nominal`, `Theme.warning`, `Theme.hueColors`).
- **Semantic Color Contract:**
  - `Theme.signal` (`#FF4D29`) = active focus, selection, slider fill ONLY.
  - `Theme.nominal` (`#B8FF2C`) = healthy / ON status ONLY.
  - `Theme.warning` (`#FFB800`) = faults / offline alerts ONLY (paired with hazard stripes or `[!]`).
- **Typography Contract:** `Theme.font` (**JetBrains Mono**) with `Theme.fontFeatures` (tabular numbers) and `Theme.sizeXs` (8) through `Theme.sizeXl` (18) only. Never hardcode pixel font sizes.
- **GPU First for Static Geometry:** Use `QtQuick.Shapes` (`preferredRendererType: Shape.CurveRenderer`) and `Repeater` for static frames, bezels, and dot-matrix text. Reserve `Canvas` strictly for high-frequency dynamic audio visualizers and the radial orbital dial.
- **Refcounted Background Services:** Any service that polls external tools or scans directories (`SystemStats`, `AudioService`, `FolderService`, `GitHubService`, `WeatherService`) must gate timers/processes on `users > 0` or `spectrumActive`.
- **No `JSON.parse(JSON.stringify(...))`:** Always use `ShellState.clone(obj)` (`StateHelpers.clone`).
