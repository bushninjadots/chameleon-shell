# SYS.CFG settings: one place per thing

20 December 2026 · Chameleon · settings information architecture

## Problem
Five tabs grew by accretion. BAR › APPEARANCE holds 11 cards (surface, top/bottom bar, pill, density, visualiser,
auto-hide, notch motion, notch text, notches, monitors). STYLE › DESKTOP is a catch-all of 13 unrelated cards
(launcher, wallpaper picker, ink backdrop, arrival, control center, pet, dock, widgets, overview ink, music dial,
music bar, procedural wallpaper). Window things are split between WINDOWS and STYLE.

## Rule
Tabs are named after what you see on screen. Each card lives in exactly one section. Sections hold 1–5 cards.
Cards move as whole units; their controls, keys and wording do not change in this pass.

## The map now (24 December 2026, 22 pages)
One job per page. The first card is what you came for; rarer cards start closed under it (their badge says how they are
set), and the finest controls sit behind a line inside their card (`CustomizerMore`). Ctrl+K opens whatever is closed.

| Tab | Sections → cards |
|---|---|
| HOME | Looks · Quick switches · Wallpaper · Context profile |
| THEME (id look) | COLOURS & TEXT (colours): Colours, Text size and font, Colour finish, Borders & outlines, Panel contrast, Colour tweaks · CORNERS & GLASS (shape): Corners, Shell borders, Shell glass, Warning stripes · MOTION: Motion · INK (ink): Ink, Window ink, Ink backdrop, Ink ring |
| BAR (id bar) | LAYOUT: Bar style, Top bar, Bottom bar, Auto-hide, Monitors · STYLE: Bar and island style, Island and popout backgrounds, Module text and extras, Ink line, Skin · MODULES: Bar modules, Clock, Audio visualiser · NOTCH & PILL: Notches, Notch motion, Notch text, Activity pill, Prism · SCREEN FRAME (frame): Screen frame |
| DESKTOP (id desktop) | WALLPAPER: Wallpaper picker, Procedural wallpaper · WIDGETS: Desktop widgets · DOCK, PET & ASH (dock): App dock, Desk pet, Ash figure, Album art in ink |
| WINDOWS (id windows) | LAYOUT: Window layout, Scrolling layout, Dwindle and master, Per-workspace layouts · LOOK: Window effects, Liquid glass for apps, Window animations · BORDERS (frames): Window frames, Lit window edge, Window borders |
| PANELS (id panels) | LAUNCHER · CONTROL CENTER · MUSIC |
| SYSTEM (id system) | LOCK & PRIVACY (screen): Screen & lock, Activity privacy · START & MOUSE (start): Apps that start with the computer, Mouse pointer, Hot corners · UNDO & RESET (history): Edit history, Reset · ABOUT: About settings, Tokens JSON, Events, State folder |

An old name whose page became a card (`bar/clock`, `privacy`, `inkline`) opens that card: `"bar/modules#Clock"` in the
alias tables of SettingsNav.js. The first map, from 20 December, is kept below for its reasons.

## First map (7 tabs, Alt+1..7)
| Tab | Sections → cards |
|---|---|
| HOME | Looks · Context profile · Wallpaper (quick) · Quick switches |
| THEME (id look) | COLOURS: Colours, Colour finish, Borders & outlines, Panel contrast, Colour tweaks · SHAPE: Corners, Shell borders, Glass · MOTION: Motion |
| BAR (id bar) | LAYOUT: Bar surface, Top bar, Bottom bar, Monitors · MODULES: Module style, Bar modules, Bar density & widgets · NOTCH & PILL: Notches, Notch motion, Notch text, Activity pill, Prism · HIDE: Auto-hide · CLOCK: Clock · VISUALISER: Audio visualiser |
| DESKTOP (id desktop) | WALLPAPER: Wallpaper picker, Procedural wallpaper · WIDGETS: Desktop widgets · DOCK & PET: App dock, Desk pet · BACKDROPS: Flowy ink backdrop, Arrival Core, Workspace overview ink |
| WINDOWS (id windows) | LAYOUT: Window layout, Scrolling layout, Dwindle and master, Per-workspace layouts · LOOK: Window effects, Window borders · FRAMES: Window frames, Screen frame |
| PANELS (id panels) | LAUNCHER: Launcher · CONTROL CENTER: Control center · MUSIC: Music dial & skin, Music bar |
| SYSTEM (id system) | SCREEN: Screen & lock · PRIVACY: Activity privacy · HISTORY: Edit history, Reset · ADVANCED: Events, Tokens JSON, State folder · ABOUT: About SYS.CFG |

## Compatibility
Old tab ids and deep links keep working through one alias table in SettingsNav.js:
look/desktop → desktop/*, bar/appearance → bar/layout, bar/prism → bar/notch, windows/frame → windows/frames,
windows/effects → windows/look, system/reset → system/history, system/tools → system/advanced, look/colour → look/colours.

## Status (20 December 2026)
Waves 1–4 done: 27 cards extracted into their own files (20 by opencode, 7 bar cards split by Claude), SettingsNav.js
drives the sidebar, the compact header, the section strips, Ctrl+K groups, Alt+1..7 and `cfg open`, and seven tab files
compose the cards. Cards that now sit alone in a section (Auto-hide, Audio visualiser, Notches, Notch motion) no longer
hide behind ADVANCED. Checks: tools/settings-bar-check.mjs (every section non-empty, cards where the map says, aliases),
tools/frames-check.mjs. Next: merge duplicated controls (two "Glass optics" pickers, Bar surface vs Top bar shape,
event hold time in two cards) — a wording/behaviour change, so one card at a time.

## Waves
1. Extract every inline card into its own file (no behaviour change). Split BarExtrasCard and BarMotionCard per card.
2. SettingsNav.js: tabs, sections, aliases, labels — one source for sidebar, compact header, search groups, Alt keys, IPC.
3. New tab files compose the extracted cards per the map; old tab files removed.
4. QA copy screenshots of every section, search, deep links, keyboard; ci-checks.
