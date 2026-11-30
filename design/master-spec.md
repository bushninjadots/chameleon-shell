# Chameleon Shell — Master Design, Architecture & Implementation Specification

> **Status: north-star target (recorded 2026-11-30), not a description of the current tree.**
> Repo rules win on conflict: `ARCHITECTURE.md` (file-size ceilings, boundaries), `DESIGN.md` (tokens), `CLAUDE.md` (verify workflow —
> `tools/smoke.sh` restarts the live service, ask first). Build it in small waves, one subsystem at a time.
>
> **Not built yet** (as of 2026-11-30): `components/shaders/` and the whole §2 optical-glass system (`lightPos`, prismatic rim,
> droplet lens, `uGlint`), `BentoControlCenter`, `WorkspaceOverview`, `MediaDrawer` + `media/`, `ApertureSpine` (Command Deck
> exists as `modules/deck/`), `RadialHub`, `CornerArcWidget`, `DotMatrixText`, `ThemeService`, `HyprlandTracker`,
> `WeatherService`, `FolderService`, `GitHubService`. Treat those directory-map entries as planned, not as files to look for.

**Target Stack:** Arch Linux · Hyprland (Wayland) · Quickshell 0.3.2+ (Qt6 / QML / GLSL `.frag.qsb`) · Matugen
**Shell Root:** `~/.config/quickshell/chameleon/` (Repo: `bushninjadots/chameleon-shell`, `main` branch)
**Primary Display Target:** `eDP-1` (`1920×1080`, scale `1`, multi-monitor ready via `Quickshell.screens`)

---

## 1. Project Identity & Core Mandate
**Chameleon Shell** is a zero-constraint, runtime-configurable Wayland desktop shell built around **one parametric engine that morphs between an ultra-quiet minimal daily driver and a dense instrumented HUD cockpit**—and now unified under a **Programmable Optical Glass & Global Light** visual identity. Every shape, corner radius, chamfer angle, notch, prismatic glass edge, decal, module slot, and Hyprland window rule is editable live in the UI without restarting the shell.

---

## 2. Programmable Optical Glass & Prismatic Visual System

### 2.1 Hard vs. Fluid Phase Behavior (Programmable Matter Core)
Treat every glass surface, bar, bezel, pill, drawer, and Bento tile as programmable optical matter existing in two states:
- **Fluid State (In Motion / Reconfiguring / Expanding):** When a drawer opens, a Bento section slides in place, a tile toggles, or the global light sweeps across a surface, edges soften smoothly into meniscus tension, droplet-lens bevels catch the moving light, and Matugen chromatic gradients interpolate cleanly in **OKLCH/HSL** space (preventing muddy RGB midpoints).
- **Hard State (Settled / Focused / Resting):** The instant motion completes (`120–200ms`), surfaces snap-lock into crisp, rigid geometry—razor-sharp `1–1.5px` prismatic chrome rims, exact corner radii/chamfers, and flat, high-legibility interiors with zero ongoing drift or shimmer.

### 2.2 Prismatic Chrome Edge & Single Global Light Source
- **Shader Rim:** Render a thin (`1–1.5px`) prismatic chrome border on enabled Quickshell surfaces (bars, drawers, Bento tiles, pills, and bezel frames) using a Qt6 `ShaderEffect` (`.frag.qsb`), driven by `Theme.qml` and Matugen tokens (`primary`, `secondary`, `tertiary`, `Theme.signal`, `Theme.nominal`, `Theme.warning`)—never hardcoded hex values in QML.
- **Unified Desktop Light (`lightPos`):** Maintain a single global `lightPos` uniform in screen coordinates. Each Quickshell panel converts `lightPos` into local space using its own `(panelX, panelY)` offset so edge highlights remain physically aligned across the entire desktop.
- **Wayland-Safe Zero-Polling Tracking:**
  - Never poll `hyprctl cursorpos` on a timer.
  - Track live pointer coordinates via QML `HoverHandler` whenever the cursor is over any Quickshell surface.
  - When focus shifts to a native Hyprland window, update `lightPos` from event-driven Hyprland IPC (`activewindow`) and glide smoothly toward the focused window's center.
  - Mirror light direction and Matugen palette colors into Hyprland's active border configuration via `services/Hypr.qml` without clobbering user overrides.

### 2.3 Droplet Lens Shader on Glass
- Give glass panels, pills, and Bento tiles subtle physical thickness and curved edge refraction while keeping interior text and `1.5px–1.75px` **Lucide** icons 100% sharp and legible.
- Respect Wayland layer-shell backdrop isolation (no live pixel sampling of arbitrary pixels behind windows) with two selectable modes:
  1. **Wallpaper-rect refraction:** Pass the current wallpaper cropped to the panel's screen rect into the fragment shader, applying subtle edge-only lens refraction and chromatic split along the outer `6–10px` bevel, layered over compositor blur.
  2. **Specular / Fresnel bevel fallback:** Render optical rim caustics and subtle inner bevel shading driven by `lightPos` without warping the backdrop.

