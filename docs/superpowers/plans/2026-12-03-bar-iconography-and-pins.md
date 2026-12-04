# Bar iconography + pinned apps implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans. Steps use checkbox (`- [ ]`) syntax.

**Goal:** Normalise every Chameleon bar icon/glyph and add a configurable 5-app pinned launcher module.

**Architecture:** Extend the existing `LineIcon` path map; upgrade text-only modules to icon + state text; add one `Module` subclass (`PinnedAppsModule`) backed by `DesktopEntries.byId`/`Quickshell.iconPath`; store pins in the module override; expose add/remove in the existing module settings card.

**Tech Stack:** Qt 6 / QML, Quickshell, `LineIcon` (Shape/PathSvg), `DesktopEntries`, `ShellState`.

**Spec:** `docs/superpowers/specs/2026-12-03-bar-iconography-and-pins-design.md`

## Global Constraints

- Keep every existing `LineIcon` name working: `region`, `lens`, `bento`, `note`, `wifi`,
  `vol`, `volMute`, `bell`, `gear`, `chevron`, `agents`, `stash`, `download`, `book`.
- 14×14 grid, 1.25px stroke, round caps/joins, no font glyphs.
- Pins max 5; absent `apps` means `Catalog.defaultPinnedApps`; `[]` means hidden.
- Do not change bar geometry or preset JSON.

## Review Focus

- A missing `.desktop` id must render a fallback glyph and not throw.
- Removing every pin must not resurrect the defaults.
- The pinned module must keep the 24px bar rhythm (implicitHeight 24, inner mid 12).
- Text-only modules must keep their state text at compact/full density.
- Icon-only density must still read without the label.

---

### Task 1: Expand and refine `LineIcon`

**Files:** Modify `components/LineIcon.qml`

**Interfaces:** Produces named paths: `panels`, `record`, `tray`, `wave`, `bars`,
`camera`, `apps`, `clock`, `power`, `close`, `plus`, `minus`, `dots`.

- [ ] Add the new shapes and refine `gear`/`agents`.
- [ ] Run `node tools/bar-presets-check.mjs`; expected `PASS LineIcon defines all 11 icons`.

### Task 2: Upgrade text-only module glyphs

**Files:** Modify `modules/bar/LayoutModule.qml`, `AudioMeterModule.qml`,
`RecordModule.qml`, `TrayModule.qml`, `VisualizerModule.qml`, `ShotModule.qml`

- [ ] Layout: `panels` icon before the `SCR/MST/DWN` readout; icon-only in `density: "icon"`.
- [ ] Audio meter: `wave` icon in the label cell (hidden on the vertical rail).
- [ ] Record: `record` ring instead of the plain 7px dot.
- [ ] Tray: `tray` icon in edit mode instead of `TRAY`.
- [ ] Visualiser: `bars` placeholder while `!playing && Ui.editMode`.
- [ ] Shot: `camera` glyph.

### Task 3: Pinned apps module

**Files:** Create `modules/bar/PinnedAppsModule.qml`; modify `modules/bar/ModuleCatalog.js`

**Interfaces:** `Catalog.defaultPinnedApps` (array), `Catalog.names.pinned`,
`Catalog.registry.pinned`. Module reads `ShellState.layout.moduleOverrides[moduleKey].apps`.

- [ ] Add `pinned: "PINNED APPS"` and `pinned: "bar/PinnedAppsModule.qml"`.
- [ ] Implement a 20px slot per pin, 15px `IconImage`, fallback `apps` LineIcon,
      `DesktopEntry.execute()` launch, tooltip, hover well.
- [ ] Place `pinned` in `bars.top.left` after `workspaces` via IPC `setb64`.

### Task 4: Customizer add/remove

**Files:** Modify `modules/customizer/BarDecalsTab.qml`, `ModuleListCard.qml`

**Interfaces:** `tab.pinnedApps(ov)`, `tab.appLabel(id)`, `tab.addPinnedApp(mk, ov, id)`,
`tab.removePinnedApp(mk, ov, id)`, `tab.pinnedCandidates(ov, query)`.

- [ ] Show current pins as removable chips, a search field, and up to 30 addable app chips.
- [ ] Cap at 5; exclude already-pinned; clear the query after adding.

### Task 5: Verify

- [ ] `node tools/bar-presets-check.mjs` passes.
- [ ] Extend the offscreen smoke mount with `PinnedAppsModule` and confirm height 24.
- [ ] Screenshot the running bar; confirm 5 app icons and the new glyphs.
- [ ] `qs -c chameleon ipc call chameleon get layout bars.top.left` shows `pinned`.
