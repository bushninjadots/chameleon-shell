# Bottom frame fusion and bar module audit

Chameleon was checked on the existing Hyprland session. The mode matrix and legacy migration ran against copied state. The lock was previewed through the smoke script. This audit covers bar frame geometry, retired module removal, and surface startup. It does not grade all preset visuals, every setting, pointer interactions, or multi-monitor behavior.

## Findings and changes

1. The saved bottom edge requested **Tabs** while the top requested **Fused**. Ruler mode has no tab islands. The Frames UI now explains how to fuse a ruler and which surface owns its background. See `modules/customizer/FrameModeCard.qml`.
2. Instrument Ruler previously drew a full-width background and closed outline in Fused mode. That covered the bezel's own plate and stroke. The ruler now draws its markings and readouts over the bezel. It uses the bezel's inner edge as its baseline and keeps side controls inside the frame. See `modules/bar/ConceptRuler.qml` and `modules/bar/BarRulerOverlay.qml`.
3. The fused ruler's Wayland window now spans the entire bezel band. Its labels still use the ruler height. That keeps the baseline at the inner edge when the bezel is thicker than the ruler. The bottom reservation now uses the same bar mode metrics as the renderer. See `modules/DynamicBar.qml` and `services/ShellState.qml`.
4. Bar Media and all five of its layouts are retired. Old saved slots, optional slots, notch bays, motion lists, and expander children are cleaned on load. Preset apply and layout writes also sanitize retired references. Media artwork used by the radial hub and corner arc remains available. See `services/state/StateHelpers.js`.

## Runtime matrix

The top edge was held in **Fused** throughout. Columns are read from the running Qt objects. Dimensions are in pixels. The **Checks** column covers visibility, mode, bezel depth for fused bars, zero fused exclusive zone, and ruler window alignment. It does not certify the appearance of transitions or seams.

| Bottom mode | Frame mode | Visible | Bar height | Window height | Bezel rim | Bezel cut | Bar exclusive zone | Checks |
|---|---|---|---:|---:|---:|---:|---:|---|
| ruler | fused | yes | 26 | 26 | 26 | 26 | 0 | PASS |
| ruler | tabs | yes | 26 | 26 | 19 | 19 | 0 | PASS |
| ruler | floating | yes | 26 | 26 | 4 | 4 | 45 | PASS |
| islands | fused | yes | 26 | 30 | 26 | 26 | 0 | PASS |
| islands | tabs | yes | 26 | 52 | 19 | 48 | 0 | PASS |
| islands | floating | yes | 26 | 49 | 4 | 4 | 45 | PASS |
| dock | fused | yes | 26 | 30 | 26 | 26 | 0 | PASS |
| dock | tabs | yes | 26 | 52 | 19 | 48 | 0 | PASS |
| dock | floating | yes | 26 | 49 | 4 | 4 | 45 | PASS |
| notched | fused | yes | 26 | 42 | 26 | 38 | 0 | PASS |
| notched | tabs | yes | 26 | 52 | 19 | 48 | 0 | PASS |
| notched | floating | yes | 26 | 61 | 4 | 4 | 57 | PASS |
| off | fused | no | 26 | 4 | 19 | 19 | 0 | PASS |
| off | tabs | no | 26 | 4 | 19 | 19 | 0 | PASS |
| off | floating | no | 26 | 23 | 19 | 19 | 0 | PASS |

## Other checks

| Check | Result | Evidence |
|---|---|---|
| Retired media fixture in bar slots, notch bays, notch motion, overrides and expander children | PASS | Migrated copied layout contained zero retired module keys |
| Surface and lock-preview smoke | PASS | No warnings or failed IPC calls |
| Live fused bottom ruler | PASS | 1:1 bottom-edge crop showed the ruler inside one continuous bezel band at the left join. Both live frame modes persisted as Fused. |
| Geometry suite | PASS | `node tools/geometry-check.mjs` |
| Deck suite | PASS | `node tools/deck-check.mjs` |
| Herdr parser and history | PASS | 32 assertions in `node tools/herdr-parse-check.mjs` |

## Follow-up observations

- Floating ruler reported a 45 px exclusive zone with a 26 px window. The extra 19 px is the configured bezel width. Verify the bezel-to-ruler visual inset before treating that as a regression.
- Tabs with Ruler had a 19 px bezel rim and a 26 px independent ruler. The new help describes that mode combination. Check Tabs with Islands to review actual attached tabs.
- The live bottom edge crop was reviewed at the left join. A top-to-bottom pixel comparison, a ruler thinner than the bezel, all notched bottom joins, and a second display remain outside the visual evidence.
