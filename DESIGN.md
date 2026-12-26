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
  - `Theme.nominal` (`accentNominal`, default `#B8FF2C` chartreuse) — healthy/connected/active status (`SYS.NOMINAL`, `WI-FI`, audio active).
  - `Theme.warning` (`accentWarning`, default `#FFB800` amber) — non-blocking faults; **always** paired with `HazardBar` diagonal stripes and `[!]` text prefix.

## Typography & Compact Scale (`JetBrains Mono`, `tnum: 1`)
Never write literal `font.pixelSize` numbers in shell QML; use the 5-step scale in `Theme.qml`:
- `Theme.sizeXs` (`9px`) — micro telemetry, uppercase labels, vernier annotations (`letterSpacing: 0.5–0.8`).
- `Theme.sizeSm` (`10px`) — compact bar labels, drawer rows, badge values.
- `Theme.sizeMd` (`11px`) — drawer headers, active tabs, launcher search input.
- `Theme.sizeLg` (`12px`) — focal bar clock, primary status callouts.
- `Theme.sizeXl` (`18px`) — large numeric telemetry readouts.
- `layout.textSize` (Look › Typography) scales all of them: normal ×1, large ×1.15, larger ×1.3. Give text rows a height that follows their text.

## Layout, Geometry & Anti-Slop Rules
1. **No Nested Card Soup:** Use `AdaptiveContainer` for primary shells (`DynamicBar`, drawers, `HudFrame`) and divide internal sections with 1px `Theme.hairline` rules rather than wrapping every row in nested boxes.
2. **Chamfer Clamping:** Always clamp chamfer cuts via `Math.min(val, width * 0.45, height * 0.45)` so small pills never self-intersect.
3. **Bar Proportions & Dense-HUD Hit Targets:** Top/bottom bars run `28–30px` (`24px` brutalist, `22px` bottom ruler) with `1px` hairlines and `0–8px` outer gaps (`gapsOut`). Compact 22–30px bars invoke a dense-HUD height exemption while interactive sliders (`ParametricSlider`), tray icons (`TrayModule`), and clickable controls expand hit areas to `>= 24×24px` (`Accessible.role`/`Accessible.name`).
4. **GPU-First Static Geometry:** Static cutouts, bezels, and dot-matrix text must use `QtQuick.Shapes` (`Shape.CurveRenderer`) or declarative `Repeater` items—reserve `Canvas` strictly for live 60fps audio visualizers (`SpectrumVis`) and the instrument gauges (`OpticalGaugeWidget`).
5. **Motion Discipline:** Smooth deceleration (`Easing.OutCubic`, `140–220ms`) with zero bounce/elastic easing, zero continuous animations while idle, and support for `Theme.reducedMotion`. Surfaces that grow out of a bar (island popouts, Control Center) open and close on an exact spring (`components/Spring.js` via `SpringTravel`): critically damped for `slide`, ≈3 % overshoot only for `pop`/`zoom`, a close that ends the moment the free edge reaches the bar, and a reversal mid-way that keeps its velocity instead of restarting.
6. **One Hover Surface per Spot (bar centre & notch):** A notch bay that holds modules (pinned apps) is a dock: it never folds away under the pointer, and a module whose popout would grow out of that bay (clock above it) opens on **click only** (`BarPopoutMath.hoverOpens`). Hover-to-open stays for modules with nothing below them (net, volume). The Control Center opens on click and slides out of / back into the bar on the same spring as the island popouts. Scrolling over an empty stretch of the bar nudges brightness (left half) or volume (right half); module spots keep their own wheel. The clock island shows one activity beside the time, by priority: a screen recording (signal dot, only when no Record module is on the bar) > a 3 s charger event > Song ID listening > timers (`modules/bar/IslandActivity.js`). A side section that can't fit beside the centre moves modules from its inner end behind a `+N` overflow badge (`modules/bar/SideFit.js`); the centre never moves over them. A closed Control Center stays built (hidden, service holds released) for 20 s so a reopen starts at once.
7. **Grown-out Surfaces Keep Their Shape:** a popout never squashes or unrolls with a hard cut edge. With `slide`, the whole panel is pushed out from behind the bar edge (corners whole the whole way) and pulled back behind it. Round corners and shoulders on popouts, drawers and their inner bevel line are continuous corners (`components/ContinuousCorner.js`, same end points as the arc they replace); cockpit/chamfered bars keep straight 45° cuts.
8. **One Spacing Scale:** gaps, margins and paddings use `0 1 2 3 4 6 8 10 12 16 20 24 32` px (1–3 only inside dense readouts). Panel padding is 12, card padding 8. Hit-area insets (negative margins) and offsets that reserve room for another element are not spacing.
9. **Corners Follow the Look:** write a surface's corner as `Theme.corner(px)`, where `px` is its size at the reference shell radius of 8. It is 0 in square and chamfered looks, grows up to 1.5× in rounder ones, and never passes 14. Circles, pills, status dots and slider tracks keep `width / 2` / `height / 2`. `tools/lint-contract.mjs` (R7, R8) stops new fixed corners and off-scale gaps.
10. **One Pill or All of Them:** a style choice in the live editor and in Settings goes to one module, a whole bar, or every bar and corner (`modules/bar/PillStyle.js`). A control that does nothing for a module is hidden (`styleControls`), never shown dead.
11. **Every Edge Is a Bar:** side bars and corners get the same islands, fills, borders and editing as the top bar. With a screen frame on, a side bar is the frame's side (`ShellState.bezelLeft/bezelRight`) unless it floats.
12. **The Step Is an Outline:** the stepped border steps in on both long sides, top and bottom (`components/StepShape.js`; other shapes: deeper, double, drop, three). It has no line of its own: a line is drawn only when it measures something (battery, volume, CPU, the song, the day), always in one unbroken piece. A step may also follow the workspace, move with music, or open for a song, a timer or a warning and close again (`StepHost`, `StepNews`). In a notch it sits on the floor, and the whole notch grows.
13. **Lyrics Are Read, Not Watched:** the lyrics widget (`modules/widgets/LyricsWidget.qml`; sheet, line, poster) shows the sung line at full strength and sharp. Ink only between two lines (`LyricsInk`, 0.7 s, started 0.42 s early so the words stand when they are sung). LRCLIB times lines, not words: a whole line lights up, never word by word. It fades away when nothing plays, two minutes into a pause, and 8 s after saying a song has no lyrics.
14. **One Click and It Plays:** the Continue playing widget (`modules/widgets/GamesWidget.qml`; cover, picture, strip) puts the last played game first and large, the next few beside it, then *All games* (the games panel). Clicking any cover plays it, and the cover changes places with the first one in ink (`games/GamesInk`, 0.85 s); at rest every cover is the picture itself, sharp. While a game runs the button leads back to it, and starting a second one is refused in words, never by closing the first. Sizes and places come from `services/widgets/ContinueLayout.js`.
15. **A Dot Is Ten Minutes:** the Your week widget (`modules/widgets/WeekWidget.qml`; days, cover, strip) shows hours played and listened. Filled dots are games and stand above the days, rings are music and hang below, and both sides are named on the chart itself, never only in a key. Every week is drawn to the same measure, so a taller one is a longer one; only a small widget lets a dot stand for more. Pointing at a day reads that day, the arrows look back, and the dots drift in ink from week to week (0.85 s). The history (`services/WeekService.qml`, rules in `services/week/WeekRules.js`) is one local file and counts only while the widget (or Your songs) is on a display.
16. **Every Number Says What It Is:** the Your songs widget (`modules/widgets/SongsWidget.qml`; top, song, strip) writes "14 plays" beside every song; the rings only repeat it. A play is half of a song heard. A click on a song opens its own numbers, and *Your songs* leads back. A cover is asked for only for a song with an album.
17. **The Page Turns With the Song:** the Artist wiki widget (`modules/widgets/WikiWidget.qml`; page, short, records) is about whoever is playing and stays on the last artist when nothing is. Words come first, the pictures follow. The photo becomes the next one in ink (`music/InkPicture`, 0.9 s), and what is missing (no page, lookups off, no connection) is said in a sentence. There is much to read, so it starts on a panel.
