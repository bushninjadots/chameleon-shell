# Extender & notch fixes — `fix/extender-notch`

Branch `fix/extender-notch` (worktree `.worktrees/extender-notch`), based on `1f69166`.
Scope: audit findings for the notch housing/content fit, bottom baseline, expander width budget and trigger
stability. No merge, no push; `main` and its uncommitted work are untouched.

## What changed

### One geometry source: `modules/bar/NotchFit.js` (new, pure JS)
- `effective(base, progress, behavior, extDepth, extWidth)` — the animated bay list that used to be inlined in
  `DynamicBar`. **`extendWidth = 0` stays 0** (depth-only extension); only a missing value falls back to 140.
- `content(notch, boxWidth, barH, contentW, contentH, bottom)` — the rectangle content may occupy, computed once
  for top and bottom: shoulder inset taken at the content band's far edge, radius + 2 px, vertical centring, and a
  compact flag. `visible` now has a **12 px floor** (below that there is no honest row, so nothing is painted).
- `fittedKeys(keys, widths, maxW, spacing, reserve, unknownW)` — greedy whole-module fit; an oversized single
  module is hidden whole instead of being sliced.

`tools/notch-fit-check.mjs` (new) exercises it without a compositor: 31 checks, including the 300×16 preset bay,
the 160×14 crowded bay, an oversized module, `extendWidth = 0`, and a containment sweep across widths/slopes.

### `modules/DynamicBar.qml`
- `notchList` now comes from `NotchFit.effective`; tab content uses `NotchFit.content` for x/y/width/height, so
  the housing and its content can never disagree.
- **Bottom baseline:** `singleBody` no longer sets `y: singleBox.topDepth` again (AdaptiveContainer's `bodyItem`
  already sits at `topDepth`). The notch delegates and the morph handle are explicitly parented to `singleBox`
  because `fitData` coordinates are chassis-local, not body-local. Drop zones use `mapToItem(singleBox, …)`.
- **Whole-module fit:** each slot reports its measured width; the wrap fits as many whole modules as the bay's
  inner width allows and renders a `+N` badge as the **last child of the row**. No ellipsis, no sliced module.
- Measurements and the fitted list are **imperative and queued** (`Qt.callLater`): a delegate's width never
  re-enters the `Repeater` model that created it. That is what removed the
  `DelegateModel::item index out of range` + binding-loop warnings.
- The badge reserve is `20 + gap` so `+N` always has real space after the last visible module.

### `modules/bar/ExpanderModule.qml` + `modules/bar/ExpanderStrip.qml` (new)
- Replaced the 220 ms `slideFrac` **width animation** with a one-time layout jump plus a 160 ms
  `Translate`/opacity reveal (`Theme.animMs`, so reduced motion snaps). The bar's Row no longer re-lays out per
  frame while a pocket opens.
- Width budget: explicit `maxWidth` override, else 34% of the bar (both), 44% (single), 90% (shelf), clamped
  140–520 px.
- Stable trigger: clicking the chip while hovered no longer closes it until re-entry; hover-open re-arms after
  unpinning; edit mode and event peeks are cleared; Esc closes; event peek still respects `_ready`.
- The inline pocket logic moved to `ExpanderStrip.qml` (121 lines) and `ExpanderModule.qml` is back to 321 lines
  (ceiling 350). The strip does the same whole-module fit and puts its `+N` badge inside the row (reserve
  32 px = 20 px badge + 12 px gap), so a crowded pocket can never paint `+N` on top of CPU/MEM.

## Verification

| Check | Result |
|---|---|
| `node tools/notch-fit-check.mjs` | 31/31 checks, `notch-fit: PASS` |
| `node tools/geometry-check.mjs` | 18 checks, `all cases pass` |
| `qt_qml_lint.py` on the 3 changed QML files | 0 syntax/semantic errors; only style/type notes (`property var`, ordering) on pre-existing patterns |
| Shell load in an isolated 922×993 nested Hyprland (`qs -p` copy) | `Configuration Loaded`, no QML errors, no `Binding loop`, no `DelegateModel`/`TypeError` lines |
| Independent preview by Codex (`t4z`) at 922 px | 300×16 bay: CPU and MEM both inside the shoulders; 140×26: `+6` with no chopped item; 250×30: CPU meter then `+5` with clearance; both-direction expander shows whole modules + its own `+3` without colliding with the bar; no binding-loop or `DelegateModel` warnings after the deferred collector |

The nested screencopy path (`grim` inside the nested compositor) stalled in this session. `t4y` saw the same
timeouts on unchanged `main`, so it is a harness issue rather than this branch, and pixel captures were **not**
produced here. State checks above and `t4z`'s independent before/after preview are the runtime evidence.

## Remaining / not in this branch
- **Fused bezel cutout (audit N5)** is deliberately untouched: `ScreenBezelLayer.qml` / `ShellState.qml` belong
  to Claude's frame work on `main`. The shared `NotchFit` geometry is ready for that follow-up.
- **Hidden modules are counted, not reachable.** `+N` communicates the overflow; a later affordance (click to
  peek the rest) is not designed.
- Runtime pixel evidence for narrow/expanded/rest and the 12 px bottom preset is handed to `t4z`'s preview
  harness; the bottom body offset fix is in this branch (`singleBody.y = 0`).
- This branch is based on `1f69166`; `main` has since advanced (frames merge at `177eddb`). Rebase/merge is left
  to whoever integrates them. No overlap was reported with `fix/frames` (DynamicBar notch block / ExpanderModule).
