# Chameleon — bar extender & expanding notch housing audit

Date: 2026-12-01 · Scope: `modules/bar/ExpanderModule.qml` (bar extender) and the notch content housing in
`modules/DynamicBar.qml` + `modules/bar/BarGeometry.js` (expanding notch content). Read-only audit; no product
changes, commits or pushes.

## Method and evidence

Read `AGENTS.md`, `ARCHITECTURE.md`, `DESIGN.md`, `PRODUCT.md`, `audit/BOTTOM-FRAME.md`, the shell design audit,
the bar matrix at `/tmp/chameleon-bar-audit` and the isolated motion captures at `/tmp/chameleon-motion-audit`.
No live socket, compositor or global state was touched; the runtime captures were produced by **t4z** in a
nested, copied-HOME Hyprland session (922×993 viewport) and their appendix is
`docs/reviews/chameleon-extender-notch-runtime.md`. Every finding is labelled:

- **[S]** source-inferred from the QML and the shared geometry/state code.
- **[R]** confirmed by a captured runtime frame (path given).
- **[S+R]** source hypothesis with runtime confirmation.

`BOTTOM-FRAME.md` covers bottom-frame fusion and the ruler; it has no expander or notch-content cases. The prior
bar matrix has no expander captures, so extender findings lean on t4z's motion matrix and source.

## Severity summary

| Severity | Count | IDs |
|---|---:|---|
| Critical | 1 | N1 |
| High | 8 | N2, N3, N4, E1, E2, E3, X1, X2 |
| Medium | 6 | N5, N6, N7, E4, E5, X3 |
| Low | 4 | N8, E6, E7, X4 |

---

## Notch housing

### N1 — Notch content ignores the bay's shoulders and width **[Critical, S+R]**
`DynamicBar.qml:514-520` centres `tabWrap` on `tabRow.implicitWidth`:
```qml
x: Math.round(cx - tabRow.implicitWidth / 2)
width: tabRow.implicitWidth
clip: true
```
There is no clamp to the bay's inner rectangle (`x0 + slope…x1 - slope`) and the `clip` is the content's own
width, not the bay. With `slope` defaulting to `depth` (`BarGeometry.js:117-127`) the usable width at the
content's vertical band is narrower than `width`.

Runtime: `notch-120-13-3-open-3.png` and `notch-160-14-7-open-3.png` show the 7-module row spanning roughly
500 px inside a 160 px bay, drawn over the shoulder and across the bar body; `notch-frame-fused-open-3.png` and
`notch-with-merged-shoulders.png` show content crossing the bezel shoulder/cut edge. t4z: “narrow and crowded
bays visibly draw outside their shoulders.”

Reproduce: notch `{width:160, depth:14, slope:20, modules:[7 modules]}` + `notchMotion.behavior=extend`,
hover at the bar centre. Expect content bounded to the bay; actual content overflows the sloped shoulder.

Fix: compute a bay-inner rect from the live depth (slope/radius at the content band), clamp `tabWrap` to it,
and give the content a shaped housing/clip; if `contentW > innerW`, show an overflow `+N` or a compact summary
instead of painting outside.

### N2 — Vertical fit clips content below 22 px depth **[High, S+R]**
`DynamicBar.qml:514-520`: `height: Math.min(22, Math.max(0, liveD - 2))`, while bar modules are 20 px
(`ExpanderModule` children and `BarModuleSlot` minimum 20). A 13 px notch gives 11 px, a 16 px notch gives
14 px; `tabRow` is vertically centred inside that clip. The customizer knows this (`NotchBayModules.qml:20,30`
shows `[!] 12 PX ROOM · DEEPEN FOR TEXT`) but the runtime still renders the clipped row; opacity ramps from
`(liveD-6)/10` so shallow content can be faint yet still hit-testable.

Runtime: `notch-120-13-3-closed.png` (closed, 13 px) and the closed frames of `notch-160-14-7` show the row
clipped to the bay height.

Fix: below a minimum depth (≈22 px) show a single-line summary/overflow chip or hide content with an explicit
“needs deeper notch” affordance; scale text or raise the minimum in the bay editor.

