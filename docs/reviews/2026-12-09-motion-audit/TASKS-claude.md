# TASK — Claude — motion feel, copy and graph

Bead: `chameleon-gar` · Read `docs/reviews/2026-12-09-motion-audit/REPORT.md` first.
Claim the bead before editing. Stay inside the files below.

## Fixes

### MOTION-1 — Bouncy actually bounces (P2)

`services/Theme.qml:233` has `bouncy.style: "slide"`, so `Spring.preset("slide")` returns the critically
damped `OPEN_SLIDE`; only the bezier arrays overshoot and the graph is not bouncy.

Pick one, keep it honest:
- set `bouncy.style: "pop"` (smallest change), or
- add a `bouncy` style in `components/Spring.js` mapped to a livelier spring (e.g. `OPEN_LIVELY` or a
  slightly bouncier pair) and teach `revealScale`/`revealOpacity` and `BarPopoutMath` the new style if needed.

Files: `services/Theme.qml`, `components/Spring.js`.

### MOTION-2 — Pop copy (P2, copy only)

`revealOpacity` is `clamp(1.4 × p)`; only scale is `0.6 + 0.4p`. Correct the card description/comments to
“scale 60 % → 100 %, opacity fades in from 0”. Do not change the animation unless you update
`BarPopoutMath` and all callers.

File: `modules/customizer/pen/PenMotionCard.qml`.

### MOTION-3 — Reduced-motion graph readout (P3)

`SpringGraph.run()` records `t90` at the first sample when `instant`, so the card shows “90 % 6 MS”. Return 0
and render “INSTANT” (or “0 MS”) under reduced motion.

File: `modules/customizer/pen/SpringGraph.qml`.

### MOTION-4 — Motion preview vs direct set (P3)

`PenMotionCard.qml:29` uses `ctx.risky`, so a motion choice arms the 10 s AutoRevert toast; Reduced motion
uses `ShellState.set` directly. Recommend setting motion directly (it is not destructive) and keeping the
graph/card immediate; if you keep the preview, label it. Test the toast.

File: `modules/customizer/pen/PenMotionCard.qml`.

### MOTION-5 — Speed hint (P3)

`speed` multiplies duration: 0.65× faster, 1.4× slower; `Smooth` is slowest, `Bouncy` slower than M3. Add a
one-line hint (“× is duration; >1 is slower”) to the description or badge.

File: `modules/customizer/pen/PenMotionCard.qml`.

### MOTION-6 — Dead curve tokens (P3)

`spatial` and `emphasizedAccel` are defined and never read. Prism is in progress: do not delete `spatial`
without checking with the Prism owner; either wire it (overview camera / Prism) or mark it reserved. Remove
`emphasizedAccel` or use it for close animations.

Files: `services/Theme.qml`; consumer if wired (`modules/overview/canvas/CanvasMotion.qml` or `modules/bar/Prism*`).

### MOTION-7 — Deduplicate reveal math (P3)

`Theme.revealOpacity`/`revealScale` and `BarPopoutMath.revealOpacity`/`revealScale` are identical. Extract a
pure `components/RevealMath.js` imported by both, or add a comment naming the other copy. Do not let them
drift.

Files: `services/Theme.qml`, `modules/island/BarPopoutMath.js`, callers if extracted.

### MOTION-8 — Hyprland reduced motion (decision — do not implement silently)

`HyprTab` exposes only `animations.enabled` and `animations.speed`; reduced motion does not disable
compositor animations. Record the recommendation and ask the user. If approved later, remember and restore
the previous `animations.enabled`.

## Do not touch

`services/state/StateValidator.js`, `services/state/ThemeState.qml`, `tools/state-check.mjs` — Codex owns
those. Do not edit `docs/reviews/2026-12-09-motion-audit/REPORT.md`; write your own log.

## Verify

```bash
/usr/lib/qt6/bin/qmlformat services/Theme.qml components/Spring.js modules/customizer/pen/PenMotionCard.qml \
  modules/customizer/pen/SpringGraph.qml modules/island/BarPopoutMath.js >/dev/null
node tools/state-check.mjs
bash tools/smoke.sh --static
```

Visual QA: use an offscreen `ShellRoot` copy (as the 2026-12-08 audit did), not the live desktop. Check the
MOTION card at 100 % and with Reduced motion on; confirm the graph and the two readouts.

## Acceptance

- Bouncy’s spring is lively (or the style is renamed and the graph says what it is).
- Reduced-motion graph reads instant/0, not 6 ms.
- Motion changes no longer arm a surprising revert (or the preview is labelled).
- `spatial`/`emphasizedAccel` are either wired or documented as reserved/removed.
- Static gate clean; no regression in `SpringTravel`/Bento/popouts.

## Log

One line per fix in `docs/reviews/2026-12-09-motion-audit/fixes-motion-claude.md`:
`MOTION-1 · bouncy style … · files · checks`.

Then `hc send t66` the coordinator: bead id, files, check results.
