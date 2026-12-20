# Live editor notch + sizing — audit and fixes (2026-12-19)

Scope: modules/LiveBarEditor.qml, modules/editor/{NotchToolbar,EditPerimeterOverlay}.qml, modules/editor/PerimeterDrag.js,
DynamicBar notch reporting, NotchMotionHost edit-mode state. opencode started a parallel audit (its quota ran out; its log
confirmed finding 3). Epic: chameleon-r1p7.

## Findings and status

| # | Sev | Finding | Status |
|---|---|---|---|
| 1 | P1 | **Every resize click grew the notch.** In edit mode NotchMotionHost holds extend/fold-in notches open (NotchMotionHost.qml:158); DynamicBar reported that *animated* notchList in Ui.barRects; the editor built its drag base from it and the commit saved it. A click on a handle (no movement) grew a 260x24 notch to 440x50, then 620x76, then 800x96 (slope +12 each). | Fixed: DynamicBar draws and reports the **saved** notch size in edit mode (notchList / motionNotchList = baseNotches when Ui.editMode). |
| 2 | P1 | A click on a resize handle without dragging still wrote the layout (and, with #1, grew the notch). | Fixed: commitHandle only writes after a real move (`moved` flag). |
| 3 | P1 | DEL on a notch deleted the modules docked in it from the layout. | Fixed: deleteNotchFromBar returns them to the bar's centre section. |
| 4 | P2 | No precise sizing: the toolbar only showed a read-only "WIDTH · DEPTH · SLOPE" label. | Fixed: WIDTH / DEPTH / SLOPE / POS steppers (− value +, mouse wheel on the value, Shift+wheel = 1 px) and arrow keys (move; Alt = width; up/down = depth; Shift = fine). New NotchSizeRow.qml. |
| 5 | P2 | Steppers and handles could disagree on limits. | Fixed: one limits/step module (NotchSize.js) used by both; width 80..min(88% of bar, bar - 2×safe margin), depth 8..96, slope ≤ 45% of width, centre pulled back inside the safe ends. |
| 6 | P2 | DUP copied the docked modules (one module key in two bays) and assumed pos was a fraction. | Fixed: the copy docks nothing, pos handled as px or fraction, placed ±25% away. |
| 7 | P2 | The grip's hit box overlapped the depth handle's (+9..+19 px), so grabbing depth often grabbed the whole notch. | Fixed: grip moved to 34 px out; check asserts the boxes don't overlap. |
| 8 | P3 | The toolbar (38 px out) would cover the moved grip. | Fixed: 56 px. |

Checked and fine: per-notch trigger/events are read (NotchMotionHost.qml:121-122); handle directions/signs on all four
edges (perimeter-edit-check); transfer clamps.

## Wave 2 (user: "grab sides or bottom and slide", "no click first")
- Six small handles (2 corners + slope diamond needed a click to appear) replaced by **three grab zones, live without
  selecting**: each slanted side (drag outward = wider, both sides move so the notch stays centred; Shift = that side
  only) and the far edge (drag away from the bar = deeper). The whole side/edge takes the press; a pill shows where.
- The "reversed" feel came from finding 1 (a drag started from the extended size and saved that).
- Grip reads "✥ MOVE"; the edit dock hint says "NOTCH: PULL A SIDE = WIDER, BOTTOM = DEEPER, ✥ = MOVE".
- Slope stays a toolbar stepper (click the notch to open the toolbar).
- Tests: 3 grab zones on all four edges, symmetric width, depth sign on top/bottom bars, vertical bars.
- QA screenshot (scratchpad edit4z.png) shows the handles; in the QA copy they sit ~60 px above its notch because the live
  bar pushes the QA bar down (editor assumes the bar starts at the screen top). Not an issue on the single live bar.

## Wave 3: Bento broke apart after the notch was edited
- Cause: the Bento panel (about 820 px, from LayoutMath.clampSlabWidth) hangs from the notch floor (its host island sits
  in the notch). A notch narrower than the panel left the bar's flat edge a notch-depth (24 px) above the panel's top
  on both sides: wallpaper showed through. Happened whenever a notch was narrower than the panel, so after almost any
  notch edit. The generic bar islands already widen to swallow a notch (BarPopoutMath.notchSwallows); Bento didn't.
- Fix: NotchMotionHost.bentoTick: while Bento is open from notch 0, the notch widens (via the existing NotchFit.withTick
  path the notch ticker uses) to the panel's mouth + its slopes, scaled by the panel's openT, so it opens and closes
  with the panel. QA (isl-bento2.png / isl-b2z.png in the scratchpad): bar edge → slope → panel flare, no gap; closed,
  the notch returns to its saved width.
- Checks: notch-fit, notch-popout, bento pass. bar-popouts-check fails only because its offscreen run sees the live
  shell's "notification server already registered" warning.

## Not done / follow-ups
- Visual check on screen: the display was asleep when the fixes landed; the offscreen Quickshell smoke load in
  tools/perimeter-edit-check.mjs passes.
- Edit mode now shows extend/fold-in notches at their saved (closed) size, not open. A "preview open" toggle in the toolbar
  would show the open shape without editing it.
- Deleting notch N shifts later notches' indices; per-module overrides keyed `<bar>.notchN.<key>` don't follow.

## Wave 4 — every popout joins any notch (one rule)

**Complaint:** "it should always take into account the different notch sizes and shapes … and work properly without fault."

**Measured before the fix** (QA copy, the bar's real geometry sampled every pixel across each panel's mouth; 15 notch shapes × 6 popouts):
- *Gap* (panel hung from the notch floor, the bar's flat edge a notch-depth above it beside the slopes): narrow 220 px, deep 60 px,
  slope-0 rounded and fold-away notches under clock / player (24–60 px of wallpaper); the user's extend notch under the player (19 px).
- *Overlap* (panel hung from the flat edge, a notch poking into its top): off-centre notches (0.32 / 0.70), two notches, a 140 px
  notch inside Bento, a 1300 px notch clipping the volume / network / battery panels.
- Bento's fix from Wave 3 only covered notch 0, centred openings, and used the slope instead of the concave curve's run.

**One rule now, shared by BarPopoutStage (module islands) and Bento** (`BarPopoutMath.notchJoin / notchJoinFor / notchReach`):
1. A panel whose mouth (body + flares) touches a notch hangs from *that* notch's floor (top and bottom bars).
2. `NotchMotionHost.reaches` widens that notch — either side, any index — until the whole mouth sits on its flat floor, using the
   concave curve's run or the slope; scaled by the panel's open progress, so the notch opens and closes with it
   (`NotchFit.withTick` → `withReach`). Where a bar end leaves no room, the slope / curve tightens to fit while open.
3. A mouth clear of every notch hangs from the bar's flat edge.
- Decisions read the resting bays (`DynamicBar.motionNotchList`), so a notch's own widening never feeds back (no binding loops).
- Swallowed panels are no longer stretched to notch width + 2 flares (that mouth always overhung the slopes): at least the flat floor.

**Verified after:** the same QA matrix — 90 module-island + 15 Bento openings, every one 0 px gap / 0 px overlap, no warnings.
`tools/notch-join-check.mjs` (new, CI picks it up): 120 000 mouths over widths 80–1700, depths 8–96, slopes 0–0.45w, angled and
concave (radius 0–30), positions 0.1–0.9, panels 200–1300 px anywhere on the bar — worst gap 0.00 px; plus top/bottom T, two-notch
choice, concave reach, p = 0 / 0.5 / 1. Not yet seen on screen (session was locked); bottom-bar islands verified by math only.