### N3 — Tabs frame mode silently deletes the notch housing **[High, S+R]**
`DynamicBar.qml:56`: `baseNotches: frameMode === "tabs" ? [] : …`. In Tabs, the bay, the notch motion and every
module placed in it disappear; nothing in `NotchBayModules` warns, and `BarMotionCard.qml:131` only mentions it
inside one motion card. `notch-frame-tabs-open-3.png` shows the top notch content gone while the bar still has
the configured modules.

Fix: block placing modules in a bay while Tabs is the frame mode, or migrate them to a section with a notice;
show the same warning in the bay editor.

### N4 — Two disjoint “modules in the notch” stores **[High, S]**
`notchMotion.modules` (`DynamicBar.qml:136`, edited by `BarMotionCard.qml:191-198`) is appended only to the
**first** bay (`DynamicBar.qml:505-507`). Per-bay `notches[i].modules` is edited separately by
`NotchBayModules.qml`. The two UIs do not show each other's membership, a module can be in both, and a bar with
two bays puts the global list in whichever bay is first in list order, not the centre/primary bay. The runtime
fixture used per-bay modules only, so the global path is unexercised in the captures.

Fix: one model (bays own modules; global motion list becomes “bay 0” or is removed), one editor, and a badge
showing where each module currently lives.

### N5 — Fused frame cutout does not follow the extended housing **[High, S+R]**
`DynamicBar.qml:410` passes the live `notchList` to the bar's `AdaptiveContainer`, but the bezel uses base
notches: `ScreenBezelLayer.qml:52` (`ShellState.bezelTopNotches`) → `ShellState.qml:90-95` (`barNotches` →
`BarGeometry.notches`, configured depth only). `notchMotion.behavior === "extend"` grows the bar housing by
`extendDepth` (`DynamicBar.qml:197-221`), so in Fused mode the bezel cutout stays at the base depth while the
content/plate extends past it. `notch-frame-fused-open-3.png` shows the content over the uncut plate; t4z's
merged-shoulders capture shows the same.

Fix: drive the bezel cut from the live notch list (or disable Extend in Fused with an explicit warning).

### N6 — The notch cannot be opened from the keyboard **[High, S]**
The only dedicated control is a 34×3 `Rectangle` with a `MouseArea` (`DynamicBar.qml:466-481`): no
`activeFocusOnTab`, no `Accessible.role/name`, no key handler. Its hit area is ~46×15 with the 6 px margins,
under the 24×24 WCAG 2.5.8 target and pointer-only. The notch trigger can be “click”, but click is only on that
strip. Expander chips, by contrast, are focusable and have `Accessible` (`ExpanderModule.qml:217-223`).

Fix: make the handle a 24 px-high focusable control with Enter/Space to pin and Esc to collapse, an
`Accessible` name, and an IPC/keybinding path.

### N7 — Whole-bar hover and cross-feature coupling **[Medium, S+R]**
The notch `HoverHandler` sits on `singleBox` (`DynamicBar.qml:428-431`), so hovering **anywhere** on the bar
opens/extends the notch when the trigger is Hover. `notchTriggered` also includes `anyExpanderOpen`
(`DynamicBar.qml:144`), so opening any expander extends the notch. If the notch has no content modules,
`BarGeometry.centerSeat` (`:158-174`) can seat the centre row into the grown bay, so an unrelated expander can
move the clock/centre modules. Runtime expander montages show the bar centre shifting while the expander
animates; source confirms the coupling.

Fix: hover the bay/chip area only (not the whole chassis); do not couple notch progress to expanders unless the
expander is a notch module.

### N8 — Bottom-edge geometry is separately derived and untested **[Low, S]**
Top content uses `y = barH + … - 1`; bottom uses `y = max(0, (liveD-height)/2) + 1` and the handle uses `y=1`
(`DynamicBar.qml:470, 515`), while the notch inversion comes from `AdaptiveContainer` (`edge`, `invertNotches`).
The runtime matrix has one bottom notch capture (`notch-bottom-open-3.png`) but no bottom expander and no
ruler/dock bottom with notch content.

Fix: one seat function for both edges (mirror the top formula), plus bottom/dock/ruler fixtures.

---

## Bar extender

