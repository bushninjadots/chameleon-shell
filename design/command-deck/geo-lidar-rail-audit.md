# geo-lidar Spine & Rail Audit

Source: `~/Projects/geo-lidar` (Pleamar shell `shells/geo-odradek`). Read 2026-11-29: `shaders/left_vernier.wgsl` (129 lines), `shaders/odradek_hud.wgsl` (65), the `vernier` surface and `NAV_RAIL` / `TIME_DEPTH_RULER` groups in `scene.plm`, their fact feeds in `scene.luau`, the Super+Scroll binds in `hypr/geo-odradek.lua`, and `SPEC.md` §4.

geo-lidar has no interactive side rail. It has **three rails**, each doing one job, and only one of them takes input:

| Rail | Where | Job | Input |
|---|---|---|---|
| Left bezel vernier | 24 px, full height, left edge | Ambient telemetry: CPU/GPU/RAM, terrain elevation + scan pulse, battery/network | None (`keyboard: none`) |
| NAV_RAIL | bottom-left, 780 px line at height−30 | Key hints that rewrite themselves for the current layout | None |
| Time-depth ruler | bottom-centre, 480 px | Scrubs the terrain through "geological time", −1.0 to +1.0 | Super+Scroll steps 0.1, Super+middle-click resets |

## 1. What the left vernier does

- **Telemetry only.** Eight values feed one shader: `v.cpu`, `v.gpu`, `v.mem` (upper band), `sub.elev` + `1 − sweep` scan pulse (middle band), `sub.bat`, `sub.net` (lower band), plus `ret.heat` tinting the CPU/GPU fill amber as load passes 80 %.
- **No text, no clock.** The shader never reads `s.time` or the pointer, so it repaints only when a spring moves: 0 % idle GPU.
- **Jitter gate.** `scene.luau:592-603` quantizes elevation, battery and network to 5 % steps and only writes a fact when it moves ≥ 0.05, so noise never wakes the 120 ms springs.
- **Reserves its edge.** `reserve: 24 while vern.on`: an exclusive zone, so windows never sit under it. Hidden in the `DOSSIER_SPLIT` layout and while fullscreen is paused, with a 120 ms fade-out so a closed frame never ghosts.
- **Config:** one bool, `substrate_vernier`, in the CALIBRATE tab ("LEFT VERNIER 24PX").

## 2. Visual design, proportions, ticks, motion

Geometry at 24 px wide (x measured from the left edge):

| Element | Geometry |
|---|---|
| Chassis | pure `#000000`, 0.96 alpha, 1 px right-edge hairline `#2a2e35` |
| Bands | upper 0.02–0.32 h, middle 0.35–0.65 h, lower 0.68–0.98 h |
| Band separators | 1 px at 33.5 % and 66.5 % h, accent at 75 % |
| Bars | two 4 px columns, x 3–7 and 8.5–12.5; one 9.5 px column (3–12.5) for the middle band |
| Segmentation | cells every 4 px (upper/lower, 28 % gap), 3 px (middle, 22 % gap): the "micrometer" read |
| Ticks | minor every 6 px, 4 px long (x w−5…w−1); major every 30 px, 8 px long (w−9…w−1), bone at 75 % |
| Needles | RAM: 1 px bone line across the upper band; elevation: 2 px accent+bone needle, x 2–15 |
| Colour ramp | hypsometric: trench teal `#0d3b52` → contour slate `#363d4a` → survey amber `#d4a359` |
| Motion | every value on a 120 ms spring; scan pulse is a gaussian (σ 14 px) travelling down the middle band |

The retired `odradek_hud.wgsl` (24 px six-blade aperture reticle; rotation a third of a turn per scan, closure spring that overshoots, amber past 80 % heat) follows the same rule: no time, no pointer, repaint only on a spring.

## 3. NAV_RAIL and the time-depth ruler

- **NAV_RAIL:** a 1 px `#2a2e35` line with a 2 px × 8 px accent cap at its start, and one 11 px text line above it at 55 % opacity, generated each update from state: `SUPER+ [SPC] SCAN · [V] <layout> · [M] <sensor> · [=/-] ZOOM · [T] <theme> · [TAB] GLOBE`. It moves right of the dossier column in that layout. The hints change with the mode, so they never lie.
- **Time-depth ruler:** a 480 px bone line, 21 ticks every 24 px (10 px majors every 5), a 3 px × 24 px accent marker with a 10 px cap riding a spring, an explicit readout (`+0.40`), end labels that brighten only on their side, and a plain-language hint line naming the reset gesture.

## 4. What is already in Chameleon

- The vernier's three bands, separators, graduated ticks and needle are already ported as **HUD.04 // TELEMETRY_SCALE** (`modules/hud/OpticalGaugeWidget.qml`, static marks in `VernierMarks.qml` since Wave 4), drawn with Theme tokens instead of the hypsometric constants.
- `ScreenBezelLayer.qml` draws the bezel frame with vernier ticks (`bezel.vernierTicks`), but they're decoration only: no data, no input.

## 5. What to port or fuse

**Into Concept 3 (Aperture Spine):**

1. **The tick ruler as an index, not decoration.** Put the spine's outer 1 px ruler on the same 6 px minor / 30 px major cadence, but make every major tick a **group anchor** (KEYS, GIT, ARCH, HYPR, CHAMELEON, FISH/BIN). Hovering a tick jumps the list; the lit tick is the scroll position. That gives geo-lidar's purely decorative ruler a job.
2. **Three bands → three zones.** Top cap = `UPD` cartridge, middle = the list, bottom cap = `CAPTURE` cartridge, divided by 1 px separators at the same 33 %/66 % rhythm when the list is short.
3. **Needle = selection.** The 2 px accent needle with a bone pip marks the selected row on the ruler. It rides a 120 ms spring.
4. **Jitter gate.** Any live readout on the spine (update count, recording timer) only updates on a real change, never on a timer while closed.
5. **Context hint rail.** One NAV_RAIL-style hint line at the foot of the leaf, generated from the selected item's actions (`⏎ RUN · ⇧⏎ BG · Y COPY · P PIN · ? HELP`), so hints never list an action the item can't do.

**Into `ScreenBezelLayer.qml`, later and optional:**

6. **Live vernier on the left bezel.** Feed the bezel's existing tick strip with the same quantized CPU/RAM/battery values as HUD.04, so the frame itself becomes the ambient gauge (zero text, repaint on change only). It fits the cockpit presets and stays off in minimal ones.

**Rail ideas beyond geo-lidar:**

7. **Scrub rail for history.** Reuse the time-depth ruler's marker-on-ticks pattern for frecency: Super+Scroll over the spine scrubs back through recently run commands (most recent at the centre tick).
8. **Edge hot-strip.** A 2 px invisible strip at the spine's edge: hovering it for 300 ms peeks the spine without the hotkey (reuses DynamicBar's reveal-edge pattern).

**Do not port:** the hypsometric teal/amber constants (Chameleon colours come from Matugen through `Theme`); the always-on 24 px exclusive zone (the deck is summoned, not resident); text-free design for the deck itself (the deck exists to be read).
