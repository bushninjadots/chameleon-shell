# Desk pet ("Cham") — design

Status: draft for approval · 2026-11-30 (builder check done; user answers folded in)
Inspiration: `~/Downloads/ui ideas/some effect somwhere/mp4sm-0bb704ef.mp4` (a jelly blob you grab and fling; squash & stretch, eyes track the cursor).
Repo rules: `AGENTS.md`, `ARCHITECTURE.md`, `DESIGN.md`, `.claude/rules/*`.

## Intent and why

Pure character: a small creature living in the bottom-right corner of the screen that is a little reactive to
the mouse. It tells you nothing and does nothing; it is there to give the desktop some life. Success: it feels
alive when you approach it and invisible when you don't.

## Goals

- A jelly blob (~44px) in a corner zone in the bottom-right of the desktop, **behind windows** (bare desktop only).
- Wanders a little, then falls asleep and camouflages; wakes and gets curious when the pointer comes near.
- Grab and fling: squash & stretch along the motion, momentum, wobble back to round.
- Chameleon character: body in the live Matugen palette (B), two independently swivelling eyes (A), prism rim + one
  glint only while held (C).

## Non-goals

- Information or notifications (no reacting to events, agents, CPU) — maybe later, not now.
- Living in the bar, walking across the whole screen, multi-monitor roaming.
- Sound, speech bubbles, accessories, multiple pets.

## Anti-goals (failure even if it works)

- Stealing clicks from any window (it lives behind them, so it never can).
- Burning CPU/GPU while nothing is happening (asleep must be fully static: no frames, no timers ticking per frame).
- Animating over fullscreen video/games, on the lock screen, or with reduced motion on.
- Looking like a cartoon pasted on top: it must read as part of Chameleon (Theme colours, light, rim).

## Constraints

- No cursor polling (ARCHITECTURE: never poll `hyprctl cursorpos`). The pet only knows the pointer while it is over
  the pet's own input area.
- Layer `Bottom` (behind windows, like `DecalLayer`). Input area = the pet's hit box + ~24px margin, moving with the
  pet (`PanelWindow.mask` Region bound to an Item); clicks pass everywhere else. On the bare desktop this area senses the
  pointer in every state, including asleep (user decision after the builder check: option "behind").
- Zero idle burn: per-frame updates (`FrameAnimation`) only in awake states; asleep = no running animations.
- Reduced motion: no wander, no physics — it sits awake and static, eyes still turn (instant) to the pointer.
- Colours only from `Theme` (no hex), durations via `Theme.animMs`, file ceilings (modules ≤ 350, components ≤ 250,
  pure JS ≤ 480), no `sh -c`.
- Off by default; a SYS.CFG toggle and IPC turn it on.

## Approaches

| | Approach | Trade-off |
|---|---|---|
| **A (picked)** | QML `Shape` body with ~8 spring-driven control points + two eye shapes; behaviour and physics in a pure `.pragma library` JS module checked with node; `FrameAnimation` only while awake. | All existing stack, no deps, testable physics; outline smoothness depends on the point count. |
| B | Fragment-shader (SDF / metaball) body driven by stretch/axis/wobble uniforms. | Smoother organic edge, but eyes/rim layered on top, GLSL per tweak; still needs the JS physics. Possible later upgrade. |
| C | Pre-made Lottie / sprite animations. | Rejected: can't follow a real drag, can't recolour, no Lottie in Quickshell. |

The user picked **A**.

## Design

### Window and zone

- `modules/DeskPet.qml`: one `PanelWindow` anchored bottom + right on the primary screen
  (`Quickshell.screens[0]`), layer `Bottom` (behind windows), `exclusionMode: Ignore`, transparent, zone 280×180 px,
  sitting above the bottom bar's reserved height (`ShellState.bottomBarReservedHeight`, like the OSD). Visible only where
  no window covers the corner; a fullscreen window covers it, so no extra fullscreen hiding is needed for visibility —
  but frames still stop while the focused workspace has a fullscreen window (`HyprlandWorkspace.hasFullscreen`).
- `mask`: a `Region` bound to the pet's hit-box Item (body bounds + 24px), so only that area takes input.
- Loaded only when enabled (`Loader` in `shell.qml`, `active` bound to the setting) — disabled costs nothing.

### States (pure logic in `modules/pet/PetBrain.js`)

