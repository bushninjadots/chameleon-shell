# Inkform Notes Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A bar notes module with a quick-capture drop-down and a full-screen Inkform Notes stage (Scratch / Notes / To-do / Days + day ribbon), on one shared notes store.

**Architecture:** A new `NotesService` singleton takes over notes.json from ControlCenterService; all parsing, sorting, capping and date rules live in a pure `NotesLogic.js` pinned by a node check. Surfaces are thin QML on top: a bar module + anchored capture window (StashDrawer pattern) and an overlay stage window (InkformLauncherWindow pattern) reusing InkformSilk and the launcher ring.

**Tech Stack:** Quickshell (Qt 6.12 QML), `.pragma library` JS, Node checks (`tools/*-check.mjs`, vm-loaded), Hyprland Lua binds.

**Spec:** `docs/superpowers/specs/2026-12-12-inkform-notes-design.md`

## Global Constraints
- Line limits: modules/*.qml 350, services/*.qml 350, components 250, pure JS 480.
- No hex colours outside Theme/ThemeState/presets; no literal font sizes (Theme.sizeXs..sizeXl, sizeRead).
- Theme.signal = focus/selection only; Theme.nominal = done/healthy; Theme.warning = faults only, always with `[!]`.
- Every duration through `Theme.animMs()`; ink/silk/FrameAnimation gated on `visible && !Theme.reducedMotion`.
- Services: `pragma Singleton`, no UI imports; processes as argument arrays; `ShellState.clone()` for deep copies.
- Store: `~/.local/state/chameleon/notes.json` (same file as today), cap **500**, never silently drop a to-do or note.
- Old items load unchanged: missing `kind` = "scratch", `done` kept.
- Never open keyboard-grabbing panels on the live session for QA: use a QA copy (`quickshell -p <scratch dir>`).
- After each task: `bash tools/check-all.sh` green; qmlformat on changed QML; journal clean after the live reload.

## Review Focus
- Typing `@fri` / `@13` near midnight, on the named day itself, or with a past time: lands on the date the hint showed (Task 1 tests pin the rules).
- A corrupt or hand-edited notes.json (non-array, null items, wrong types): loads what is valid, never wipes the file on the next save (Task 1 normalize test + Task 2 "load failure keeps file" step).
- Hitting 500 items with only to-dos and notes: write refused, "[!] NOTES FULL" shown, nothing lost (Task 1 cap test, Task 2 surfaced error).
- Quick capture and stage open at once, or the shell reloading mid-edit: the editor's unsaved body is flushed on close/destroy, not lost (Task 5 step).
- Bento and the stage editing the same item: both read NotesService, so no stale copies (Task 2 swaps Bento to NotesService).

---

### Task 1: NotesLogic.js + node check

**Files:**
- Create: `services/notes/NotesLogic.js`
- Create: `tools/notes-check.mjs` (vm-load pattern of `tools/time-check.mjs`)

**Interfaces:**
- Produces (all pure, no Date.now() inside; `now` is passed in as ms):
  - `normalize(raw) -> Item[]`, Item = `{ id, text, kind: "scratch"|"todo"|"note", done, pinned, body, day, remindAt, fired, createdAt, updatedAt }` (strings default "", numbers 0, bools false; `day` "" or "yyyy-MM-dd").
  - `sortItems(items) -> Item[]` pinned first, then `updatedAt` desc (same order as ControlCenterLayout.sortNotes).
  - `withCap(items, cap) -> { items, ok }`: if over cap, drop oldest `kind==="scratch" && done` first; if still over, `ok:false` and the input returned unchanged.
  - `openTodoCount(items) -> int` (`kind==="todo" && !done`).
  - `ofKind(items, kind)`, `onDay(items, day)`, `itemDays(items) -> string[]`.
  - `resolveDay(token, now) -> "yyyy-MM-dd" | ""` tokens: `today`, `tomorrow`, `mon..sun` (3+ letters), `1..31`, `yyyy-mm-dd`.
  - `parseCapture(text, mode, now) -> { ok, kind, text, day, clock, remindAt, hint, error }`; mode "line" | "todo" | "note"; a `[] ` prefix forces "todo"; an `@token` (+ optional `HH:MM` after it) sets day/clock; `hint` is the uppercase preview the UI shows (e.g. `"TODO · FRI 13 DEC 14:30"`).
  - `dueReminders(items, now)`, `markFired(items, ids)`, `nextReminder(items, now) -> { id, at } | null`.

- [ ] **Step 1: Write the failing tests** in `tools/notes-check.mjs`, each a `check(name, fn)` with `assert`:
  - `normalize-old-file`: `[{id:"n_1",text:"a",pinned:true,done:true,updatedAt:5}]` → kind "scratch", done true, body "", day "".
  - `normalize-garbage`: `null`, `{}`, `[null, 3, {text:""}, {id:"x",text:"ok",kind:"weird"}]` → only `x` survives, kind "scratch".
  - `cap-prunes-done-scratch-first`: 500 items (3 of them done scratch) + 1 new → 500 items, ok true, exactly the oldest done scratch item removed, every todo/note kept.
  - `cap-refuses`: 500 todos/notes + 1 → ok false, items unchanged.
  - `open-todo-count`: mixed list → counts only open todos.
  - `resolve-day` with now = Fri 2026-12-11 10:00 local: `fri`→"2026-12-11", `mon`→"2026-12-14", `13`→"2026-12-13", `11`→"2026-12-11", `10`→"2027-01-10", `tomorrow`→"2026-12-12", `2026-12-20`→ itself, `foo`→"".
  - `past-time-rolls`: now Fri 10:00, `"call @fri 09:00"` → day "2026-12-18"; `"@11 09:00"` → "2027-01-11"; `"@today 09:00"` → error (no roll for explicit today) with hint `"[!] TIME HAS PASSED"`.
  - `parse-modes`: `("buy milk","line")` → scratch; `("[] buy milk","line")` → todo text "buy milk"; `("Trip plan @20","note")` → note, day "2026-12-20"; `("","line")` → ok false.
  - `reminders`: item with remindAt ≤ now and !fired → due; markFired flips it; nextReminder picks earliest unfired future.
- [ ] **Step 2: Run** `node tools/notes-check.mjs` → FAIL (file missing).
- [ ] **Step 3: Implement** `services/notes/NotesLogic.js` (`.pragma library`). Reuse the clock rules of `services/time/TimeLogic.js parseClock` by copying the function (pure libs can't import each other through vm in the check). Weekday matching on the first 3 letters, English.
- [ ] **Step 4: Run** `node tools/notes-check.mjs` → all PASS; `bash tools/check-all.sh` → green.
- [ ] **Step 5: Commit** `feat(notes): NotesLogic (kinds, cap, capture grammar, date words) + notes-check`.

### Task 2: NotesService takes over notes.json; Bento reads it

**Files:**
- Create: `services/NotesService.qml`
- Modify: `services/ControlCenterService.qml` (remove notes, notesPath, noteSaveError, _commitNotes…deleteNote and the notes FileView/flush branch)
- Modify: `modules/bento/cards/NotesCard.qml` (ControlCenterService.* note calls → NotesService.*; list = `ofKind scratch + todo`; day view = TimeService.notesFor(day) + NotesService.onDay(day))
- Modify: `tools/control-center-check.mjs` if it asserts the removed notes API

**Interfaces:**
- Consumes: Task 1 functions.
- Produces (`NotesService`): `property var items`, `readonly property int openTodos`, `property string saveError`, `readonly property var days` (union of itemDays + TimeService.noteDays),
  `capture(text: string, mode: string) -> { ok: bool, message: string }` (routes plain dated lines to `TimeService.addNote`, everything else into items; message like `"SAVED · TODO"`, `"SAVED FOR FRI 13"`, or `"[!] …"`),
  `add(kind, text, day, remindAt) -> string id`, `update(id, patch: object)`, `toggleDone(id)`, `togglePin(id)`, `setKind(id, kind)`, `remove(id)`.

- [ ] **Step 1:** Write `NotesService.qml`: FileView on notes.json (preload, atomicWrites, printErrors false) with the same "only write after the file loaded" guard ControlCenterService has (`_loaded` / pending merge), 200 ms debounced save, mkdir like TimeService. On parse failure: keep `items` empty **and do not save until a successful load or an explicit user edit** (Review Focus: corrupt file). Reminders: one one-shot Timer aimed at `nextReminder`, firing `notify-send -u critical -a Chameleon` exactly like `TimeService._notify`.
- [ ] **Step 2:** Cap: every mutation goes through `withCap(sortItems(next), 500)`; on `ok:false` set `saveError = "NOTES FULL"` and keep the old list.
- [ ] **Step 3:** Strip the notes code from ControlCenterService; switch NotesCard to NotesService; the card's fault line reads `NotesService.saveError`.
- [ ] **Step 4: Verify:** `bash tools/check-all.sh` green; live reload clean in `journalctl --user -u chameleon.service`; existing notes still listed in Bento (read-only look via screenshot of a QA copy, or ask the user); `wc -l services/ControlCenterService.qml services/NotesService.qml` both ≤ 350.
- [ ] **Step 5: Commit** `feat(notes): NotesService owns notes.json; Bento notes read it`.

### Task 3: Bar module + quick capture

**Files:**
- Create: `modules/bar/NotesModule.qml` (Module + BarWell, pen glyph `✎` + `NotesService.openTodos` when > 0; Accessible name "Notes, N open to-dos")
- Create: `modules/notes/NotesCapture.qml` (PanelWindow anchored under the module, StashDrawer placement via `modules/stash/StashPlacement.js`, HudFrame chassis, exclusive keyboard, HyprlandFocusGrab closes)
- Modify: `modules/bar/ModuleCatalog.js` (`names.notes = "NOTES"`, `registry.notes = "bar/NotesModule.qml"`)
- Modify: `services/Ui.qml` (`property bool notesOpen`, `property bool noteCaptureOpen`, `property var noteCaptureAnchor`, both opens in `exclusiveOverlays` + `_only` handlers)
- Modify: `shell.qml` (LazyLoader for NotesCapture on `Ui.noteCaptureOpen`; IpcHandler `notes()` toggles `Ui.notesOpen`, `noteCapture()` toggles capture on the focused screen's notes module or a top-right fallback)

**Interfaces:**
- Consumes: `NotesService.capture`, `openTodos`, `saveError`.
- Produces: `Ui.notesOpen`, `Ui.noteCaptureOpen`, `Ui.noteCaptureAnchor`, `Ui.noteDraft` (string handed to the stage on Shift+Enter).

- [ ] **Step 1:** `node tools/bar-module-contract-check.mjs` after registering → PASS (catalogue, registry and file agree).
- [ ] **Step 2:** Module: left click toggles capture (anchor = this module), right/middle click sets `Ui.notesOpen = true`; keyboard Space/Return like StashModule; in edit mode does nothing.
- [ ] **Step 3:** Capture window: one TextInput (Theme.fontDisplay, sizeXl), live hint line under it from `parseCapture(...).hint`; Enter → `capture(text, tabArmed ? "todo" : "line")`, show the message 900 ms then close; Tab arms to-do (only with text); Shift+Enter → `Ui.noteDraft = text; Ui.noteCaptureOpen = false; Ui.notesOpen = true`; Esc closes.
- [ ] **Step 4: Verify** in a QA copy whose shell.qml loads only NotesCapture with keyboard focus **None** and a fixed anchor: screenshot shows field + hint; typing driven by a Timer (as the launcher QA does); `bash tools/check-all.sh` green; live reload clean.
- [ ] **Step 5: Commit** `feat(notes): bar module + quick capture`.

### Task 4: Notes stage window, capture side and list

**Files:**
- Create: `modules/notes/NotesWindow.qml` (copy of InkformLauncherWindow's shell: overlay, exclusive keyboard, focus grab, `visible: Ui.notesOpen`, namespace `chameleon-notes`)
- Create: `modules/notes/NotesStage.qml` (backdrop like InkformStage, `InkformSilk` with `query` = field text, left capture column with the ring, right tab column, bottom ribbon slot)
- Create: `modules/notes/NotesList.qml` (tabs SCRATCH / NOTES / TO-DO / DAYS with counts; ListView of items; key handling)
- Modify: `shell.qml` (LazyLoader for NotesWindow on `Ui.notesOpen`)
- Modify: `services/Hypr.qml`: add `notes(-capture)?` to the `chameleon-(…)` namespace alternation in both `_blurLua` (line ~76) and the hyprctl batch rule (line ~81), so the stage and the capture window get the launcher's blur.

**Interfaces:**
- Consumes: Task 2 service API, Task 3 Ui props, `modules/launcher/InkformSilk.qml` (`shown`, `openT`, `query`).
- Produces: `NotesList { tab: string; selectedId: string; signal openItem(string id); signal backToField() }`, `NotesStage { focusField(); }`.

- [ ] **Step 1:** Ink: reuse `modules/launcher/InkformCanvas.qml` as is (ring + GPU particles forming the typed word): `query` = field text, `activeItem: null`, `rowYs` = the visible list rows, `selectedRowIndex` = the list selection, ring geometry like InkformStage (`ringCx: width*0.285`). Field = TextInput (fontDisplay, sizeXl*2), hint under it, `Ui.noteDraft` prefilled on open then cleared.
- [ ] **Step 2:** Focus model exactly as the spec's "Stage focus" decision: field focused on open; Down/Ctrl+J → list; Up on first row / Esc in list → field; Esc in empty field closes; list keys Space (todo toggle), P (pin), Delete (remove), Enter (open in editor / Days: select); Ctrl+Tab / Ctrl+Shift+Tab switch tabs anywhere; Tab in field arms to-do only with text.
- [ ] **Step 3:** Save feedback: on `capture` ok, kick the silk and flash the target tab's count (OpacityAnimator, Theme.animMs(220)).
- [ ] **Step 4: Verify** in a QA copy (keyboard focus None, scripted typing): screenshots of each tab; fps ≥ 100 in the QA log like the launcher QA; check-all green; files ≤ 350 lines.
- [ ] **Step 5: Commit** `feat(notes): Inkform Notes stage with capture field and lists`.

### Task 5: Editor pane and day ribbon

**Files:**
- Create: `modules/notes/NotesEditor.qml` (title TextInput + body TextEdit, wrap, Flickable; autosave 600 ms after the last keystroke via `NotesService.update(id, { text, body })`; flush on close and `Component.onDestruction`)
- Create: `modules/notes/NotesDayRibbon.qml` (14 days from today-3, marked if in `NotesService.days`, today in signal, selected underlined; ‹ › shift by 7; click sets `Ui.noteDay`)
- Modify: `modules/notes/NotesStage.qml` (editor replaces the list's right half when a note is open; ribbon at the bottom)

**Interfaces:**
- Consumes: `NotesList.openItem(id)`, `Ui.noteDay`, `NotesService.days`, `TimeService.notesFor`, `NotesService.onDay`.
- Produces: none for later tasks.

- [ ] **Step 1:** Editor: Esc returns to the list with the body flushed; an empty title on close keeps the first body line as the title.
- [ ] **Step 2:** Days tab lists `TimeService.notesFor(Ui.noteDay)` + `NotesService.onDay(Ui.noteDay)` with times; Delete removes from the right store.
- [ ] **Step 3: Verify** QA screenshots (editor open, ribbon with marked days), close-while-typing keeps the text (QA: set text, toggle `Ui.notesOpen`, reopen, read back through a console.log), check-all green.
- [ ] **Step 4: Commit** `feat(notes): note editor and day ribbon`.

### Task 6: Binds, settings entry, docs, review

**Files:**
- Modify (outside the repo): `~/.config/hypr/hyprland.lua`: Super+N → `qs ipc … call chameleon notes`, Super+Shift+N → `… noteCapture` (same style as the Super+M bind at line ~481)
- Modify: `README.md` module list, `PRODUCT.md` (a Notes journey line), `modules/customizer/SettingsIndex.js` only if modules are indexed there
- Modify: `docs/superpowers/specs/2026-12-12-inkform-notes-design.md` status → built

- [ ] **Step 1:** Add the binds; `hyprctl reload` is the user's call (ask first).
- [ ] **Step 2:** Run qt-qml-review on all new/changed QML; fix findings above confidence 80.
- [ ] **Step 3:** `bash tools/check-all.sh` green; journal clean for 2 min after reload.
- [ ] **Step 4: Commit** `docs(notes): binds, README, PRODUCT`; merge/push only when the user says so.
