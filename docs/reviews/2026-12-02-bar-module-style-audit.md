# Bar Module Style Audit — 2026-12-02

Scope: every per-module style exposed by the bar editor / module inspector, and the
bar-level styles that can mask it. Checked by tracing the source and by applying
overrides through `qs ipc` while capturing the bar.

## Where each style lands

| Style | Painted by | Module override works? |
|---|---|---|
| `fill` (solid/glass/gradient/tinted/none) | module `AdaptiveContainer` (boxed) or split island | yes after this audit |
| `border` (hairline/bevel/brackets/stepped/accent/glow/dashed/none) | module `AdaptiveContainer` | yes after this audit |
| `borderSize`, `borderColor` | module `AdaptiveContainer` | yes |
| `cornerRadius`, `chamferSize`, `chamferAngle`, `skewAngle`, `shapeOverride` | module `AdaptiveContainer` | yes |
| `opacity` | module `AdaptiveContainer` background only | yes |
| `padX` | module `BarWell` padding | yes after this audit (was split-only) |
| `density` | each module's own compact/full layout | yes where the module has one |
| `accent` | focus/active border and modules that read `accentName` | yes for focus; module-specific for content |
| `textColor` | `BarLabel` / `RollingLabel` | yes; every bar label now uses one |
| `split`, `attach` | `BarModuleSlot` / `SectionStrip` | yes |
| bar `fill`, `border`, `borderSize`, `opacity`, `radius`, `chamfer` | bar/island `AdaptiveContainer` | yes for the chassis |

## Findings fixed

1. **`none` looked unchanged.** Module fill/border/opacity/shape were painted on the
   outer `AdaptiveContainer`, but the inner `BarWell` kept its own tonal pill and
   hairline. Setting fill none + border none hid the outer box and left the well
   visible. `Module.surfaceOwned` now tells `BarWell` to drop its own surface when a
   split island or boxed module owns it.
2. **Padding did nothing on non-split modules.** `padX` only reached
   `SectionStrip.modPad` for split islands. `Module.padXOverride` is now passed into
   `BarWell.effectivePadX`, so the inspector's Padding slider changes unsplit modules
   too (split islands still use the outer padding, avoiding double padding).
3. **Stash text ignored text colour.** The last raw `Text` bar label was replaced by
   `BarLabel`, so `textColor` applies.

## Remaining, by design

- `accent` recolours focus/active borders for every module, but content only in
  modules that read `accentName` (net, audio meter, tray, notifications,
  workspaces, layout, clock focus). A module with no accentable state keeps its
  semantic colour.
- `density` does nothing where a module has no alternate layout (settings, shot,
  record, stash, visualiser). Icon mode is the meaningful switch there.
- `opacity` is the background opacity; content stays opaque (the control is labelled
  “Background opacity”).
- Bar-level `fill`/`border` none removes the chassis/island, not the individual
  module wells. Use the module's own fill/border none for that.

## Evidence

- Clock (`fill:none`, `shapeOverride:parallelogram`, `border:none`): outline and
  pill gone, text remains on the bar.
- Net (`fill:none`, `border:none`): pill gone, icon/readout remain.
- Net (`padX:20`): well widens.
- Net (`opacity:0.2`): background fades, text stays opaque.
