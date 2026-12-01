# Fused notch motion morphs the bezel plate — FR-07 / `chameleon-118`

Branch `fix/fused-notch-motion`, based on `main` `b84a4da` (frames-6/FR-01 included; the parent
notch/extender work landed on main in `a90cbe9`). Not merged, not pushed.

## Problem
In fused frame mode the bar's notch animates (`extend` / `fold-in` / `fold-away`) but `ScreenBezelLayer`
kept cutting the plate from `ShellState.bezelTopNotches` / `bezelBottomNotches`, i.e. the static configured
bays. The bay grew while its opening stayed at the resting depth.

## Fix
- `NotchFit.plateBays(notches, edge)`: copies the bar's effective bays for the plate edge (`""` = every bay for
  a bottom bar, `"bottom"` = the top bar's hanging notches), dropping zero-width/depth entries.
- `DynamicBar.plateBays`: `NotchFit.plateBays(notchList, …)` only when `frameMode === "fused"` **and**
  `nmBehavior !== "static"`. A static bar publishes nothing, so the shipped static path handles it.
- `FrameNotchReporter` (`QtObject`): pushes `plateBays` to `Ui.frameNotches["<output>:<barId>"]` and clears the
  entry on destruction. It is non-visual on purpose: a 0×0 `Item` child in the window tripped Qt's
  `QQuickItem::stackAfter` warning when a fused state loaded.
- `ScreenBezelLayer.cut()`: prefers `Ui.frameNotches[...]` and falls back to
  `ShellState.bezelTopNotches` / `bezelBottomNotches` when the map entry is empty.
- `bezelCutTop/Bottom` are untouched: they still use the resting notch depth, so Hyprland's window gaps never
  reflow while the drawn plate moves. `WlrLayer.Bottom` (FR-10) is unchanged, and FR-01's finish paths are
  untouched by the rebase.

## Verification
- `node tools/notch-fit-check.mjs`: 35/35 (adds plate copy + edge filter + zero-width cases).
- `node tools/geometry-check.mjs`: 22/22 (adds "live bay depth 12→36 deepens the plate cut", +24 px).
- QML lint: no errors on the changed files.
- Isolated 922×993 nested compositor, fused `cyber-cockpit` state, test-only IPC getter (never committed):

| state | `Ui.frameNotches["WAYLAND-1:top"]` | `bezelCutTop` |
|---|---|---|
| rest | depth 14, slope 14 | 44 |
| notch open (edit trigger) | depth 36, slope 26.1 | 44 |
| closed | depth 14, slope 14 | 44 |
| behavior `static` | `{}` (fallback to ShellState) | 44 |

The cutout path itself is `G.cutoutBase(...)` over these bays; the geometry test proves the depth change
reaches the path. No QML errors or binding loops in the log; reload with the fused state logs no `stackAfter`
(the warning seen while applying the preset also reproduces on the pre-change tree and is unrelated).

## Remaining
- Runtime pixel capture is still unavailable in this session (`grim` inside the nested compositor times out;
  the live workspace cannot be borrowed). The state probe above is the runtime evidence.
- Hidden `+N` modules still have no affordance; unchanged from the parent branch.
