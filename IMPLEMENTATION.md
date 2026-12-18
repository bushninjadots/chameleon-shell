# Bar workspace overview — implementation notes

Branch `feat/bar-overview`, based on `bbec81d`. Worktree `/tmp/opencode/chameleon-overview`.

## What was built

A new Chameleon bar module, **OVERVIEW**, that opens an ArchEclipse-style workspace overview as a normal bar popup.
It is placeable in any bar section, notch bay, corner dock or vertical rail; the popup itself always grows
horizontally from the bar (or from the notch mouth when the bar is notched).

Two layouts share one data/drag/interaction implementation:

| Style | Default | Layout | Card | Panel |
| --- | --- | --- | --- | --- |
| `strip` | yes | one shallow row, scrolled horizontally when the workspaces overflow | ~226 × 166 at 1920×1080 | ~1210 × 238 |
| `pins` | no | compact responsive grid, up to 5 across, all workspaces shown, vertically scrolled only when it cannot fit | ~262 × 196 at 1920×1080 | ~1406 × 484 (two rows) |

Both keep live previews (`ScreencopyView` via `WorkspaceMini`/`MiniWindow`, `capture: 2`), screen-proportioned
previews, the current-workspace accent rule + `CURRENT`, `+ NEW` (a card in the canvas, a button beside FULL VIEW in the
bar overview), drag-a-window card→card, click-to-focus, middle-click close, click-empty-card switch + close, Esc / pointer-leave close, reduced
motion (no stagger slide), and keyboard navigation (left/right cards, up/down windows, Enter/Space activate, Esc close).

## Files

Added:

- `modules/overview/GridOverview.qml` — plain `Item` body with the shared data props/signals, the strip and pins
  layouts, drag/drop state machine, keyboard/focus ring, horizontal/vertical scrolling and pointer-leave grace.
- `modules/overview/GridCard.qml` — one workspace card (header `NN NAME n WIN`, live mini, empty watermark, `+ NEW`
  card, current/drop/focus rings, accessible name).
- `modules/island/OverviewBody.qml` — shared popup body. Owns the Hyprland wiring: bar monitor, workspace list,
  active workspace, demand-held `Hypr.clients`, reserved work area, wallpaper and focus/move/close dispatchers.
- `modules/island/OverviewPopup.qml` — standalone `IslandPopup` wrapper for side rails / corner docks.
- `modules/bar/OverviewModule.qml` — the placeable bar module: 4-dot grid icon + current workspace number
  (icon/compact/full/vertical densities), `BarWell`, click/Space/Return, `IslandPopupHost` page key `overview`.
- `tools/bar-overview-check.mjs` — offscreen runtime test for both layouts, drag, focus, switch/close, scroll and
  the module/body compile path.

Modified:

- `modules/overview/OverviewMath.js` — `stripMetrics`, `pinMetrics`, style-aware `cardMetrics`, `rowWidth`,
  `gridCols`, `gridWidth`, `gridHeight`, and `barSlots` (the `+ NEW` card is always present, even at 10+ workspaces).
- `modules/island/BarPopoutStage.qml` — `overview` page in `pageMap`, a `BarPopoutPage` + `OverviewBody` component.
  `notchFor(item, force)` + `BarPopoutMath.centralNotch` centre the overview bay on the notch nearest the bar centre
  whenever the bar is notch-shaped, even if the module sits outside a bay.
- `modules/island/BarPopoutMath.js` — `centralNotch`.
- `modules/bar/ModuleCatalog.js` — `overview: "OVERVIEW"` and `overview: "bar/OverviewModule.qml"`. No default module
  list was changed.
- `modules/editor/ModuleInspector.qml` — a small `OVERVIEW STYLE` row (Strip / Pins) under the module's SURFACE tab.

## How it maps to ArchEclipse

- Workspace cards with live window previews at real positions → `WorkspaceMini` with `OverviewMath.miniRects`.
- Current workspace marked → vermilion border/floor rule + `CURRENT`, plus the workspace number in vermilion.
- Drag a window onto another card → `GridOverview.grab/dragTo/release` (windows keyed by address in `WorkspaceMini`, so a drag survives client refreshes), drop resolved
  by hit-testing the cards, dispatch through `Hypr.moveWindowToWorkspace`.