| State | Enters when | Does | Frames |
|---|---|---|---|
| `sleep` | 30s with no pointer and no wander left | camouflaged: body fades to ~35% opacity in `Theme.surface`, eyes closed (two short dashes) | none |
| `wander` | wakes on its own (one-shot timer 20–60s after sleep) or after losing interest | 1–3 short hops to random points in the zone, then `sleep` | only during a hop |
| `curious` | pointer enters the input area | eyes lock on, tints to the accent, follows the pointer at a small distance inside the zone | yes |
| `held` | press on the body | follows the pointer with lag; stretch along velocity; eyes squint; rim on + one `GlintPulse` | yes |
| `flung` | release with speed | momentum + friction, bounce off zone edges with squash, settles | yes, until at rest |

Pointer leaving the area → `curious` keeps watching 2s, then `wander` → `sleep`.

### Physics (`modules/pet/PetPhysics.js`, pure, node-checked)

- `step(state, dt, input) -> state`: position/velocity with a critically-damped spring toward a target; friction for
  `flung`; edge bounce with restitution ~0.4.
- `deform(velocity, impact) -> { stretch, angle, squash }`: stretch grows with speed (capped, area-preserving:
  sx·sy ≈ 1); impact squash decays with a spring (the wobble).
- `eyes(petPos, pointer, t) -> [angleL, angleR]`: each eye eases toward the pointer at a different rate; with no
  pointer one eye drifts (the chameleon look).
- Settle: `atRest(state)` when speed and wobble fall below thresholds → stop frames.

### Look — character option C "jelly" (picked; Figma `13_Desk_Pet (proposal)` → CHARACTER OPTIONS)

- Character: the round jelly body with chameleon parts: two **turret eyes** on top (cone-like bulges with a small pupil,
  swivelling independently), a **casque** nub on the head, a **spiral tail** at the back that uncurls when flung and
  curls back when it settles, **toe nubs** that grip the bottom edge at rest, faint vertical **side stripes**
  (`Theme.base` ~30%), and a **tongue flick** (`Theme.prismPrimary`) that shoots toward the pointer once when it gets
  close (curious → one flick, ~250ms out-and-back via `Theme.animMs`; none under reduced motion).
- Body: `Shape` path through 8 control points on a circle, displaced by `deform`; fill = `Theme.signal`-free palette
  colour (Matugen primary container family from `Theme`; camouflage blends toward `Theme.surface`/`Theme.base`).
  Exact token is a builder choice from existing Theme tokens — no new hex.
- Eyes: two dark ovals (`Theme.base`) with a small light pupil; squint = flattened ovals.
- Held: `PrismRim` around the body path + one glint (`GlintPulse`) on grab; rim off when released.
- No shadow under it (keeps it flat like the rest of the UI).

### Settings and entry points

- `ShellState.hud.pet = { enabled: false }` default (in `services/state/HudState.qml`); SYS.CFG toggle "Desk pet"
  (DecalsFxCard, next to Prism glass); IPC `chameleon pet` toggles it.

### Sharing the corner (user decision)

- While the pet is enabled: the bottom-right decal stamp cluster (`modules/DecalLayer.qml`) hides, and
  `CaptureToast` and the notification history/toasts on the right edge shift up by the pet zone height while they show,
  so nothing overlaps the pet. They return to their usual spot when the pet is off.

### Gating

- Stop all frames while the focused workspace on the pet's screen has a fullscreen window (event-driven via
  `HyprlandWorkspace.hasFullscreen`, no polling) or the setting is off. The lock screen covers it and it is asleep by
  then, so no lock gate (decided).
- Reduced motion: as in Constraints.

### Files

| File | Change |
|---|---|
| `modules/DeskPet.qml` | new: window, mask, input handlers, frame loop, drawing (≤ 350) |
| `modules/pet/PetBrain.js`, `modules/pet/PetPhysics.js` | new, pure |
| `tools/pet-check.mjs` | new node check |
| `shell.qml` | Loader + IPC `pet` |
| `services/state/HudState.qml` | `pet.enabled` default |
| `modules/customizer/DecalsFxCard.qml` | toggle (writes `hud.pet.enabled` via `ShellState.set`; no auto-revert — decided) |
| `modules/DecalLayer.qml` | hide the bottom-right stamp cluster while the pet is on |
| `modules/CaptureToast.qml`, `modules/notif/NotifToasts.qml`, `modules/notif/NotifHistory.qml` | shift up by the pet zone height while the pet is on |

## Left to the builder

- Exact sizes/timings within the ranges above, the body colour token, eye drawing details, spring constants.
- Whether body + eyes split into a `components/PetBody.qml` to keep `DeskPet.qml` under its ceiling.

## Calls I made (for review)

- Primary screen only; zone 280×180 above the bottom bar.
- Off by default; toggle in SYS.CFG next to Prism glass; IPC `pet`.
- Sleep after 30s without the pointer; wake on its own every 20–60s for a short wander.
- Settings live in `hud` state (it is a desktop decoration, like HUD cards).
