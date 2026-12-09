# Motion audit — 2026-12-09

Read-only audit of the motion system. State restored after the probe: `motion=bouncy`, `reducedMotion=false`.
This file is the shared brief for the two fix tasks; do not edit it while working — write your own
`fixes-motion-<agent>.md` beside it.

## What exists

| Place | Controls | Scope |
|---|---|---|
| STYLE › MOTION (`modules/customizer/pen/PenMotionCard.qml`) | 8 presets, Reduced motion, spring graph | Global QML style + duration scale + curves |
| BAR › Motion (`modules/customizer/BarMotionCard.qml`) | Auto-hide/reveal, notch behaviour, ticker | Per-bar reveal and notch movement |
| WINDOWS (`modules/customizer/HyprTab.qml`) | Animations on/off, speed | Hyprland window animations only |
| DESKTOP / surfaces | Wallpaper transition, overview ink, visualisers | Own settings, partially theme-aware |

The preset sets `style` (`slide`/`fade`/`pop`/`zoom`), `speed` (duration multiplier), and four bezier arrays.
`Theme.animMs(ms)` is `round(ms * speed)` and has 266 call sites. `SpringTravel` uses `Theme.motionStyle` and
`Theme.motionSpeed`. `speed > 1` means slower.

## Findings and required fixes

### Codex — state and validation

1. **`theme.motion` has no value validation (P2).**
   - `chameleon set theme motion nonsense` returns `OK`; `get` returns it; `Theme.motionName` keeps it and
     `motionPresets[name] || motionPresets.m3` silently runs M3. The picker has no active chip and the badge
     reads the raw value (`PenMotionCard.qml:20`).
   - Add a `theme.motion` rule to `services/state/StateValidator.js` accepting only
     `m3 snappy fluid bouncy smooth fade pop zoom`, with `ERR: theme.motion must be …`.
   - Keep the list in sync with `services/Theme.qml` `motionPresets`; add a `tools/state-check.mjs` case that
     parses the keys from `Theme.qml` and asserts the validator list matches (so they cannot drift).
   - Add rejection cases for `nonsense`, `42`, `null`, and acceptance for all 8.
   - Files: `services/state/StateValidator.js`, `services/state/ThemeState.qml` (comment only),
     `tools/state-check.mjs`.
   - Do **not** edit `services/Theme.qml`; Claude owns it.

### Claude — feel, copy and graph

1. **“Bouncy” does not bounce the spring surfaces (P2).**
   - `bouncy.style = "slide"` (`services/Theme.qml:233`), so `Spring.preset("slide")` returns the critically
     damped `OPEN_SLIDE`; only the bezier arrays overshoot, and `SpringGraph` plots the non-bouncy spring.
   - Make `bouncy` use a lively spring: either set `style: "pop"` or add a `bouncy` style mapped to
     `OPEN_LIVELY` (or a slightly livelier pair) in `components/Spring.js`, and update `revealScale` if a new
     style is added. Keep `SpringGraph` honest (it reads `Theme.motionStyle`).
   - Files: `services/Theme.qml`, `components/Spring.js`.

2. **Pop opacity starts at 0, not 60 % (P2, copy only).**
   - `revealOpacity` is `clamp(1.4 × p)`; only scale is `0.6 + 0.4p`. Correct the card description (and any
     comment) to “scale 60 % → 100 %, opacity fades in from 0”. Do not change the animation unless you also
     update `BarPopoutMath` and all callers.
   - Files: `modules/customizer/pen/PenMotionCard.qml`.

3. **Reduced-motion graph shows ~6 ms (P3).**
   - `SpringGraph.run()` records `t90` at the first sample when `instant`; show 0 / “INSTANT” instead.
   - Files: `modules/customizer/pen/SpringGraph.qml`.

4. **Motion preset arms the 10 s revert (P3).**
   - `PenMotionCard.qml:29` uses `ctx.risky`, so a motion choice reverts unless KEEP is pressed; the
     Reduced-motion toggle uses `ShellState.set` directly. A motion preference is not destructive: set it
     directly like reduced motion, or explicitly label the preview. Pick one and test the toast.
   - Files: `modules/customizer/pen/PenMotionCard.qml`.

5. **Speed semantics are confusing (P3).**
   - `speed` multiplies duration: 0.65× is faster, 1.4× slower, `Smooth` is slowest, `Bouncy` is slower than
     M3. Add a one-line hint (“× is duration; >1 is slower”) to the card description or badge.
   - Files: `modules/customizer/pen/PenMotionCard.qml`.

6. **Dead curve tokens (P3).**
   - `spatial` and `emphasizedAccel` are defined in every preset and never read. Prism work is in progress:
     do not delete `spatial` without checking with the Prism owner; either wire it (overview camera / Prism)
     or mark it reserved. Remove `emphasizedAccel` or use it for close animations.
   - Files: `services/Theme.qml`; if wired, the consumer (`modules/overview/canvas/CanvasMotion.qml` or
     `modules/bar/Prism*`).

7. **Duplicate reveal math (P3).**
   - `Theme.revealOpacity`/`revealScale` and `BarPopoutMath.revealOpacity`/`revealScale` are identical. Either
     extract a pure `components/RevealMath.js` imported by both, or add a comment naming the other copy.
     Do not let the two drift.
   - Files: `services/Theme.qml`, `modules/island/BarPopoutMath.js`, callers if extracted.

8. **Hyprland reduced motion (decision, not a silent fix).**
   - `HyprTab` only exposes `animations.enabled` and `animations.speed`; Reduced motion does not disable
     compositor animations. Do not auto-disable a user preference. Record the recommendation and ask the
     user; if approved, remember and restore the previous `animations.enabled`.
   - Files: none until approved.

## Verified good (do not regress)

- All 8 preset keys match the picker; `SpringTravel.speed` reads `Theme.motionSpeed`.
- `settled` zeroes startup animation; reduced motion lands springs and reveals.
- Reduced-motion coverage on infinite loops and visualisers (Herdr, EqBars, NowPlaying, PetBadges, Relay,
  Reactor, ShardPlayerCard); wallpaper transitions skip shader/native under reduced motion.
- Motion and reducedMotion survive look presets (`StateHelpers.js:45,48`).
- Notch/ticker durations use `animMs`; their intent delays are separate.
- `SpringGraph` plots the actual open/close springs.

## Rules for both

- Read `AGENTS.md`, `ARCHITECTURE.md`, `DESIGN.md`, `PRODUCT.md` first.
- Claim your bead before editing. Stay inside your file list; ask before touching the other's files.
- No commits, no `git add`, no pushes, no `chameleon.service` restart, no `state/*.json` edits.
- `qmlformat` every changed QML; `node tools/state-check.mjs`; `bash tools/smoke.sh --static`.
  For visual changes use an offscreen QA copy, not the live desktop.
- Log one line per finding in `docs/reviews/2026-12-09-motion-audit/fixes-motion-<agent>.md`:
  id · what changed · files · checks.
- Report to the coordinator (`hc send t66`) with the bead id and the check results.