### 2.4 Event-Driven Prism Glint & Semantic Restraint
- **Prism Glint:** Drive a diagonal chromatic specular sweep (`uGlint` uniform `0.0 -> 1.0` over `220–300ms`) across tile surfaces and panel edges **only** on discrete interactions (tile toggle, panel open, device connect, or phase lock). Never run glints as a continuous or idle loop.
- **Semantic Color Ladder (`services/Theme.qml`):**
  - `chassisBase` (`#111214` / glass variants) · `chassisSurface` (`#1C1E22`) · `chassisElevated` (`#25282E`)
  - `strokeHairline` (`#E5E5E5` @ 22%) · `textPrimary` (`#F2F2F0`) · `textSecondary` (`#F2F2F0` @ 65%) · `textMuted` (`#7A7E85`)
  - `accentSignal` (`#FF4D29` / Matugen `primary`): active focus, selection, slider fill ONLY (solid lines/fills/brackets).
  - `accentNominal` (`#B8FF2C` / Matugen `tertiary`): healthy / ON states ONLY.
  - `accentWarning` (`#FFB800`): faults / disconnects ONLY, always paired with `45°` diagonal hazard stripes (`HazardBar`) and a `[!]` badge so selection never looks like an error.
- **Compact Spec & Typography:** **JetBrains Mono** (tabular numbers) using `Theme.sizeXs` (`8`), `sizeSm` (`9`), `sizeMd` (`11`), `sizeLg` (`12`), `sizeXl` (`18`)—never literal font sizes. Bar height `28–30px` (`24px` brutalist), `1px` hairlines, accents `≤ 2px`, corner clamps `16px / 2px`, sliders `6px` track / `3px` thumb, toggles `22px` tall, drawers `≤ 430px` wide.

---

## 3. System Architecture & Parametric Geometry Engine

### 3.1 Modular Directory Map (`~/.config/quickshell/chameleon/`)
```text
~/.config/quickshell/chameleon/
├── shell.qml                     # Entry point: multi-monitor Variants, bars, drawers, overlays & IPC
├── state/                        # Live JSON configs (watched via FileView, 200ms debounced atomic writes)
│   ├── theme.json                # Matugen palette + active preset + live HSL overrides + reducedMotion
│   ├── layout.json               # Top/bottom bar configs, notch arrays, module slots, per-module/screen overrides
│   ├── geometry.json             # Corner radius, chamfer size/angle, per-corner cuts, frame modes, bezel, blur
│   ├── hud.json                  # Toggleable & draggable desktop HUD card positions and styles
│   └── decals.json               # Calibration grid, barcode stamps, hazard bars, ruler & coordinate decals
├── services/                     # Pragma Singletons (zero sh -c in QML; refcounted resource lifecycles)
│   ├── Theme.qml / ThemeService.qml
│   ├── ShellState.qml / Ui.qml   # Delegates to services/state/{ThemeState,GeometryState,LayoutState,HudState,StateHelpers.js}
│   ├── Hypr.qml / HyprlandTracker.qml  # Centralized Hyprland IPC + atomic ~/.config/hypr/chameleon-runtime.lua writer
│   ├── AudioService.qml / MprisService.qml
│   ├── NetworkService.qml / BrightnessService.qml
│   ├── NotificationService.qml   # org.freedesktop.Notifications server + DND + history + inline reply
│   ├── ChronoService.qml / WeatherService.qml / FolderService.qml / GitHubService.qml
│   ├── WallpaperService.qml / UpdatesService.qml / GeoBridge.qml
├── components/                   # Reusable GPU-first primitives (no CPU Canvas on static geometry)
│   ├── AdaptiveContainer.qml     # Unified ShapePath container (radius + chamfer + multi-notch + double-bevel + stepped)
│   ├── Geometry.js               # Pure polygon/path math with corner clamping & notch merge (gap <= 16px)
│   ├── HudFrame.qml              # Universal wrapper (cockpit | double-bevel | brackets | hairline | frameless)
│   ├── CornerBrackets.qml / SegmentedMeter.qml / HazardBar.qml / TacticalToggle.qml / BarcodeStamp.qml
│   ├── ParametricSlider.qml / DotMatrixText.qml / SpectrumVis.qml
│   └── shaders/                  # Qt6 .frag / .frag.qsb prismatic rim, droplet lens bevel & prism glint shaders
├── modules/
│   ├── DynamicBar.qml            # Dual-edge (top/bottom) bar: islands | pill | notched | full | ruler | dock | frameless
│   ├── ScreenBezelLayer.qml      # Unibody bezel frame & notch extrusions (FUSED | TABS | FLOATING | MIXED)
│   ├── WindowFocusOverlay.qml    # Click-through multi-window framing (focused clamps + unfocused hairlines/ticks)
│   ├── BentoControlCenter.qml    # Modular live-tile Control Center with in-place sliding sub-sections
│   ├── Launcher.qml & launcher/  # Super+Space APPS/CLIP + inline [W] Little Zen web row + Alt+1..3 triggers
│   ├── CommandDeck / ApertureSpine # Super+H (KEYS) & Super+Shift+T (TOOLS) + unfolding inspector leaf
│   ├── WorkspaceOverview.qml     # Super+Tab STAGE (full transition) + QUICK-ACCESS (compact productivity view)
│   ├── MediaDrawer.qml & media/  # Bar-welded 4-tab media drawer (VIS | LYRICS | EQ | LISTS)
│   ├── WallpaperSwitcher.qml     # Super+W slanted filmstrip + live Matugen swatch preview + vernier scrub bar
│   ├── RuntimeCustomizer.qml & customizer/ # SYS.CFG tabbed live editor + 10s auto-revert safety toast
│   ├── LiveBarEditor.qml & editor/         # Super+E drag-and-drop slot editor + per-module inspector
│   ├── NotificationsDrawer.qml / ConnectionsDrawer.qml / MixerDrawer.qml / PowerMenu.qml / CaptureToast.qml
│   ├── RadialHub.qml / CornerArcWidget.qml / HudFramesLayer.qml / DecalLayer.qml / Osd.qml
│   └── bar/                      # Workspaces, Clock, Media, Net, Audio, Cpu/Mem, Tray, Updates, Record, Barcode, etc.
├── tools/                        # Executable bash/python helpers (deck-scan.py, check-updates.sh, wall-index.sh, smoke.sh, etc.)
├── presets/                      # Turnkey presets (minimal-islands, whisper-minimal, rounded-islands, glass-pills, cyber-cockpit, tactical-cockpit, brutalist, hud-max, monochrome-wireframe)
└── lock/shell.qml                # Isolated WlSessionLock (zero qs.* imports; reads state/theme.json directly)
```

