# Desk pet v2 ("Cham") — floor, personality, look — design

Status: approved 2026-12-01 (look B, stands on the floor, peeking may overlap a window bottom) · 2026-12-01 · builds on `2026-11-30-desk-pet-design.md` (v1, on branch `feat/desk-pet`).
Figma: `13_Desk_Pet (proposal)` → section "CHAM v2 — look options + floor" (node 127:2).

## Intent and why

The user loves v1's "dumb charm" and wants more of it: a pet that lives along the whole bottom of the screen instead of
one corner, has a little personality, and looks more like a chameleon. Still pure character: he tells you nothing and
does nothing useful. Success: you catch him somewhere new, he reacts to the desktop around him, and he still costs
nothing while he sleeps.

## Goals (all user-approved: "all those", "whole floor and personality")

1. **The floor:** he lives in a full-width strip (120px) above the bottom bar on the main screen, behind windows, and
   wanders anywhere along it. He has a **home corner** (bottom-right) where he goes to sleep.
2. **Colour pickup:** after he settles, his skin takes on the wallpaper colour under him (kept readable).
3. **Tongue snack:** a capture toast or a new notification while he is awake gets one tongue flick toward it.
4. **Window peeking:** when he wanders behind a window, he sometimes pops his head over that window's bottom edge for
   ~1.5s, then ducks back.
5. **Moods by time of day:** night (22:00–06:00) sleepier and dimmer; morning (06:00–11:00) more wandering.
6. **Pet him:** a slow hover over his head closes his eyes (happy arcs) with a little wobble.
7. **New look** (user picks; see Look).

## Non-goals

- Information or alerts; roaming above the floor or across monitors; sound; accessories; multiple pets.

## Anti-goals (failure even if it works)

- Stealing a click from any window or the bar — including while peeking.
- Burning frames or timers while nothing happens (asleep, settled, parked pointer, fullscreen, reduced motion).
- Becoming a pest: peeks and snacks are rare and short; he never sits on top of content for long.
- Unreadable colour pickup (e.g. a near-black body on a dark wallpaper).

## Constraints (from v1, still binding)

Layer `Bottom`; input only in his hit box (body + 24px) via a moving `Region` mask; no cursor polling; all hyprctl via
`Hypr.qml` (refcounted `windowUsers`, event-driven `windowsUpdated`); frames only while `PetBrain.wantsFrames`;
Theme colours only (Matugen `prism/*`, `base`, `surface`, `text`), `Theme.animMs`, no hex, ceilings (modules ≤ 350,
components ≤ 250, pure JS ≤ 480), no `sh -c`; off by default; reduced motion = no motion.

## Approaches

| | Approach | Trade-off |
|---|---|---|
| **A (picked)** | Grow the v1 window to a full-width floor strip; peeking is a second, tiny head-only window on layer `Top` with an empty input mask, created only while peeking. Personality lives in PetBrain as new events/states; colour pickup samples a tiny scaled copy of the wallpaper once per settle. | Reuses all of v1; peeking can never take a click; sampling is a one-off. |
| B | Move the whole pet to layer `Top` so it can be seen over windows. | Rejected: he would sit on top of content and take clicks — the pest anti-goal. |
| C | Multiple corner zones instead of one strip. | Rejected: the user asked for the whole floor; zones feel like teleporting. |

## Design

### Floor

- `DeskPet` window: anchors bottom + left + right on `Quickshell.screens[0]`, height 120, margins = bottom bar reserved
  height and the bezel; physics bounds = window width × 120 (edge margin 30 as in v1).
- Wander hops pick targets anywhere on the floor (a walk of 1–3 hops of 60–220px, biased away from windows' shadows is
  not needed — behind a window he is simply hidden). Going to sleep: he walks back to the home corner first
  (one spring move), then sleeps.
