# Pentad-Inspired Surfaces Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [x]`) syntax for tracking.

**Goal:** Give bar popouts (islands) and the Control Center Pentad's feel — continuous (squircle) corners, spring motion that can reverse mid-way, panels that slide out of the bar with their corners whole — plus bar-wheel levels and warm popout pages.

**Architecture:** Two new pure libraries (`components/ContinuousCorner.js`, `components/Spring.js`) and one driver (`components/SpringTravel.qml`). `BarPopoutMath.panelSvg`, `HerdrGeom.corner` and `PopoutOutline.innerPath` swap round arcs for continuous corners. `BarPopoutStage` and `BentoControlCenter` replace their Bezier reveal animations with `SpringTravel`, and the "slide" style changes from a clip-unroll to a slide out from behind the bar. Bar wheel and page warming are small additive components.

**Tech Stack:** Quickshell (Qt 6 QML), .pragma library JS, Node checks in `tools/*.mjs`.

**Spec:** the Pentad breakdown in this session (pane `pentad-breakdown`); the user approved "build the full spec plan".

## Global Constraints
- **Licence:** Pentad is GPL-3.0-only and chameleon is MIT. Reimplement ideas only: no Pentad code, constants or comments copied. The curve control points and spring presets below are derived independently.
- **Line limits:** modules ≤350 (`DynamicBar.qml` ≤720); components QML ≤250; pure JS ≤480.
- **Theme:** no hex outside Theme; durations via `Theme.animMs`; reduced motion lands instantly; `FrameAnimation` runs only while moving.
- **Cockpit mode:** chamfered bars keep straight 45° cuts. Continuous corners apply only where an arc was drawn.
- **State:** never edit `state/*.json`; no commits unless asked; never touch other agents' QA shells.
- Run `qt-qml-review` lint on changed QML; restart `chameleon.service` and screenshot-verify.

## Review Focus
1. Reopening a panel mid-close (hover back, or click during the Bento close) must reverse smoothly, never jump to 0 or 1 → SpringTravel keeps its velocity (Task 2 test "reverse keeps velocity").
2. Reduced motion or speed 0 must land instantly with no FrameAnimation left running (Task 2 test "reduced lands").
3. Bottom bars must slide panels up out of the bar (mirrored), not down (Task 3, runtime screenshot on a bottom bar via IPC preview is out of reach; covered by a sign check in bar-popouts-check).
4. Small radii (≤1 px) and zero-size panels must produce valid paths: no NaN, no stray "C" (Task 1 tests).
5. Wheel over a module (workspaces, volume) must not also change levels (Task 4: handler ignores `anySlotAt` hits).

---

### Task 1: Continuous corners
**Files:** Create `components/ContinuousCorner.js`, `tools/continuous-corner-check.mjs`. Modify `modules/island/BarPopoutMath.js` (panelSvg A/J helpers), `modules/herdr/HerdrGeom.js` (`corner` round branch), `components/PopoutOutline.qml` (innerPath round turn).

**Interfaces:** Produces `corner(x0, y0, r, ex, ey, xx, xy, fmt) -> string`: two " C" segments from (x0,y0) heading (ex,ey), ending at (x0 + r·(ex+xx), y0 + r·(ey+xy)) heading (xx,xy). In the unit frame the curve is the superellipse n=4 corner: knots (0,0) → (0.8409, 0.1591) → (1,1); controls (0.5,0),(0.6995,0.0177) | (0.9823,0.3005),(1,0.5). `fmt` is an optional number formatter (panelSvg passes toFixed(2)). Arcs keep the same end points, so outlines connect as before.

- [x] Test: end point equals the arc end point; midpoint (0.8409,0.1591)·r; G1 at every knot; r ≤ 0.5 returns a straight " L" to the end; panelSvg(round) contains " C" and no " A"; panelSvg(chamfered) unchanged; HerdrGeom round has no " A".
- [x] Implement; run `node tools/continuous-corner-check.mjs && node tools/bar-popouts-check.mjs`.

### Task 2: Spring engine
**Files:** Create `components/Spring.js`, `components/SpringTravel.qml`, `tools/spring-check.mjs`.