---

## 4. Core Interactive Surfaces & Workflows

### 4.1 Bento Control Center (`BentoControlCenter.qml`)
- **Modular Live Tiles:** Media playback, audio/brightness sliders, Wi-Fi, Bluetooth, power/system telemetry, and quick toggles inside one anchored optical-glass surface.
- **In-Place Sliding Sub-Sections:** Clicking into Wi-Fi networks, Bluetooth devices, or per-app audio streams slides the detail view in place inside a `clip: true` container using GPU-only `Translate` and `opacity` (`Easing.OutCubic`, `140–200ms`)—never animating `width`, `height`, or layout margins, and never spawning extra popups.
- **Phase & Glint Feedback:** Tiles stay calm and flat at rest; toggling a tile or switching sections triggers a single `220–300ms` diagonal prism glint as it locks into its settled state.

### 4.2 `Super+Space` Launcher (`modules/Launcher.qml` + `modules/launcher/`)
- **Option A — Inline `[W]` Little Zen Row Inside `APPS` Mode:**
  - Type normally to see `.desktop` app matches alongside a `[W] Search "<query>" → Little Zen` row (`Alt+Enter` always sends input to the web).
  - When input looks like a URL or domain (`github.com`, `https://…`), the `[W]` row automatically promotes to the top so `Enter` opens it immediately.
  - Pressing `Enter` executes `zen-browser <url or search>` into **Little Zen** (zero new packages required; Zen history suggestions can layer onto the same row later).
- **Inline Search-Bar Smart Triggers (`Alt+1` / `Alt+2` / `Alt+3`):** Three compact `1px`-bordered Lucide icon buttons sit inline at the right end of the search input on the exact same baseline (separated by a `1px` vertical hairline):
  - `Alt+1` — **Screenshot:** Captures via `grim` + `slurp` and opens `CaptureToast.qml` (`[ ANNOTATE ]`, `[ COPY ]`, `[ SAVE ]`, `[ LENS ]`).
  - `Alt+2` — **Lens / Local Capture:** Runs local OCR (`tesseract`) + QR (`zbarimg`) by default with zero upload, plus an explicit `[ WEB LENS ]` action in the result toast.
  - `Alt+3` — **Music / Sound ID:** Runs `tools/song-id.sh` (`pw-record` + `songrec`, strictly on explicit trigger) with a listening pulse and Track/Artist result toast (with amber `[!]` fallback if `songrec` is missing).

