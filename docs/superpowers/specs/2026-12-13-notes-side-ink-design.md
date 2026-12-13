# Notes Side — Inkform motion

Status: approved ("now make it better with inkform and particles and stuff", 2026-12-13; plan stated to the user).
Builds on Notes Side (docs/superpowers/specs/2026-12-13-notes-side-design.md), live since a452380.

## Intent
Make the side panel feel like Inkform — ink and particles — without losing what made it acceptable: the panel stays opaque and
all text stays crisp and full-contrast. Ink lives in MOTION and in transient particles only; at rest the panel looks as today.
(The user rejected two earlier designs as hard to read; readability is binding.)

## Effects
1. Open: the edge ink line crawls down (as now) and sprays ink grains that drift into the panel and settle/fade as it unfolds.
2. Close: the panel's content fades while grains stream from the panel back into the edge line; the line retracts upward.
3. Typing in the scratchpad: a few grains (≤ 6 per key) shed from the caret and fade within ~500 ms. Never over the text being read for more than that.
4. Adding a to-do: the typed line flies from the field to its row as an ink cloud (particles sampled from the text) and resolves into the crisp row text.
5. Ticking: the existing ink strike, then the row bursts into grains as it folds into "N done today".
6. Reuse the existing Inkform particle look (modules/launcher/InkformCanvas.qml, modules/inkfx/*, InkformSilk) — same ink colour, grain size and easing family.

## Fixes folded in (bead chameleon-f0tw)
- Attach to the window focused at keypress; if it hides or moves off-screen while open, fall back to the screen's right edge
  (never sit mid-screen over another window because its target vanished).
- The scratchpad starts with the user's existing scratch notes when notes-pad.txt does not exist yet (one-time seed, newest last); never seed again.

## Constraints
One particle layer (Canvas or ShaderEffect) per panel, running only while an effect is in flight (zero frames at rest, zero when
closed); all gated on shown && !Theme.reducedMotion (reduced motion: no particles, today's behaviour). Particle counts capped so
the open effect holds 120 fps on this laptop. Tokens only (ink = Theme.text family; signal only for the caret/nib). Line caps
(modules ≤350, JS ≤480). QA copies must not change the live compositor (hyprctl write guard + scratch runtime path).
