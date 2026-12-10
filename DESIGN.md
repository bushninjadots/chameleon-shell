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
  - **Accent as text → `*Ink`:** `Theme.signalInk` / `nominalInk` / `warningInk` are the same roles lifted to 4.5:1 on base, surface and elevated. Use them for any text (`Text`, `*Label`) in an accent; fills, strokes and dots keep the raw accent. Checked by `tools/contrast-check.mjs`.

## Typography & Compact Scale (`JetBrains Mono`, `tnum: 1`)
Never write literal `font.pixelSize` numbers in shell QML; use the 5-step scale in `Theme.qml`:
- `Theme.sizeXs` (`8px`) — micro telemetry, uppercase labels, vernier annotations (`letterSpacing: 0.5–0.8`).
- `Theme.sizeSm` (`9px`) — compact bar labels, drawer rows, badge values.
- `Theme.sizeMd` (`11px`) — drawer headers, active tabs, launcher search input.
- `Theme.sizeLg` (`12px`) — focal bar clock, primary status callouts.
- `Theme.sizeXl` (`18px`) — large numeric telemetry readouts.
- `Theme.sizeRead` (`10px`) — settings and panel copy read at arm's length (SYS.CFG descriptions, drawer prose).
- **Text size setting:** `theme.textScale` (Look → Colour → Text size: 100 / 115 / 130 %) multiplies every step above, so never hand-scale a token for legibility.

## Spacing & Radius Scale (`Theme.qml`)
- **Spacing** (`spacing`, margins, padding): `spaceXxs` 2 · `spaceXs` 4 · `spaceSm` 6 · `spaceMd` 8 · `spaceLg` 12 · `spaceXl` 16. `0` stays literal.
- **Inner radii** (chips, cards, buttons): `radiusXs` 2 · `radiusSm` 3 · `radiusMd` 4 · `radiusLg` 6 · `radiusXl` 8 · `radiusXxl` 12, times `Theme.radiusScale` (fixed at 1 today; planned to follow the preset's `geometry.global.cornerRadius`). Outer shell geometry stays with `Geometry.js`.
- Off-scale literals (1, 3, 5, 7, 10 px spacing; 1, 5, 10 px radii) are legacy: move them onto the scale when a surface is next visually checked, not blindly.

## Layout, Geometry & Anti-Slop Rules
1. **No Nested Card Soup:** Use `AdaptiveContainer` for primary shells (`DynamicBar`, drawers, `HudFrame`) and divide internal sections with 1px `Theme.hairline` rules rather than wrapping every row in nested boxes.
2. **Chamfer Clamping:** Always clamp chamfer cuts via `Math.min(val, width * 0.45, height * 0.45)` so small pills never self-intersect.
3. **Bar Proportions & Dense-HUD Hit Targets:** Top/bottom bars run `28–30px` (`24px` brutalist, `22px` bottom ruler) with `1px` hairlines and `0–8px` outer gaps (`gapsOut`). Compact 22–30px bars invoke a dense-HUD height exemption while interactive sliders (`ParametricSlider`), tray icons (`TrayModule`), and clickable controls expand hit areas to `>= 24×24px` (`Accessible.role`/`Accessible.name`).
4. **GPU-First Static Geometry:** Static cutouts, bezels, and dot-matrix text must use `QtQuick.Shapes` (`Shape.CurveRenderer`) or declarative `Repeater` items—reserve `Canvas` strictly for live 60fps audio visualizers (`SpectrumVis`) and the instrument gauges (`OpticalGaugeWidget`).
5. **Motion Discipline:** Smooth deceleration (`Easing.OutCubic`, `140–220ms`) with zero bounce/elastic easing, zero continuous animations while idle, and support for `Theme.reducedMotion`. Surfaces that grow out of a bar (island popouts, Control Center) open and close on an exact spring (`components/Spring.js` via `SpringTravel`): critically damped for `slide`, ≈3 % overshoot only for `pop`/`zoom`, a close that ends the moment the free edge reaches the bar, and a reversal mid-way that keeps its velocity instead of restarting.
6. **One Hover Surface per Spot (bar centre & notch):** A notch bay that holds modules (pinned apps) is a dock: it never folds away under the pointer, and a module whose popout would grow out of that bay (clock above it) opens on **click only** (`BarPopoutMath.hoverOpens`). Hover-to-open stays for modules with nothing below them (net, volume). The Control Center opens on click and slides out of / back into the bar on the same spring as the island popouts. Scrolling over an empty stretch of the bar nudges brightness (left half) or volume (right half); module spots keep their own wheel. The clock island shows one activity beside the time, by priority: a screen recording (signal dot, only when no Record module is on the bar) > a 3 s charger event > Song ID listening > timers (`modules/bar/IslandActivity.js`). A side section that can't fit beside the centre moves modules from its inner end behind a `+N` overflow badge (`modules/bar/SideFit.js`); the centre never moves over them. A closed Control Center stays built (hidden, service holds released) for 20 s so a reopen starts at once.
7. **Grown-out Surfaces Keep Their Shape:** a popout never squashes or unrolls with a hard cut edge. With `slide`, the whole panel is pushed out from behind the bar edge (corners whole the whole way) and pulled back behind it. Round corners and shoulders on popouts, drawers and their inner bevel line are continuous corners (`components/ContinuousCorner.js`, same end points as the arc they replace); cockpit/chamfered bars keep straight 45° cuts.