### 4.3 Unified Tactical Command Deck & Aperture Spine (`Super+H` / `Super+Shift+T`)
- **Keys & Tools Unified:** `Super+H` opens **KEYS**, `Super+Shift+T` opens **TOOLS**, and `Tab` toggles between them, replacing standalone `KeysPanel`.
- **Cached Live Discovery (`tools/deck-scan.py` → `~/.cache/chameleon/`):** Scans `~/.local/bin`, `fish` functions/abbreviations, `zsh`/`bash` aliases, Chameleon `qs ipc` & `tools/`, and installed packages without `sh -c` in QML.
- **Curated Command Sets & Execution Rules:** Covers Git/GitHub (`gh`, `git`, `lazygit`), Arch/Updates (`pacman`, `yay`/`paru`, `paccache`, `flatpak`), Hyprland/Wayland (`hyprctl`, `grim`, `slurp`, `satty`, `wl-copy`, `awww`, `matugen`), Chameleon (`qs ipc`, `tools/`, presets), and System/Files/Net (`systemctl`, `journalctl`, `fd`, `rg`, `fzf`, `eza`, `bat`, `yazi`, `btop`, `nmcli`, `bluetoothctl`, `wpctl`, `ssh`, `rsync`, `docker`). Uses `kitty --hold` for one-shot CLI commands and plain `kitty` (no `--hold`) for interactive TUIs (`btop`, `yazi`, `lazygit`).
- **Aperture Spine Geometry:** Flush right-edge vertical blade with a `1px` vernier ruler, 3-zone structure (`UPD` / list / `CAPTURE`), and an unfolding left inspector leaf with `6px` `45°` inner chamfers and `1px` hairlines.

### 4.4 Workspace Overview (`Super+Tab`), Media Drawer, Wallpaper Switcher & Customizer
- **Workspace Overview (`WorkspaceOverview.qml`):** Combines **`STAGE`** (full-screen transition & workspace overview with drag-to-move windows, middle-click close, and type-to-filter) and **`QUICK-ACCESS`** (compact, fast on-screen workspace/window switcher), toggled via `Tab`.
- **4-Tab Media Drawer (`VIS` / `LYRICS` / `E`Q / `LISTS`):** Bar-welded drawer with MPRIS transport, scrubbable progress, refcounted 32-band `cava` visualizer (`components/vis/*.mjs`), lyrics, EQ, and output device/volume controls.
- **Wallpaper Switcher (`Super+W`):** Bottom slanted/adaptive filmstrip over `~/Pictures/Wallpapers` with async thumbnail caching, `NAME` / `NEWEST` / `COLOR` sorting (`tools/wall-index.sh`), `RANDOM` (`r` / `Shift+R`), 5-color Matugen swatch ticks, vernier scrub ruler, and synchronized `awww` + `matugen` apply (including Zen Browser CSS sync).
- **Live Bar Editor (`Super+E`) & Runtime Customizer (`SYS.CFG`):** Drag-and-drop bar slot editing with per-module overrides (`FILL`, `BORDER`, `SHAPE`, `DENSITY`, `INPUT BINDINGS` + `↺` reset), live HSL/Matugen shifts, frame/bezel controls (`lockBezelAcrossPresets` + unibody notch extrusion), atomic `~/.config/hypr/chameleon-runtime.lua` persistence, and a 10-second auto-revert safety toast + `Super+Ctrl+Escape` / `resetSafe` panic recovery.

---

## 5. Performance, Accessibility & Verification Rules
1. **Zero Idle Burn:** Gate all timers, `FrameAnimation` loops, `SystemStats.users`, `AudioService.spectrumWanted`, and active shader uniform updates strictly on `visible && active && !Theme.reducedMotion`. Stop immediately once settled.
2. **Reduced Motion (`Theme.reducedMotion`):** Wrap all QML transition durations in `Theme.animMs(ms)` so reduced motion bypasses fluid interpolation and snaps directly to the hard state (`0ms`), disabling prism glints and continuous visualizers.
3. **Agent & Verification Workflow:**
   - Read `AGENTS.md`, `ARCHITECTURE.md`, `DESIGN.md`, and `PRODUCT.md` before modifying code; keep files modular (within the `ARCHITECTURE.md` §2 ceilings).
   - Validate IPC and state inputs cleanly (reject malformed JSON/out-of-bounds values gracefully without uncaught exceptions).
   - Run `node tools/geometry-check.mjs` (and the other fast checks in `CLAUDE.md`) before reporting completion; `tools/smoke.sh` / `--lock` restart the live service, so ask the user first.
