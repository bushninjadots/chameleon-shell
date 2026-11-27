# Chameleon Shell

A parametric [Quickshell](https://quickshell.outfoxxed.me/) (Qt6/QML) desktop shell for [Hyprland](https://hyprland.org/), with live Matugen theming. One parametric geometry engine morphs smoothly between a quiet **Minimal Islands** daily driver and a dense **Cyber Cockpit** HUD without restarting.

![Minimal Islands](design/screens/slice-01-minimal-islands.png)
![Cyber Cockpit](design/screens/slice-06-cockpit.png)

## Features

- **Live parametric bar** (`islands`, `frameless`, `pill`, `notch`, `full`) with configurable corner radii, chamfer cuts, multi-notch tabs, and per-module style overrides.
- **Media & Telemetry drawer** (`TacticalIsland`): MPRIS playback, 16-bin `cava` audio spectrum, PipeWire volume & display brightness sliders, Wi-Fi/BT/DND/Cockpit toggles, and live TX/RX, CPU temp, and battery readouts.
- **Live Customizer** (`SYS.CFG`) & **Live Bar Editor**: real-time theme/HSL shifts, geometry morphing, Hyprland gaps/rounding, and drag/module inspection with 10s safety auto-revert.
- **Desktop overlays**: active window focus frame (`WindowFocusOverlay`) and toggleable bottom-layer HUD decals (`DecalLayer`).

## Requirements

- [Quickshell](https://quickshell.outfoxxed.me/) (`qs` / `quickshell` 0.3+)
- Hyprland
- JetBrains Mono font
- Optional runtime tools: `nmcli` (NetworkManager), `bluetoothctl`, `cava`, `brightnessctl`, `matugen`

## Usage

Clone or place this directory at `~/.config/quickshell/chameleon`, then run:

```bash
qs -p ~/.config/quickshell/chameleon
```

### IPC Commands

```bash
# Switch presets
qs ipc -p ~/.config/quickshell/chameleon call chameleon preset minimal-islands
qs ipc -p ~/.config/quickshell/chameleon call chameleon preset cyber-cockpit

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
- `components/` — Parametric container (`AdaptiveContainer`, `Geometry.js`), sliders, and tactical primitives (`HazardBar`, `SegmentedMeter`, `TacticalToggle`, `CornerBrackets`, `BarcodeStamp`)
- `modules/` — `DynamicBar`, `TacticalIsland`, `RuntimeCustomizer`, `LiveBarEditor`, `WindowFocusOverlay`, `DecalLayer`, and `modules/bar/*`
- `services/` — `ShellState`, `Theme`, `SystemStats`, `NetworkService`, `AudioService`, `BrightnessService`, `Ui`
- `presets/` — `minimal-islands.json`, `cyber-cockpit.json`
- `design/` — Figma source (`chameleon.fig`), rendered screens, and concept art