- Corner neighbours (capture toast, notification history, bottom-right decal cluster) make room **only while he is in
  the right-most 360px of the floor**, not whenever the pet is enabled (replaces v1's always-on lift).

### Colour pickup

- New pure `modules/pet/PetColor.js`: `readable(rgb, base) -> rgb` clamps the sampled colour into a readable band
  (HSL: saturation ≥ 0.45, lightness 0.45–0.72) and mixes 25% of `Theme.prismTertiary` back in so he stays "ours";
  node-checked.
- Sampling: an `Image` of `WallpaperService.current` with `sourceSize` ~96×54 inside a `Canvas` that runs
  `getImageData` **once** when he settles (flung → settled, hop done, wake) at his x along the bottom row; no per-frame
  work. Missing/failed image → `Theme.prismTertiary`.
- Skin animates to the new colour over `Theme.animMs(900)`; camouflage blends toward a darkened sample.

### Tongue snack

- While awake (not asleep, not held): a new notification (`NotificationService.activeToasts` grows) or a capture toast
  (`CaptureService` result) triggers one flick aimed at the screen's top-right (toast) or bottom-right (capture).
  Rate-limited to one per 20s. Asleep: nothing (no frames).

### Window peeking

- While wandering, if the floor point he hops to is covered by a window (from `Hypr.clients`, holding
  `Hypr.windowUsers` only while awake), with ~30% chance he peeks: the floor pet hides, a head-only `PetPeek` window
  (layer `Top`, ~56×34, `mask: Region {}` → never takes input) appears at that window's bottom edge, rises 18px, looks
  left/right for ~1.5s, ducks back, and the floor pet reappears. At most one peek per 45s. Not under reduced motion,
  fullscreen or when the window's bottom edge is off the floor.

### Moods by time of day

- Read the hour when scheduling (no timer): night → wake interval ×2.5, camouflage deeper (opacity 0.35), hops 1;
  morning → wake interval ×0.6, hops up to 4; otherwise v1 values. Pure function in PetBrain (`mood(hour)`), node-checked.

### Pet him

- Slow hover over his head: pointer speed < 120 px/s within the top half of his body for ≥ 600ms → state `petted`:
  happy eyes (arcs), a gentle 1s squash wobble, then back to `curious`; ends early if the pointer speeds up or leaves.
  Reduced motion: happy eyes only, no wobble.

### Look

Options in Figma (section "CHAM v2"):
- **A — belly + crest:** a lighter belly, 3 crest bumps on head/back.
- **B — scaled (recommended):** A + sparse darker scale dots on the back + one glass highlight on the top edge.
- **C — B + colour pickup** (C is B once Goal 2 is on; shown for how it reads on a teal wallpaper).

**User picked B.** Drawn in `PetBody` with the same Shape primitives as v1; happy eyes and a
head-only variant (for `PetPeek`) added.

### Files

| File | Change |
|---|---|
| `modules/DeskPet.qml` | floor window, mood, sampling hook, snack/peek triggers (split a `modules/pet/PetSenses.qml` out to stay ≤ 350) |
| `modules/pet/PetBrain.js` | `petted` state, `snack`/`peek` events, `mood(hour)`, home-corner sleep |
| `modules/pet/PetColor.js` | new, pure, node-checked |
| `modules/pet/PetBody.qml` | new look, happy eyes, head-only mode |
| `modules/pet/PetPeek.qml` | new: head-only Top-layer window, empty mask |
| `services/Ui.qml` | `petNearCorner` (set by DeskPet) drives `petLift` |
| `tools/pet-check.mjs` | cases for mood, petted, snack rate limit, peek gating, colour clamp |

## User decisions (2026-12-01)

- **Look B** (belly, crest, scale dots, glass highlight).
- **He stands on the floor:** gravity and a ground line at the bottom of the strip. Hops are arcs, a fling flies and
  lands (small bounce, landing squash), at rest he sits on the ground (toes down); held, he can be lifted anywhere in
  the strip. Colour pickup samples the wallpaper right under him.
- **Peeking may overlap a window's bottom** (~30px of a tiled window, ~1.5s, click-through, ≤ once per 45s).

## Builder-check answers (my calls, for review)

- **Petting vs following:** when the pointer is slow (< 120 px/s) and he has caught up, his follow distance shrinks to 0,
  so the pointer can rest over his head; fast pointer → v1 follow (36px) again.
- **Other floor things:** hop targets and fling bounds keep out of HUD cards and the decal chassis card on the floor
  (same rects `DecalLayer.collidesHudFrame` uses); his hit box never overlaps them while he is settled.
- **Corner lift:** snapshotted when a neighbour appears (no jumping while it shows); amount = floor height 120 + 8.
- **Night camouflage:** one model, colour mix toward `Theme.surface` (day 0.85, night 0.92) × opacity (day 0.45,
  night 0.35); with colour pickup the mix target is the darkened sample.

## Left to the builder

Exact timings within the ranges above, hop distances, peek animation curve, sampling resolution, how DeskPet is split.

## Calls I made (for review)

- Floor height 120px; home corner bottom-right; corner neighbours lift only when he is within 360px of the right edge.
- Peek ~30% of covered hops, max once per 45s, head only, never takes input; snacks max once per 20s.
- Night 22:00–06:00, morning 06:00–11:00.
- Colour pickup keeps 25% of the theme lime so he stays recognisably Chameleon's.
