# Frame, notch, and state audit follow-up · 2026-12-02

This pass verifies the assigned portions of [the November audit](REPORT.md) and [the frame and notch reviews](../docs/reviews/). It used a copy of the active QML checkout, temporary state, and a nested Hyprland 0.57.2 instance. The nested compositor socket and instance signature were tied to the child process before sending commands. A separate offscreen Qt fixture exercised the actual notch and expander QML with synthetic input.

## FR-10 · Maximized window clearance

**Pass for the resting fused plate.** The top bar reported exclusive zone 0 and a resting cut of 50 px. Hyprland reported applied `general:gaps_out = 57 18 18 18`. An isolated Kitty client in internal maximized mode 1 began at x=19, y=58, leaving 8 logical px between the client and the resting cut. This does not require adding an exclusive zone. The mode was set explicitly through Hyprland’s [fullscreen-state dispatcher](https://wiki.hypr.land/configuring/core/dispatchers/#fullscreen_state), and the client reply confirmed the state and bounds.

The animated notch reached approximately 34 px from a 16 px rest while the cut used for gaps stayed fixed. The resting result is not a guarantee of zero occlusion during transient animation. The runtime plate follows the live bay while Hyprland keeps the stationary clearance to avoid shifting windows. This pass did not sample the pixels where the expanded plate and window region intersect.

## Notch and expander verification · chameleon-9tv.3

| Check | Result |
|---|---|
| Pointer pinning | Offscreen Qt mouse clicks on the real notch lip and expander chip pinned and unpinned both. This verifies the QML handlers. |
| Event reveal | In Qt, the workspace event opened both controls and the temporary reveal expired. A real nested Hyprland workspace focus event drove the fused notch from 16 to approximately 34 px and back. |
| Keyboard | Space pinned an already-focused expander and Escape cleared the pin while leaving focus on that chip. Both live nested top bar surfaces requested layer-shell keyboard mode 0 (None). The notch lip has no keyboard action or focus target. Keyboard entry from the desktop and return from child controls need a product change. |
| Fused and tabs ownership | Fused had one published live bay. Switching to tabs cleared the count and yielded zone 0. Floating reserved 62 px in the tested setup and also cleared the live plate. |
| Mixed scale and output | Native nested output at scale 1 and a headless output at scale 1.25 produced distinct `WAYLAND-1:top` and `HEADLESS-1:top` owners. Both reported one fused bay and animated on workspace change. The static cut and managed gap stayed unchanged on both. |
| Overflow | A 120 px expander with four accepted modules reported three hidden. Its `+3` is a label. The fitted notch badge uses the same label-only pattern. Neither badge exposes a pointer or keyboard path to the hidden modules. |

Open product issues: **chameleon-3un** for keyboard entry and focus return, **chameleon-g6x** for the overflow route. Runtime coverage here is limited to the tested compositor, a synthetic second output, and a workspace event. It does not cover physical multi-display pointer traversal or each event source.

## Settings and persistence

- Invalid base64, a radius of −999, and an unknown state domain returned `ERR:` and preserved the tested radius. This rechecks CH-A01 and CH-A02.
- A 19 px radius reached the isolated geometry JSON and survived restarting Quickshell. Unsetting it removed the explicit value.
- The effective clock radius moved from module 23 to bar 21 to global 19 as overrides were removed. Both the resolved value and reported owner matched.
- The real SYS.CFG preview controller took a 27 px edit through **Keep**, explicit **Revert**, and the 10-second timer expiry. Revert and expiry restored 19 px, including the on-disk value after expiry. This used the same controller methods as the UI, invoked through a harness-only IPC hook.
- Tested the geometry radius as a representative input. Per-leaf validation, inspector pointer editing, and full state equivalence across restart still need separate coverage.

## Presets and frame geometry

- `rounded-islands → tactical-cockpit → rounded-islands` restored identical serialized layout, geometry, and theme snapshots in the tested state.
- With a solid bezel and a top notch bar, numeric runtime checks distinguished fused (50 px cut, zone 0), tabs (42 px cut, zone 0), and floating (4 px cut, zone 62).
- All nine shipped presets loaded through runtime IPC. With both bars active, all nine top/bottom combinations of fused, tabs, and floating resolved to the requested modes. Fused and tabs reported zone 0 on each edge. Floating reserved 42 px at the top and 38 px at the bottom in this fixture.
- A well-formed but missing preset returned `OK` and left the layout unchanged. The asynchronous loader logged the missing name. Caller-visible failure handling is tracked as **chameleon-945**.
- `state-check.mjs`, `frames-check.mjs`, `geometry-check.mjs`, `notch-fit-check.mjs`, and `bar-presets-check.mjs` passed. The preset suite checked all nine shipped preset files and offscreen bar loading.
- This is a geometry and behavior replay. The archived [frame crop sweep](REPORT.md#frame-matrix-grading) remains the evidence for strokes, joins, and pixel clearance across finishes.

## IPC side effects

- Power opened and closed through IPC, with internal visibility checked after each call. No power action was selected.
- `LOCK_PREVIEW=1` exited successfully in the isolated compositor. It used the preview surface only.
- Screenshot IPC reached the real screenshot helper. A mock supplied a fixed 48 × 32 blank image and a fixed region. Region used `-g 10,20 48x32`, window used the nested client geometry, and screen selected the nested output. The clipboard sink was stubbed and no desktop pixels were read or saved.
- Safe reset restored default reduced motion and disabled the configured bezel, on isolated state only.

## Issue disposition

`chameleon-n1t` passed and closed. `chameleon-9tv.3` closed as a verification task with the two product issues above. The stale frames umbrella `chameleon-fyj` closed after triage. V-12 and R10 remain tracked under `chameleon-p3y` and `chameleon-ig8`. Bento epic `chameleon-cnz` closed after all five child issues were confirmed complete.