**Interfaces:**
- `step(x, v, target, k, c, dt) -> {x, v}`: exact closed-form damped-oscillator step (under-, critically and over-damped).
- `preset(style) -> {open:[k,c], close:[k,c]}`: "slide" → open [467,43.2] (critically damped, 90 % in ≈180 ms), close [1156,68]; "pop"/"zoom" → open [576,36] (ζ 0.75, ≈3 % overshoot), same close.
- `travel(p, v, to, dt, style, speed) -> {p, v, done}`: dt is divided by speed; a close is done at p ≤ 0.001 (lands 0); an open is done when |1-p| < 0.001 and |v| < 0.03 (lands 1).
- `SpringTravel { target; property: "progress"; velocityProperty; to; running; function go(to); signal finished() }`: FrameAnimation-driven, lands at once when `Theme.reducedMotion` or speed 0.

- [x] Tests: 60 Hz and 144 Hz reach the same state at t=0.3 s (±1e-6); "slide" never exceeds 1; "pop" peaks between 1.01 and 1.05; the close finishes in ≤ 0.2 s from rest at 1; reversing at p=0.5 mid-close starts with the same velocity (no reset); speed 2 takes twice as long.
- [x] Implement; run `node tools/spring-check.mjs`.

### Task 3: Islands slide out of the bar on a spring
**Files:** Modify `modules/island/BarPopoutStage.qml` (revealAnim → SpringTravel; slide style: Translate the stage by `-(1-reveal)·(panel.height + flare)`, mirrored on bottom bars, instead of shortening the clip), `tools/bar-popouts-check.mjs` (source checks).

**Interfaces:** Consumes SpringTravel. `reveal` stays the 0..1 clamp (all existing readers unchanged); new `revealRaw` (may exceed 1) feeds `M.revealScale` only.

- [x] Test (source): the stage has no `NumberAnimation { id: revealAnim`, has `SpringTravel`, and the slide translate sign flips with `isBottom`.
- [x] Implement; restart the shell; screenshot hover-open, mid-close hover-back and click-close on the clock and volume.

### Task 4: Control Center on the same spring + slide
**Files:** Modify `modules/BentoControlCenter.qml` (openAnim/closeAnim/revealOpenMs/revealCloseMs → one SpringTravel; requestClose → go(0); cancelClose → go(1); unroll clip → Translate of the inner item by `-(1-openT)·(slab.height + bleed)` in morph mode).
- [x] Check: file ≤ 350 lines; `node tools/control-center-check.mjs` and `bento-check.mjs` pass; screenshot open, close, and reverse.

### Task 5: Wheel levels on the bar + warm popout pages
**Files:** Create `modules/bar/BarWheel.qml` (WheelHandler: ignores `bar.anySlotAt`; left half ±5 % brightness via `BrightnessService.set`, right half ±5 % volume via `AudioService.setVolume`; off when `ShellState.barValue(barId,"wheelLevels") === false`). Modify `DynamicBar.qml` (one instance), `BarPopoutPage.qml` (Loader stays active once prepared), `BarPopoutStage.qml` (`prepare(name)` on a raw trigger hover, including click-only triggers).
- [x] Test (source): BarWheel ignores slot hits; the page loader expression contains `prepared`.
- [x] Runtime: wheel over empty bar on the right changes the volume; wheel over workspaces still switches workspaces.

### Task 6: Docs + review
- [x] DESIGN.md: rule 5 (motion) → springs; rule 7 → continuous corners and slide-out reveal.
- [x] qt-qml-review lint on changed files; all tools/*-check pass; Concord finish_work.

### Task 7: Finish (user asked to finish the remaining items)
- [x] Island activities: `modules/bar/IslandActivity.js` (pick by priority, powerEvent) + `IslandActivitySource.qml` (charger event 3.2 s, recording clock holds `CaptureService.users` only while shown); ClockModule shows it in place of the timer pill. Test: `node tools/island-activity-check.mjs`.
- [x] Side overflow: `modules/bar/SideFit.js` (budgets from full widths, hidden keys from the inner end); `BarSection.budget` + two `OverflowBadge`s; `BarModuleSlot.overflowHidden`; DynamicBar `sideFit` (single and strip modes; strips with one shared island). Test: `node tools/side-fit-check.mjs`; QA copy with a forced 1100/1500 px centre showed `+4`/`+6` left and `+3` right, no warnings.
- [x] Warm Control Center: `modules/bento/BentoPark.qml`; the bar keeps the loader 20 s after close (`bentoPark`), parked = invisible content, service holds released; keyboard opens rebuild. Live: reopen is mid-slide at 70 ms.

**Not built, by choice:** traced input masks (no current bug); the stretch/"bend" open (DESIGN rule 7 keeps grown-out surfaces' shape).
