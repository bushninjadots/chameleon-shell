# Inkform Notes: design

2026-12-12 · status: built (feat/inkform-notes; Super+N / Super+Shift+N binds pending the user)

## Intent
The user wants one place for a scratchpad, notes, to-dos and dated things ("scratchpad, notes and todo vibe, calendar dates
and stuff"), reachable quickly from the bar and drawn in the Inkform style they like best ("Inkform is a thousand times
better"). They don't like how notes and the calendar feel in Bento today (no specific reason given). Success: jotting a
line takes a second; longer notes, to-dos and dated notes live in the same place; it looks like a sibling of the
Inkform launcher.

## Goals
- A bar module (pen glyph + count of open to-dos) that opens a tiny **quick-capture** field dropping from the bar.
- A full-screen **Inkform Notes stage**, a sibling of the Inkform launcher (Super+N, or Shift+Enter / a click from quick
  capture): a big ink-ring capture field on the left, tabs **Scratch / Notes / To-do / Days** on the right, a **day ribbon**
  along the bottom marking days with dated notes.
- Capture grammar in both fields: Enter = scratch line; Tab before Enter (or a `[] ` prefix) = to-do; Shift+Enter in the
  stage = a note that opens in the editor; `@fri`, `@13`, `@2026-12-20` (+ optional `14:30`) = a dated note on that day
  (a time sets a reminder, as the Bento card does today).
- Notes (the Notes tab) have a title line and a multi-line body, edited in the stage's right pane.
- One store: what's written here shows in Bento's Notes card and the Calendar, and the reverse.

## Non-goals
- Sync, sharing, attachments, images, rich text or markdown rendering (plain text bodies; maybe later).
- Redesigning Bento's Notes/Calendar cards now (they keep working on the same stores; a later pass can restyle them or
  turn them into a doorway to the stage).
- A second calendar engine: dated notes stay in TimeService.

## Anti-goals
- Two note stores that drift apart.
- Capture slower than today's Bento field (no mandatory clicks, no dialogs).
- Losing existing notes (notes.json and time.json keep loading unchanged).

## Current state (what this builds on)
- Scratch notes: `services/ControlCenterService.qml` (332/350 lines) owns `~/.local/state/chameleon/notes.json`:
  `{ id, text, pinned, done, updatedAt }`, sorted pinned-first then newest (`modules/bento/ControlCenterLayout.js sortNotes`),
  capped at 50, write-debounced through `flushTimer`, `noteSaveError` on failure.
- Dated notes: `services/TimeService.qml` owns time.json notes `{ id, day, text, remindAt, fired }` with `addNote(day, text,
  clock)`, `notesFor(day)`, `noteDays`, reminders firing through notifications.
- Bento `modules/bento/cards/NotesCard.qml` reads both; `Ui.noteDay` picks the day.
- Inkform launcher: `modules/launcher/InkformLauncherWindow.qml` (overlay PanelWindow, exclusive keyboard,
  HyprlandFocusGrab) hosting `InkformStage.qml`; the ink is `InkformCanvas` (GPU field + ring shader) and now
  `InkformSilk`. Opened by `Ui.launcherOpen`, IPC `chameleon launcher`, Super+Space style bind in hyprland.lua.
- Bar modules: `modules/bar/ModuleCatalog.js` (names + registry), a `Module` + `BarWell` pattern (see StashModule),
  popouts out of the bar via the island popout stage.
- Super+N and Super+Shift+N are unbound in ~/.config/hypr/hyprland.lua.

## Approaches considered
- **A · Inkform Notes stage (picked)**, full-screen sibling of the launcher, plus **C's quick capture** from the bar.
  Fastest capture, most in keeping with Inkform; long writing happens in the stage's editor pane.
- B · Bar popout only: small and never covers work, but cramped, close to what the user already dislikes in Bento.
- C · Quick capture + a separate windowed notes app: most capable, but a second big surface and less "Chameleon".
The user picked A with C's quick-capture field ("yes what you say").

## Design
### Data
- New `services/NotesService.qml` (singleton) takes over notes.json from ControlCenterService (same path, same write
  path and error surface), so ControlCenterService shrinks and Bento calls NotesService. Items gain optional fields:
  `kind` ("scratch" | "todo" | "note", missing = "scratch"), `body` (string, notes only), `createdAt`. Old files load
  as scratch. Cap raised from 50 to 500. Pure helpers (parse capture grammar, sort, filter by kind, counts) in
  `services/notes/NotesLogic.js` with a node check `tools/notes-check.mjs`.
