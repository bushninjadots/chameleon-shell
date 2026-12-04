# Bar iconography + pinned apps — design

Date: 2026-12-03
Status: approved (short design, in-conversation)

## Goal

Make the Chameleon bar's icon language consistent and legible, and add a bar module for
4–5 user-chosen pinned applications.

## Why

The bar mixes `LineIcon` shapes with plain text tags (`SCR`, `AGT`, `REC`, `TRAY`, `AUD`).
The gear reads like a sun at 13px, several icons are missing, and there is no way to keep
favourite launchers on the bar without opening the launcher.

## Scope

In scope:

- `components/LineIcon.qml`: normalise the existing set and add the shapes the bar needs.
- Modules that currently show text-only glyphs: `LayoutModule`, `AudioMeterModule`,
  `RecordModule`, `TrayModule`, `VisualizerModule`, `ShotModule`.
- New `modules/bar/PinnedAppsModule.qml`.
- `modules/bar/ModuleCatalog.js`: register `pinned` and expose the default app list.
- `modules/customizer/BarDecalsTab.qml` + `ModuleListCard.qml`: add/remove/reorder pins.
- `state/layout.json`: place `pinned` on the top-left after workspaces.

Out of scope:

- Redesigning the workspace pills, the Herdr reticle, or the launcher UI.
- `B` (right-click “Pin to bar” from the launcher) — possible follow-up.

## Decisions

- Icons are stroked `LineIcon` shapes on the existing 14×14 grid, 1.25px, round caps.
- Text that carries state stays; text that only names the module becomes an icon
  (`TRAY` → tray glyph, `AUD` → wave glyph beside the meter, `SCR/MST/DWN` keeps its
  tag with a leading `panels` glyph).
- Pinned apps use real `.desktop` icons through `Quickshell.iconPath`, because launchers
  benefit from recognition. Fallback is the `apps` line glyph.
- Pins are stored per module in `ShellState.layout.moduleOverrides["<bar>.<section>.pinned"].apps`
  as an array of desktop IDs. Absent means use the defaults. Max 5.
- Default pins: `kitty`, `zen`, `antigravity-ide`, `org.kde.dolphin`, `herdr-app`.
- Placement: `bars.top.left = ["workspaces", "pinned", "herdr"]`.
- The customizer gets an inline app search + chips for add/remove. Removing every pin
  hides the module rather than silently restoring defaults.
