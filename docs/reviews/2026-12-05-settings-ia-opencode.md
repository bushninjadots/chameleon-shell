# Settings panel — independent IA review (opencode)

Target: `modules/RuntimeCustomizer.qml` + `modules/customizer/*`. Mode: **Operate** (task completion,
scanability, native expectations). Source: PRODUCT.md / DESIGN.md + the current card map.

## What exists now

| Tab | Cards | Problem |
|---|---|---|
| HOME | Presets, Wallpaper, Quick switches, More | Catch-all; “More” is navigation disguised as content |
| BAR | Top bar, Bottom bar, Modules, Clock, Bar motion, Geometry (corners/borders/notches) | 7+ cards in one long scroll; three different jobs (appearance, content, geometry) |
| LOOK | Colours, Panel readability, Colour fine-tuning, Motion, Glass & blur, Visualiser, Pen looks | “Look” is a grab bag; Motion sits under colour; pen skins are buried |
| WINDOWS | Screen frame, Window frames, Window layout, Scrolling layout, Dwindle/master, Window effects | The screen bezel is not a window; Hyprland layout dominates the tab |
| (ADVANCED) | Hides the WINDOWS tab | Inconsistent: advanced controls exist in every tab, but only one tab is hidden |

Other issues: one long scroll per tab with no section anchors; the only shortcut is Ctrl+K search;
duplicate switches (Home quick toggles vs the canonical control); destructive resets live in the footer
away from the domains they reset.

## Proposed structure (5 task-based tabs)

1. **HOME** — start here. Presets (preview), current-look summary, 4–6 quick toggles that jump to their
   canonical control, wallpaper entry, Edit bar. First-run tips. No “More” card.
2. **BAR** — everything about the bar. Sub-sections: APPEARANCE · MODULES · CLOCK · GEOMETRY
   (corners, borders, notches). Top and bottom bar in one appearance section with a bar switcher.
3. **STYLE** (rename LOOK) — COLOUR · GLASS · MOTION · PEN. Move Motion out of the colour card; put the
   pen looks next to the theme that drives them; keep the visualiser under GLASS.
4. **WINDOWS** — FRAME (screen bezel + focus frames) · HYPR (layout, scrolling, dwindle/master, effects).
   The screen frame stays here but is clearly labelled “screen frame”, not a window.
5. **SYSTEM** — resets (theme / shape / layout / safe), config folder, diagnostics, tips/about.
   The footer reset row can move here; keep SAFE RESET behind the existing 10 s auto-revert.

## Navigation rules

- **Section chips, not one endless scroll.** Each tab shows 3–4 sub-section chips and one section at a
  time, or collapsible cards. The panel is 416 px wide; sub-tabs fit better than a 2-column layout.
- **Advanced is inline.** `ADVANCED` reveals extra rows inside the current section and stays put. It must
  not hide a whole tab or move the user.
- **One source of truth per setting.** A quick switch either writes the same value as the canonical
  control or is removed. No two switches that disagree.
- **Search stays.** Group Ctrl+K results by tab + section and jump to the control, not just the tab.
- **Copy is task language.** “Where should the bar sit?”, not “attach”; each section gets a one-line
  purpose and a current-value summary.
- **Destructive actions are grouped** under SYSTEM, each with scope + undo wording.

## Keep / merge / remove (new surfaces and effects)

**KEEP** — presets (signature), pen looks/skins, glass + decals + visualiser, motion presets,
parametric geometry/notches, screen bezel/focus frames, Hyprland layout. These are the identity.

**MERGE** — Home quick switches into canonical controls (or make them jump); Motion into STYLE › MOTION;
screen-frame cards under WINDOWS › FRAME; geometry cards under BAR › GEOMETRY.

**REMOVE** — the “More” card; the tab-hiding ADVANCED behaviour; the duplicate visualiser switch;
dead footer hints (`HudFrame.showFooter`/`footerText` are not rendered); any control whose only effect
is writing state nothing reads.

**NEEDS-USER** — whether Cyber / Relay / Daybreak / Faultline remain separate looks or fold into presets;
whether Dashboard / WorkspacePeek get hosted or deleted; whether Desk HUD / Reactor stay.

## Migration

- Keep tab ids stable where possible (`home`, `bar`, `look` → `style`, `windows`, new `system`).
- Map old ids in `RuntimeCustomizer.activeTab` (it already normalises legacy names).
- Keep panel position/size/advanced/tips persistence.
- Move cards without rewriting their internals; the refactor is navigation and grouping first.
- Test each wave: `quickshell -p`, `tools/state-check`, `tools/bar-presets-check`, and a keyboard-only
  pass (Tab/Shift+Tab, Ctrl+K, Esc) at 416 px and at the 560 px max width.