- Dated notes stay in TimeService; the capture parser routes `@day` lines to `TimeService.addNote`.
- Promoting: any scratch line can become a to-do or a note (and back) from the stage.

### Surfaces
- **Bar module** `notes` (ModuleCatalog name "NOTES"): pen glyph + open to-do count (hidden at 0). Click = quick capture;
  middle-click / right-click = open the stage. Optional per-module setting to show the next reminder instead of the count.
- **Quick capture**: a small field dropping from the bar module (existing bar popout pattern), keyboard focus on open,
  Enter saves and closes, Esc closes, Shift+Enter hands the text to the stage. Shows a one-line toast-like confirmation
  ("SAVED · TODO", "SAVED FOR FRI 13").
- **Inkform Notes stage**: `modules/notes/` window like InkformLauncherWindow (overlay, exclusive keyboard, focus grab,
  blurred translucent backdrop, faint InkformSilk). Left: ink ring + big capture field with the same grammar, live hint
  under it showing what Enter will do. Right: tabs Scratch / Notes / To-do / Days with keyboard navigation (Up/Down,
  Ctrl+Tab between tabs, Delete removes, Space toggles a to-do, P pins). Notes tab: list + editor pane (title + body,
  autosave on pause/close). Days tab: the selected day's notes; the bottom day ribbon (two weeks around today, days with
  notes marked, arrows to move) selects the day. Ink: typing kicks the silk; saving bursts ink from the field toward the
  list row it lands in (reusing the launcher's GPU field where practical).
- Open: IPC `chameleon notes` (toggle stage) and `chameleon noteCapture`; Super+N = stage, Super+Shift+N = quick capture
  (binds added to hyprland.lua outside the repo, as the other Chameleon binds are).
- Ui: `notesOpen` joins `exclusiveOverlays`.

### Rules it follows
- Theme tokens only; signal = focus/selection, nominal = done to-dos, warning only for save faults (with [!]).
- Durations through Theme.animMs; ink/silk off under reduced motion; FrameAnimations gated on visible.
- File limits (modules 350, services 350, components 250); new files split by surface.
- qt-qml-review on the changed files; check-all green; QA copy for visuals (never open keyboard-grabbing panels on the
  live session).

### Decisions settled after the builder check (designer's calls, the user can overrule)
- **Dated to-dos and notes** (`[] call dentist @fri 14:30`, Shift+Enter on `Trip plan @20`): stored in notes.json with a
  `day` field (and `remindAt`), so they keep kind / done / body and show in the To-do or Notes tab *and* on that day.
  Plain dated lines keep going to TimeService as today. Reminders for notes.json items fire through the same
  notification path as TimeService's (NotesService exposes its due items; one reminder timer owner, no duplicates).
- **Existing data**: items without `kind` load as scratch, `done` kept (scratch lines can still be ticked off). The bar
  count is `kind == "todo" && !done`. Bento's Notes card shows scratch lines and to-dos (notes appear as their title,
  opening the stage on activate); its day view shows TimeService notes plus notes.json items with that `day`.
- **Cap 500, never a silent drop of a to-do or note**: at the cap, the oldest *done* scratch lines are pruned first; if
  nothing can go, the write is refused and `saveError` shows "[!] NOTES FULL" in the stage and quick capture.
- **Stage focus**: opens with the capture field focused. Down (or Ctrl+J) moves into the list; Up from the first row or
  Esc returns to the field; Esc in an empty field closes the stage. List keys (Space toggle, P pin, Delete, Enter =
  open in editor) act only while the list has focus. Tab in the field marks the line a to-do only when it has text;
  Ctrl+Tab / Ctrl+Shift+Tab switch tabs anywhere.
- **Days**: the Days tab and the ribbon show dated items from both stores; the ribbon marks days with any dated item or
  reminder. The selected day is `Ui.noteDay`, shared with Bento.
- **Date words**: `@fri` = the next Friday including today; `@13` = the next 13th including today; a time already past on
  that day moves to the next occurrence (next week / next month); `@today`, `@tomorrow`, `@2026-12-20` also work. The
  live hint under the field always shows the resolved date before Enter. Pinned in tools/notes-check.mjs.

## Left to the builder
- Exact ink effects on save (burst vs tendril), sizes and spacing, ribbon length, the pen glyph.
- Whether quick capture reuses BarPopoutStage or a small dedicated layer window.
- Editor details (word wrap, scrolling, max body length).