### E1 — Expander content overruns neighbouring chassis **[High, S+R]**
`ChildStrip.naturalW` (`ExpanderModule.qml:140-150`) is unbounded and `implicitWidth` is the full natural
width; sections are absolutely positioned (`DynamicBar.qml:392-465`) and only the centre gets a clamp
(`BarGeometry.centerX`, which returns the ideal and overlaps when `min > max`, `BarGeometry.js:178-182`). The
strip is painted before the right island in the single bar, so the rightmost child is covered.
`expander-both-7-strip.png` shows the both-direction row running into the right chassis and the clock/last child
hidden at 922 px; t4z confirms “crowded split expander collides with adjacent chassis and hides its last child”.
`expander-right-3-strip.png` shows the same strip inside a notch bar.

Fix: compute the free gap between the expander and its neighbours, cap the strip, and move overflow into a
shelf/second row/`+N`; raise the strip's z-order or clip it to the gap.

### E2 — The open animation animates layout width **[High, S+R]**
`slideFrac` drives `implicitWidth: naturalW * slideFrac` (`ExpanderModule.qml:146`) with a 220 ms Behavior
(`:54`). Every frame re-lays out the `Row`, the `BarSection` spacing (`BarSection.qml:16-19`) and every sibling.
This violates DESIGN.md §5 (“animate transform/opacity; never width/height/margins”); reduced motion
(`Theme.animMs` → 0) turns it into an instant layout jump, and the captured “closing” frame shows the bar
already collapsed. The t4z appendix will show normal vs reduced motion.

Fix: keep the strip at its final width inside a clip container and animate `Translation` + opacity (or a single
`x`), applying layout once; reduced motion keeps the instant state but not a reflow storm.

### E3 — Event-only expanders cannot be opened with the pointer **[High, S]**
`togglePin` is wired to left click only when `trigger !== "event"` (`ExpanderModule.qml:269-276`); for
`trigger === "event"` only middle-click opens it (and keyboard). Nothing on the chip says “event only”. An empty
expander shows “0” and `togglePin` returns (`:56-59`) with no hint.

Fix: left-click always opens/pins (event peeks remain automatic), or show the middle-click/keys hint on the chip;
disable/hide an empty expander vs a “no modules” row.

### E4 — State machine gaps on hover/pin/edit **[Medium, S]**
- Unpin while hovered sets `hoverOpen=false` (`ExpanderModule.qml:56-65`); `pointerInside` does not change, so
  the hover trigger does not re-open until the pointer leaves and re-enters.
- `onPointerInsideChanged` returns early in `Ui.editMode` (`:67-68`); an expander hovered when edit mode starts
  can stay open, and the handler no longer reacts.
- `togglePin` via keyboard (`Keys.onSpace/Return`, `:221-223`) does not check `Ui.editMode`;
- no Esc-to-collapse and no outside-click unpin; a pinned expander persists.
- `triggerEventPeek` (`:95-99`) does not check edit mode and can open the strip while editing.

Fix: re-evaluate hover after unpin, allow edit-mode close, guard keys/peek on edit mode, add Esc and
outside-click unpin.

### E5 — Detached strips bypass the chassis language **[Medium, S+R]**
`ExpanderModule.qml:152-158` draws a plain `Rectangle` with `Theme.elevated` and a 1 px border for
`panelStyle: "detached"`; it has square corners and ignores the bar's `border` mode, radius/chamfer, opacity and
bezel. `expander-right-3-strip.png` shows the square strip inside a notch bar; at the top/bottom joins it reads
as an inserted box rather than an extension of the chassis. The shelf uses `AdaptiveContainer`
(`:289-310`) and does not share this defect.

Fix: use `AdaptiveContainer` (or the same shape helper) for the strips, inherit `edge`/`barId`/border mode, and
clamp the chamfer; keep a 1 px gap at the join.

### E6 — Long/crowded content has no strategy **[Medium, S]**
“both” splits children by **count** (`Math.ceil(n/2)`, `:31-39`), not width; one wide module (Herdr, clock)
unbalances the sides. There is no max width, ellipsis or scroll; spacing is fixed 12 (`:162`). The 7-module
fixture is ~650 px wide before the neighbours; on a 922 px bar there is no room.

Fix: split by measured width, cap each side, overflow to the shelf/`+N`, and test with wide modules.

