# Notes Margin Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development. Steps use checkbox (`- [ ]`) syntax.

**Goal:** A slim right-edge Inkform "Margin" notes view that Super+T opens, with search-as-you-type ink.

**Architecture:** Pure ranking/row logic in NotesLogic.js (node-tested); a layer-shell window + content split in
modules/notes/; reuse NotesService, InkformCanvas, InkformSilk and the full view.

**Tech Stack:** Quickshell (Qt 6 QML), node checks in tools/.

**Spec:** docs/superpowers/specs/2026-12-12-notes-margin-design.md

## Global Constraints
- Rules from CLAUDE.md / ARCHITECTURE.md: modules ≤350 lines, JS ≤480; no hex outside Theme/ThemeState/presets; no literal font sizes (Theme.sizeXs..sizeXl); durations via Theme.animMs(); Theme.signal = focus/selection only; Theme.warning only with "[!]"; animate opacity/Translate/scale, never width/height.
- shell.qml is at its 200-line cap: do not grow it (change the existing notes() body only).
- Motion/timers/FrameAnimation gated on visible && !Theme.reducedMotion.
- Enter in the field always saves; Enter on a selected list row opens. Never the other way.
- QA: copies built from the worktree, keyboard focus None, CHAMELEON_STATE_DIR = scratch copy of notes.json; never open keyboard-grabbing panels on the live session; kill only your own PIDs.

## Review Focus
- Typing a line similar to an existing note then Enter → saved as new, not opened.
- Midnight while open: "today", week cells and the to-do split roll over.
- Empty store / only done items / 500 items: list and ink behave (no stray tendril to a missing row).
- Closing via outside click with typed text: text comes back next open (Ui slot, like the stage).
- Super+T twice: closes; Super+T while the full view is open: switches to the Margin.

---

### Task 1: Margin logic
**Files:** Modify `services/notes/NotesLogic.js`; Modify `tools/notes-check.mjs`.
**Produces:** `searchItems(items, query) -> items[]` (case-insensitive over text+body; score prefix 3 > word-start 2 > contains 1; ties: pinned, then not done, then updatedAt desc; done last; empty/blank query → []); `marginRows(items, today) -> {todos, scratch}` (todos: open to-dos, overdue+today first by day/remindAt, then undated by updatedAt desc; scratch: last 4 non-done scratch by updatedAt desc); `weekDays(today) -> ["yyyy-MM-dd" × 7]` starting today.
- [ ] Tests first in notes-check: search ranking (prefix beats contains; pinned tie-break; done last; blank → []); marginRows (overdue before today before undated; done excluded; scratch cap 4); weekDays across a month/year end (2026-12-29 → … 2027-01-04). Run → FAIL. Implement. Run → PASS. Commit `feat(notes): margin search + rows logic`.

### Task 2: Window, routing, Ui
**Files:** Create `modules/notes/NotesMarginWindow.qml` (PanelWindow: right edge, under the bar, width min(420, 24% screen), namespace chameleon-notes-margin, overlay, exclusive keyboard, HyprlandFocusGrab with the 250 ms open guard, keyFocus property for QA, slide-in Translate); Modify `modules/notes/NotesHost.qml` (LazyLoader on Ui.notesMarginOpen by URL); `services/Ui.qml` (`notesMarginOpen`, `noteOpenId` (full view opens this item in its editor), `noteMarginDraft`; notesMarginOpen in exclusiveOverlays + _only); `shell.qml` notes() body → toggles Ui.notesMarginOpen (no new lines); `modules/bar/NotesModule.qml` right click → margin, middle → full view; `services/Hypr.qml` blur regex `notes(-capture|-margin)?` (all three places); `modules/notes/NotesStage.qml` opens Ui.noteOpenId in its editor on open then clears it.
- [ ] Window holds a placeholder content Item (Task 3 fills it). Offscreen Ui check: toggling margin closes stage/capture and vice versa; noteOpenId handed to the stage. check-all green. Commit `feat(notes): margin window and routing`.

### Task 3: Margin content
**Files:** Create `modules/notes/NotesMargin.qml` (header date + "MONTH · N OPEN", the field with hint/status, keys per spec, list wiring), `modules/notes/MarginWeek.qml` (7 cells, ink dots from NotesService.days, click picks a day, signal selection only for the picked day), `modules/notes/MarginList.qml` (rows from marginRows / searchItems / day view; sections TO-DO and SCRATCH when the field is empty; selection by id; Space/P/Delete/Enter; strike for done; exposes visible row Ys for the ink).
- Enter in field → NotesService.capture; Enter on a row → `Ui.noteOpenId = id; Ui.notesOpen = true`; Ctrl+E / Shift+Enter → `Ui.noteDraft = text; Ui.notesOpen = true`. Typed text parks in Ui.noteMarginDraft on destruction and returns on open. Midnight refresh like NotesStage.
- [ ] QA copy (focus None) screenshots: empty store, today view, search "ink", a picked day. check-all green. Commit `feat(notes): margin content`.

### Task 4: Ink, silk, finish
**Files:** Modify `modules/notes/NotesMargin.qml` (InkformCanvas sized to the column, ring around the field, word = field text, rowYs/selectedRowIndex from MarginList, tendril to selected or best match; InkformSilk behind at low opacity; save → silk kick); strike animation; README + PRODUCT line (Super+T opens the Margin); spec status → built.
- [ ] Gate all motion on shown && !Theme.reducedMotion; qt-qml-review inline on the changed QML; QA screenshots + fps line; check-all green; commit `feat(notes): margin ink` and `docs(notes): margin`.
