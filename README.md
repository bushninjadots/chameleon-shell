# Chameleon Shell

A parametric [Quickshell](https://quickshell.outfoxxed.me/) (Qt6/QML) desktop shell for [Hyprland](https://hyprland.org/), with live Matugen theming. One parametric geometry engine morphs smoothly between a quiet **Minimal Islands** daily driver and a dense **Cyber Cockpit** HUD without restarting.

![Minimal Islands](design/screens/slice-01-minimal-islands.png)
![Cyber Cockpit](design/screens/slice-06-cockpit.png)

## Features

- **Live parametric bar** (`islands`, `frameless`, `pill`, `notch`, `full`) with configurable corner radii, chamfer cuts, multi-notch tabs, and per-module style overrides.
- **Media & Telemetry drawer** (`TacticalIsland`): MPRIS playback, 16-bin `cava` audio spectrum, PipeWire volume & display brightness sliders, Wi-Fi/BT/DND/Cockpit toggles, and live TX/RX, CPU temp, and battery readouts.
- **Live Customizer** (`SYS.CFG`) & **Live Bar Editor**: real-time theme/HSL shifts, geometry morphing, Hyprland gaps/rounding, and drag/module inspection with 10s safety auto-revert.
- **Looks**: fills `solid · glass · gradient · tinted · none`, borders `hairline · double-bevel · brackets · accent · glow · dashed · none`, corners `square · soft · pill · chamfer · filleted`, optional real Hyprland blur.
- **Window framing** (`WindowFocusOverlay`): heavy clamps + nameplate + W×H / XP·Y on the focused window, optional hairline frames with corner ticks on every other window.
- **HUD layers**: desktop decals (`DecalLayer`), MAX HUD edge rails (`HudOverlay`, widens Hyprland gaps so windows clear them) and five draggable HUD cards (`HudFramesLayer` + `modules/hud/*`: system diagnostics, net & signal, spectrum analyzer, telemetry dial, workspace topology) built on `components/HudFrame.qml`.
- **Drawers**: connections (Wi-Fi scan/connect, Bluetooth, VPN — click NET) and audio mixer (per-app streams, output device — click VOL; right-click mutes).
- **Wallpaper switcher** (`WallpaperSwitcher` + `WallpaperService`, Super+W): bottom slanted filmstrip over `~/Pictures/Wallpapers` — mouse wheel / touchpad or `h`/`l`, `⏎` apply, sort **NAME · NEWEST · COLOR** (`1`/`2`/`3`; colour = dominant hue from a cached background index, `tools/wall-index.sh`), **RANDOM** (`r` jump, `Shift+R` apply), 5-colour swatch ticks, vernier scrub ruler; applies with `awww` and a preset-aware `matugen` scheme.
- **Hyprland persistence**: SYS.CFG → Hyprland writes `~/.config/hypr/chameleon-runtime.lua` (load it last from `hyprland.lua` with `pcall(dofile, …)`).
- **geo-lidar bridge** (`services/GeoBridge.qml`): optional path hops / place from `geo-lidar`'s `geo_daemon.py` when it runs; HUD.04 is a vernier telemetry scale ported from its shaders. `tools/shell-switch.sh chameleon|geo-odradek|status` swaps shells cleanly.
- **Audio visualiser**: evil-disco's 8 styles (waves · bars · mirror · strands · led · spikes · dots · scope) × 3 colour modes, ported unchanged (`components/vis/*.mjs`, `components/SpectrumVis.qml`); one setting (SYS.CFG → Decals → 03b) drives the bar module, the clock drawer and the HUD.03 card. The bar module holds the 32-band cava stream only while a player is playing; right-click cycles styles.
- **9 presets**: Minimal Islands, Whisper Minimal, Rounded Islands, Glass Pills, Cyber Cockpit, Tactical Cockpit, Brutalist, HUD Max, Monochrome Wireframe.

## Requirements

- [Quickshell](https://quickshell.outfoxxed.me/) (`qs` / `quickshell` 0.3+)
- Hyprland
- JetBrains Mono font
- Optional runtime tools: `nmcli` (NetworkManager), `bluetoothctl`, `cava`, `brightnessctl`, `matugen`
- Works with classic `hyprland.conf` and Lua (`hyprland.lua`) Hyprland configs — dispatch/option calls go through `services/Hypr.qml`.

## Usage

Clone or place this directory at `~/.config/quickshell/chameleon`, then run:

```bash
qs -p ~/.config/quickshell/chameleon
CHAMELEON_DEV=1 qs -p ~/.config/quickshell/chameleon   # auto-reload on file save while developing
~/.config/quickshell/chameleon/tools/smoke.sh [--lock]  # open every surface over IPC, report QML warnings
```

Or as a systemd user service (`chameleon.service`, `ExecStart=/usr/bin/quickshell -n -p %h/.config/quickshell/chameleon`).
Keybind suggestion: `Super+Shift+E` → `qs ipc -p ~/.config/quickshell/chameleon call chameleon edit`.

### IPC Commands

```bash
# Switch presets
qs ipc -p ~/.config/quickshell/chameleon call chameleon preset minimal-islands
qs ipc -p ~/.config/quickshell/chameleon call chameleon preset tactical-cockpit
qs ipc -p ~/.config/quickshell/chameleon call chameleon preset monochrome-wireframe

# Short preset names, wallpaper switcher, HUD cards, persistent Hyprland option
qs ipc -p ~/.config/quickshell/chameleon call chameleon preset cockpit      # whisper | islands | cockpit | monochrome
qs ipc -p ~/.config/quickshell/chameleon call chameleon wallpaper
qs ipc -p ~/.config/quickshell/chameleon call chameleon hud all on          # <frame-id|all|multi|max> <on|off>
qs ipc -p ~/.config/quickshell/chameleon call chameleon hypr general:gaps_in 4

# Toggle customizer, edit mode, or media drawer
qs ipc -p ~/.config/quickshell/chameleon call cfg toggle
qs ipc -p ~/.config/quickshell/chameleon call chameleon edit
qs ipc -p ~/.config/quickshell/chameleon call chameleon drawer

# Live state overrides & safe reset
qs ipc -p ~/.config/quickshell/chameleon call chameleon set geometry global.cornerRadius 18
qs ipc -p ~/.config/quickshell/chameleon call chameleon resetSafe
```

## Structure

- `shell.qml` — Entry point and IPC handlers
- `components/` — Parametric container (`AdaptiveContainer`, `Geometry.js`), `HudFrame`, `ParametricSlider`, and tactical primitives (`HazardBar`, `SegmentedMeter`, `TacticalToggle`, `CornerBrackets`, `BarcodeStamp`)
- `modules/` — `DynamicBar`, `TacticalIsland`, `ConnectionsDrawer`, `MixerDrawer`, `RuntimeCustomizer`, `LiveBarEditor`, `WindowFocusOverlay`, `DecalLayer`, `HudFramesLayer` (incl. the MAX HUD rails), `RadialHub`, `CornerArcWidget`, `Launcher`, `NotificationsDrawer`
  - sub-folders hold each host's parts: `bar/`, `hud/`, `arc/`, `radial/`, `customizer/`, `editor/`, `notif/`, `launcher/`, `connections/`, `mixer/`, `decals/`
- `services/` — `ShellState` (theme / geometry / layout / hud JSON, 3-tier inheritance; slices in `services/state/`), `Theme`, `Hypr`, `SystemStats`, `NetworkService` (parsers in `services/net/`), `AudioService`, `BrightnessService`, `Ui`
- `tools/` — every shell pipeline the QML calls (argument arrays only), plus `smoke.sh` (see Usage)
- `ARCHITECTURE.md` / `DESIGN.md` / `PRODUCT.md` — folder boundaries, size ceilings, token and design contracts
- `presets/` — 9 turnkey presets (see Features)
- `AGENTS.md` — design spec + decisions shared by the agents that built this
- `design/` — Figma source (`chameleon.fig`), rendered screens, and concept art