### E7 — Reduced motion / interruption evidence **[Low, S]**
`Theme.animMs` makes Behaviors instant (`ExpanderModule.qml:54`, `DynamicBar.qml:146`), which is the correct
tier-1/2 removal; the open/close timers (80/550 ms) still run. The captured closing state is collapsed without an
intermediate frame, so the width animation is either skipped or finishes before capture — either way the layout
change is abrupt. t4z's appendix compares normal vs reduced.

Fix: after the transform-based rebuild, verify both paths; keep the opacity cue in reduced mode.

### X1 — `notchList` is a per-frame array feeding a Repeater **[High, S]**
`notchProgress` animates (`DynamicBar.qml:146`); `notchList` is a binding that `map`s over the base array and
returns a **new array every frame** (`:197-221`). It is the model of the bay `Repeater` (`:496`), the argument
to `AdaptiveContainer.notches` (`:410`) and `centerSeat` (`:448`). QML can treat each new array as a model
change, re-creating delegates/loaders and re-pathing the shape each frame; this is also why the content row can
rebuild during hover.

Fix: keep a stable base list and animate a small transform/number; or memoize the interpolated list only when
the integer pixel values change; give delegates stable keys.

### X2 — Border joins between the housing and the bar/bezel **[High, S+R]**
- Notch content has no housing surface: it draws directly on the bay/bezel, so bare modules cross the cut edge
  (`notch-frame-fused-open-3.png`, `notch-with-merged-shoulders.png`).
- Fused cutout uses base depth (N5), so the join is not a single path.
- Bottom notch content sits against the bar's top hairline (`notch-bottom-open-3.png`); the handle at `y=1`
  overlays the join.

Fix: a shaped housing behind the content (same path as the live bay), one path for cut + housing, and a
1 px inset for content.

### X3 — Accessibility of the housing **[Medium, S]**
Content wrappers have no `Accessible` grouping/name; modules rely on their own controls. The notch handle is
not focusable (N6). The opacity ramp leaves faint content interactive (N2). Keyboard order can reach the bar
modules but not the housing state.

Fix: `Accessible` group with name/role for the bay, focusable housing control, and disable interaction while the
content is effectively invisible.

### X4 — Empty and crowded states are not signalled **[Low, S]**
- Empty expander: “0” chip that cannot open (E3).
- Empty bay: only `NotchBayModules` says “EMPTY · CENTRE MODULES SEAT HERE” for a centre bay; the runtime bay
  still animates on hover with nothing to show.
- Crowded: no overflow count/indicator.
- Long: no truncation.

Fix: explicit empty rows, overflow counts, and a “content needs more room” state shared by editor and runtime.

---

## Cross-cutting

Top vs bottom: the top path is exercised; bottom expander and bottom notch with dock/ruler are not (N8).
Reduced motion: the project token is honoured (`Theme.animMs()`), but the implementation animates layout rather
than transform (E2), and the notch model churn is orthogonal (X1).
Performance: X1 plus E2 are the two likely sources of frame drops; no profiler run was made (source-inferred).
Input: expander is keyboard-reachable; the notch housing is not (N6).
Contrast/semantics: no colour misuse found in these two features (signal for open/pin, nominal for healthy, warning
only in the editor’s room warning). The editor uses `Theme.sizeRead` (10 px) in the bay editor; runtime content
inherits the module’s own scale.

## Static review (qt-qml-review)

Ran the bundled linter over the four files in scope (`ExpanderModule.qml`, `DynamicBar.qml`,
`BarMotionCard.qml`, `NotchBayModules.qml`): **29 findings / 10 rule families**, all style or compile-hygiene
(`BND-1` untyped `property var` ×9, `ORD-1` declaration order ×13, `STY-1` top-level id ×3, `STY-3` anchor
notation ×1). None contradict the behavioural findings above. The two `PRF-3` clip warnings
(`DynamicBar.qml:513`, `ExpanderModule.qml:145`) are exactly the content clips discussed in N1/E1: they clip the
content to its own width, not to the bay/gap, so they do not suppress batching concerns *or* overflow.
Deep analysis followed the A1–A7 rules inline (1,192 lines, under the 1,500-line agent threshold); the design
skills used were `qt-ui-design`, `micro-interaction`, `accessible-animation` and `qt-qml-review`. No installed
skill named “Quickshell Ricing” exists in this environment; `qt-qml`/`qt-qml-review` cover the QML side.