- Click a window to focus → `Hyprland.dispatch` focus by address (same call as the big Super+Tab overview).
- Middle-click closes → `Hypr.closeWindow`.
- Click a card switches workspace and asks the host to close → `goWorkspace` + `closeRequested`.
- Closes on leave / Esc → pointer-leave grace timer (cancelled while dragging) + Esc; the stage/IslandPopup close.
- + NEW card → `barSlots` guarantees a fresh workspace card in both layouts.

## Placing the module

Through SYS.CFG edit mode, drop **OVERVIEW** in any section/bay. Or edit the layout directly (do not add it to the
defaults):

```json
{ "bars": { "top": { "left": ["workspaces", "overview", "pinned"] } } }
```

Notch bays work too:

```json
{ "bars": { "top": { "notches": [{ "edge": "bottom", "pos": 0.5, "width": 300, "depth": 28,
  "modules": ["overview"] }] } } }
```

## Style option

Per-module override key **`style`**: `"strip"` (default) or `"pins"`.

- Inspector: select the module → SURFACE → **OVERVIEW STYLE** → Strip / Pins.
- Raw layout override:

```json
{ "moduleOverrides": { "top.left.overview": { "style": "pins" } } }
```

The module key is the usual `ModuleCatalog.keyOf(barId, section, key)` form (`top.left.overview`,
`top.notch0.overview`, …).

## Verification

Run from the worktree:

```sh
node tools/bar-overview-check.mjs      # PASS bar overview math / PASS bar overview smoke
node tools/bar-popouts-check.mjs       # bar-popouts-check: 47/47 checks passed
node tools/bar-module-contract-check.mjs
```

`bar-overview-check` covers:

- strip metrics (166 high, ~226 wide at 1920) and pins metrics (196 × 262, 5 columns at full panel width);
- 12 workspaces + `+ NEW` = 13 cards in one row, horizontal overflow, current card scrolled into view;
- linear card keyboard movement and window focus/activation;
- drag card→card (correct address/workspace), click focus, middle-click close, card switch + close request;
- pins layout (3 rows at 13 cards, correct row wrap), vertical scroll of the last card into view, drag between pins;
- `OverviewBody` with a `pins` module override (style + panel sizing), `OverviewModule` default style/width and the
  inspector's `style` override round-trip;
- a real `BarPopoutStage` mock: the `overview` page opens, joins the centre notch (`notchHosted`, `notchCx`,
  `notchW`) and sizes its body from the module's style;
- compile of `OverviewBody`, `OverviewPopup`, `OverviewModule`, `GridOverview`, `GridCard`;
- `centralNotch` picks the centre mouth from a 3-notch bar.

Visual checks: offscreen grabs of both layouts were inspected (`/tmp/opencode/ovshot-strip.png`,
`/tmp/opencode/ovshot-pins.png`). They show the strip as one row and the pins as a compact grid, with the empty
watermark, `CURRENT` marker, `+ NEW`, window previews and focus ring in the right places.

`tools/overview-check.mjs` still emits the pre-existing `$HYPRLAND_INSTANCE_SIGNATURE is unset` warning in this
offscreen environment; the overview maths and `CHECK_OK overview` both pass.

## Unverified / risks

- Real compositor interaction (live `ScreencopyView`, focus/move/close dispatches, Hyprland focus grab) was not
  exercised in a running Hyprland session from this worktree; the offscreen harness uses fixed clients and asserts
  the emitted signals.
- The notch join is covered by `centralNotch`/`notchHosted` and the stage compiles, but the exact seam shape under a
  real notch bar was not visually captured here.
- The pointer-leave close is a 420 ms grace over the bay + header; in a pinned popup this deliberately still closes
  on leave (ArchEclipse behaviour).
- With 11-13 workspaces, the pins layout is taller than `maxBodyH` on a 1080p screen and scrolls vertically (by
  design); the strip stays one row and scrolls horizontally.
- No new C++ and no `sh -c`; colours, fonts and motion come from `Theme`.
