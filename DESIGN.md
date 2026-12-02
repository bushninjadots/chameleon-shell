# Chameleon Shell — Design System & Impeccable Operate-Mode Spec

This document codifies Chameleon Shell's visual design tokens, typography, surface architecture, and Impeccable Operate-mode rules so every contributor and AI agent produces cohesive, production-grade QML without drift.

## Surface Mode: Operate
Chameleon Shell is a precision Wayland desktop HUD and control surface (`Quickshell` + `Hyprland`).
- **Priority:** Scanability, state clarity, contrast discipline, zero idle GPU/CPU burn, and tactile hardware precision over decorative noise.
- **Dual-Density Continuum:** Every surface scales cleanly between **Minimal Islands** (`pill`/`islands`, low density, zero HUD/decals) and **Cyber Cockpit** (`notch` + 45° chamfered corners, telemetry strips, 1px vernier ticks) from the exact same codebase.

## Color & Semantic Token Ladder (`services/Theme.qml`)
Never hardcode hex colors in QML components or modules; bind exclusively to `Theme.*` tokens:
- **Chassis Surfaces:**
  - `Theme.base` (`chassisBase`, default `#111214`) — primary bar, drawer, and lock chassis.
  - `Theme.surface` (`chassisSurface`, default `#1C1E22`) — recessed cards, inactive toggles, list containers.
  - `Theme.elevated` (`chassisElevated`, default `#25282E`) — hover states, active tracks, pressed controls.
  - `Theme.hairline` (`strokeHairline`, default `#38E5E5E5`) — mandatory 1px structural borders on every container.
- **Typography Roles:**
  - `Theme.text` (`textPrimary`, default `#F2F2F0`) — primary readouts, active labels, focal clocks.
  - `Theme.textSecondary` (`Theme.text` @ `0.65` alpha) — interactive secondary labels, metadata, inactive controls.
  - `Theme.muted` (`textMuted`, default `#7A7E85`) — passive vernier ticks, structural dividers, disabled states only (never low-contrast interactive copy).
  - `Theme.hudScrim` / `Theme.hudMuted` / `Theme.hudHairline` — background-adaptive contrast tokens (`auto` | `scrim` | `dark` | `light`) driven by `WallpaperService.bgLuminance`.
- **Semantic Accents (Never Swap Roles):**
  - `Theme.signal` (`accentSignal`, default `#FF4D29` vermilion) — active workspace, focus brackets, selection, slider fill, critical alerts.
  - `Theme.nominal` (`accentNominal`, default `#B8FF2C` chartreuse) — healthy/connected/active status (`SYS.NOMINAL`, `NET // OK`, audio active).
  - `Theme.warning` (`accentWarning`, default `#FFB800` amber) — non-blocking faults; **always** paired with `HazardBar` diagonal stripes and `[!]` text prefix.

## Typography & Compact Scale (`JetBrains Mono`, `tnum: 1`)
Never write literal `font.pixelSize` numbers in shell QML; use the 5-step scale in `Theme.qml`:
- `Theme.sizeXs` (`8px`) — micro telemetry, uppercase labels, vernier annotations (`letterSpacing: 0.5–0.8`).
- `Theme.sizeSm` (`9px`) — compact bar labels, drawer rows, badge values.
- `Theme.sizeMd` (`11px`) — drawer headers, active tabs, launcher search input.
- `Theme.sizeLg` (`12px`) — focal bar clock, primary status callouts.
- `Theme.sizeXl` (`18px`) — large numeric telemetry readouts.

## Layout, Geometry & Anti-Slop Rules
1. **No Nested Card Soup:** Use `AdaptiveContainer` for primary shells (`DynamicBar`, drawers, `HudFrame`) and divide internal sections with 1px `Theme.hairline` rules rather than wrapping every row in nested boxes.
2. **Chamfer Clamping:** Always clamp chamfer cuts via `Math.min(val, width * 0.45, height * 0.45)` so small pills never self-intersect.
3. **Bar Proportions & Dense-HUD Hit Targets:** Top/bottom bars run `28–30px` (`24px` brutalist, `22px` bottom ruler) with `1px` hairlines and `0–8px` outer gaps (`gapsOut`). Compact 22–30px bars invoke a dense-HUD height exemption while interactive sliders (`ParametricSlider`), tray icons (`TrayModule`), and clickable controls expand hit areas to `>= 24×24px` (`Accessible.role`/`Accessible.name`).
4. **GPU-First Static Geometry:** Static cutouts, bezels, and dot-matrix text must use `QtQuick.Shapes` (`Shape.CurveRenderer`) or declarative `Repeater` items—reserve `Canvas` strictly for live 60fps audio visualizers (`SpectrumVis`) and the instrument gauges (`OpticalGaugeWidget`).
5. **Motion Discipline:** Smooth deceleration (`Easing.OutCubic`, `140–220ms`) with zero bounce/elastic easing, zero continuous animations while idle, and support for `Theme.reducedMotion`.