## Coverage gaps

- No expander captures in `BOTTOM-FRAME.md` or the prior bar matrix; only t4z's motion matrix (922×993, one
  monitor, top bar, floating attach). No expander inside a **split island / bezel-fused** bar.
- No bottom expander, no dock/ruler bottom with notch content; one bottom notch capture.
- No empty-expander, empty-bay, long-module (Herdr) or 7-module notch at a wide screen; no 4K/scale.
- No keyboard or screen-reader runtime (source only); no pointer-target measurement in the compositor.
- No QML profiler timings; X1 is source-inferred, not measured.
- t4z's runtime appendix (`docs/reviews/chameleon-extender-notch-runtime.md`) owns the normal-vs-reduced motion evidence and
  the full image set.

## Prioritized improvements

**P0 — correctness and safety**
1. Bay-inner clamp + shaped housing for notch content; overflow `+N`; minimum-depth state (N1, N2, X2). Verify
   with the 120/160/340 fixtures at 922 px and 1920 px.
2. Expander width budget: measure the free gap, cap the strip, overflow to shelf/`+N`, fix paint order (E1).
3. Make the notch housing keyboard-operable with a 24 px handle, Accessible name, Enter/Space/Esc (N6).
4. Replace the width animation with transform/clip + opacity; keep reduced motion instant (E2, E7).
5. Drive the fused bezel cut from the live housing, or block Extend in Fused (N5).

**P1 — coherence**
6. One notch-module model and one editor; Tabs-mode warning/migration (N3, N4).
7. `AdaptiveContainer` for detached expander strips (E5).
8. State-machine fixes: event-click, unpin re-hover, edit-mode guards, Esc/outside unpin (E3, E4).
9. Split “both” by measured width; cap long modules (E6).
10. Empty/crowded/long states shared with the editor (X4).

**P2 — performance and verification**
11. Stabilise `notchList`/delegates; profile open/close (X1, E2).
12. Reduced-motion tier check for the whole bar (E7).
13. Multi-monitor, top+bottom, dock/ruler, fused/tabs/floating matrix including expanders and notch modules.
14. Regression scene in `tools/smoke.sh` for expander overflow, bay clamp, keyboard open and reduced motion.

## Runtime appendix

t4z is writing `docs/reviews/chameleon-extender-notch-runtime.md` with the isolated images:
`/tmp/chameleon-motion-audit/expander-{left-2,right-3,both-7,shelf-7}-strip.png`,
`/tmp/chameleon-motion-audit/notch-{120-13-3,340-22-3,160-14-7}-strip.png`, the full
`captures/notch-frame-{floating,tabs,fused}-*`, `notch-bottom-*`, `notch-reduced-motion-*`,
`notch-with-merged-shoulders.png` and normal-vs-reduced sequences. Their runtime fixture script is
`/tmp/chameleon-motion-audit/run-matrix.py`; viewport 922×993; hover at `(960, 20)` / `(960, 1068)` for the
bottom bar.

## Reproduction recipes (source paths, for the runtime owner)

- Expander both/crowded: `bars.top.center=['expander']`, override `top.center.expander={direction:'both',
  panelStyle:'detached', trigger:'hover', modules:[cpumeter,memmeter,barcode,sysstatus,notifications,settings,clock]}`,
  hover the chip. Expect no overlap with `net/volume/bento`; actual last child covered.
- Narrow bay: `bars.top.notches=[{pos:.5,width:160,depth:14,slope:20,modules:[…7]}]` + `notchMotion.behavior='extend'`,
  hover the bar. Expect content inside the bay; actual row spans outside both shoulders.
- Fused extend: `geometry.bezel.enabled=true`, `mode='cockpit'`, `frameModes={top:'fused',bottom:'fused'}`,
  then the notch fixture; hover. Expect the cutout to follow; actual content draws over the plate.
- Tabs: `frameModes.top='tabs'` with a populated bay; the modules vanish (N3).
- Keyboard: focus the bar, Tab to the expander chip (works), try Tab to the notch handle (nothing focusable).
