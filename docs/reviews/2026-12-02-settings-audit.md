# Settings Audit — 2026-12-02

Scope: every SYS.CFG control (Home, Look/Theme, Decals, Geometry, Frames, Hypr) and
every per-module style in the editor. Read-only traces were run in four parallel
audits; fixes were applied and verified with the repo checks.

## Fixed

### Module surface styles
- **Fill / Border / Opacity / Shape `none` looked unchanged** because the inner
  `BarWell` kept its own pill/hairline. `Module.surfaceOwned` now makes the well bare
  when a split island or boxed module owns the surface.
- **Padding** now reaches unsplit/boxed modules through `Module.padXOverride`; split
  islands keep using the island's padding.
- **Active feedback** on a bare well was lost; the focus/fault underline now includes
  `active` (clock/bento/volume open) and is declared after the content item so the
  BarWell inner-box check still passes.
- **Split / Edge / Quick looks** are disabled on pill/notch/full bars with a visible
  reason; they only worked on islands/frameless.
- **Radius / chamfer** sliders now stop at the renderer's real caps (14/8) instead of
  promising 32/24; `PILL` still works through the single-bar inherit path.
- **Workspaces** respects bar/global `workspaceStyle`; the editor shows the real
  Square default and supports Squares/Pills/Chevrons; active underline/chevrons use
  the module accent.
- **Herdr** focus ring uses the module accent; **Stash** has a working icon density.
- Disabled `CustomizerChoice` chips no longer fire when clicked.

### Theme / decals
- Visualiser preview tiles now get a real 32-bin sample (`DecalsFxCard.visSample`);
  they previously rendered empty.
- `hazardIntensity` now drives `HazardBar.intensity` (was a writer with no reader).
- `theme.motion` is a real picker in the Motion card; the dead `m3`-only state is
  reachable. Added `motion`, `matugenScheme`, `hudContrast` defaults so diffs/reset
  stop counting them as changes.
- HSL labels now say **Accent hue/saturation**, matching the engine (it only shifts
  accents); contrast still applies to every token.
- Panel readability labels now say **muted HUD ink**; the old “Dark/Light ink” stated
  more than `hudMuted`/`hudHairline` actually change.
- `theme.popupFill("none")` and the bezel plate's Clear fill now actually become
  transparent.
- Matugen is retried when source flips to matugen and `Theme.matugenData` is missing.

### Geometry / frames / bars
- Frame border picker now exposes/round-trips Bevel and Accent; the bezel Clear fill
  is transparent.
- Top/bottom frame thickness is disabled with a reason outside Tabs mode (the renderer
  only honours it in Tabs).
- Corner-radius slider is clamped to its effective range and disabled for Pill.
- Notch card uses the effective (profile-aware) shape.
- Bar border picker gained Brackets / Stepped / Glow / Dashed.
- Home “Screen frame” reflects the real width gate; its seed width matches Frames.
- Home “Window frames” now also sets `unfocusedFrameMode`, so turning it off actually
  removes unfocused frames.
- Home visualiser toggle scans top+bottom, removes every copy on OFF, and adds one to
  top center on ON. Blur switch reads persisted state rather than live-only state.
- Unfocused-frame fallback matches the `"none"` default.

### Presets / Hypr
- Presets no longer wipe desktop preferences: theme reduced motion, HSL, HUD contrast,
  motion, custom tokens, clock format/timezone, wallpaper transition, screen profiles,
  `hyprPersist` and `hyprBorder` survive an apply.
- `Hypr.refreshRuntime()` runs after preset apply and after `resetSafe`.
- Runtime Lua merges the transparent active-border override instead of replacing the
  `general.col` table, so a custom inactive border is not lost.
- Added `decoration.rounding_power` to the Hypr defaults.

## Known, by design / still open

- **Screen profiles** have no editor. If a profile supplies shape/attach/height/gaps,
  the bar controls write values the renderer shadows. No profile exists in the current
  state; the controls are correct until one is added.
- **Accent content** only recolours modules that read `accentName`; other modules keep
  semantic ink and only use it for focus/active outlines.
- **Density** is a no-op on icon-only modules (Settings) and only forwarded to children
  by Expander.
- **Opacity** is background opacity; glass has a legibility floor and HUD frames clamp
  at 0.85.
- **Split islands** still require an Islands/Frameless bar; single-piece bars cannot
  host per-module islands yet.
- **Herdr/Expander/Overflow pocket children** do not receive the full surface override
  set; Expander `customLabel`/`peekHoldMs` have no editor.
- **Non-lua Hypr backend**: HyprTab settings are keyword-applied and can be lost on
  reload; the current machine uses the lua backend.
- **Per-workspace layout rules** are not verified after apply (Hyprland applies layout
  rules at workspace creation/reload).

## Validation

`state-check`, `geometry-check`, `frames-check`, `bar-presets-check`,
`contrast-check`, `matugen-ink-check`, `motion-check`, and `control-center-check` all
pass. `bar-presets-check` also caught and verified the BarWell declaration-order
regression from the active underline. Shell restarted with no QML errors.

## Navigation (simplified)

- **Simple mode (default):** HOME / BAR / LOOK.
- **Advanced:** adds WINDOWS; FRAMES and HYPR are one tab now.
- **BAR** owns bar shape, appearance, modules, motion and the moved **Geometry** cards
  (corners, borders, notches).
- **LOOK** is colours, glass and visualiser only.
- **WINDOWS** is screen frame + focus frames + Hypr/compositor together.
- HOME's **More** card links straight to WINDOWS/ADVANCED. Legacy tab names
  (`frames`, `hypr`, `geometry`) map onto the new tabs.
