# Chameleon Shell — Product Brief & Surface Contract

## Product Vision
Chameleon Shell is a parametric Wayland desktop shell for Hyprland built in Qt6/QML (`Quickshell`) with live `Matugen` wallpaper theming. It solves the split between clean daily-driver minimalism and high-density hardware telemetry by morphing one unified codebase live between **Minimal Islands** and **Cyber Cockpit** without restarting.

## Target User & Operating Context
- **User:** Keyboard-driven Linux / Hyprland power user who values sharp hardware aesthetics, low idle resource consumption, and instant runtime customization.
- **Primary Surface Mode (`Operate`):** Scanability, semantic state clarity, keyboard accessibility, and zero idle CPU/GPU burn take precedence over decorative chrome.

## Core User Journeys
1. **Ambient Monitoring & Workspace Flow (`DynamicBar` + `BarRulerOverlay`):** Switch workspaces, inspect active status (`NET // OK`, audio, clock, notifications), and toggle density tiers live.
2. **Quick Hardware & Media Control (`TacticalIsland`, `ConnectionsDrawer`, `MixerDrawer`):** Control MPRIS playback, 32-band `cava` spectrum, PipeWire per-app streams, Wi-Fi/BT/VPN, and display brightness from compact anchored drawers (`≤ 430px`).
3. **Orbital Command & Hardware Dial (`RadialHub` + `CornerArcWidget`):** Access GitHub repo status, quick sliders, media controls, and wallpaper/Matugen swatches via a 4-quadrant kinetic orbital dial or quarter-circle corner hardware widget.
4. **Live Parametric Styling (`RuntimeCustomizer` + `LiveBarEditor`):** Drag/reorder bar modules, override per-module geometry/fill/border, tune Hyprland gaps/blur/rounding, and preview safely with a 10-second automatic rollback guard.
5. **Fail-Safe Session Lock & Capture (`lock/shell.qml` + `CaptureToast`):** Lock Wayland sessions with an isolated, zero-dependency lockscreen (`hyprlock` watchdog fallback) and annotate/copy screenshots via `grim` + `slurp` + `satty`.

## Non-Negotiable Product Constraints
- **Zero Idle Burn:** Background services (`SystemStats`, `AudioService`, `FolderService`, `GitHubService`, `WeatherService`) poll only while `users > 0` or `spectrumActive`.
- **Fail-Safe Recovery:** Layout/theme mutations never strand the user; `resetSafe` IPC and 10s customizer auto-revert restore a known-good state immediately.
- **Strict Semantic Separation:** `Theme.signal` (`#FF4D29`) indicates focus/selection; `Theme.nominal` (`#B8FF2C`) indicates healthy/active state; `Theme.warning` (`#FFB800` + stripes + `[!]`) is reserved exclusively for faults.
