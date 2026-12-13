# Notes Side Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development. Steps use checkbox (`- [ ]`) syntax.

**Goal:** Replace the Notes Margin with a readable notes panel that grows out of the focused window's side (scratchpad + to-dos).
**Architecture:** pure placement + to-do helpers in NotesLogic.js (node-tested); NotesService gains the scratchpad file; a layer window
that tracks the focused window's rect and draws the ink crawl + panel; content = scratch TextArea + to-do list.
**Tech Stack:** Quickshell (Qt 6 QML), node checks.
**Spec:** docs/superpowers/specs/2026-12-13-notes-side-design.md

## Global Constraints
- READABLE FIRST: opaque panel (Theme.surface/elevated, no alpha below 0.97), Theme.text for content, body text ≥ Theme.sizeMd; nothing see-through.
- CLAUDE.md / ARCHITECTURE.md rules: modules ≤350 lines, JS ≤480; shell.qml ≤200 (only the notes() body changes); no hex outside Theme/ThemeState/presets; no literal font sizes; Theme.animMs; signal = focus/selection only; nominal = done; warning only with "[!]"; animate opacity/Translate/scale, never width/height; gate motion on visible && !Theme.reducedMotion.
- Typed text is never lost: scratch saves debounced + on close + on teardown; the to-do field parks in Ui on close.
- QA copies from the worktree only, keyboard focus None, CHAMELEON_STATE_DIR = scratch copy; never open grabbing panels on the live session; offscreen checks kill their quickshell child even on failure.

## Review Focus
- Focused window near the right screen edge → panel goes left; a maximised window → panel overlaps inside its right edge; never under the bar or off-screen.
- Notes file unreadable (NotesService corrupt guard) → the scratch file still works and to-do adds are refused with the existing [!] message.
- Closing mid-typing, or the shell reloading → scratch text is on disk.
- The focused window moves or closes while open.
- Two screens: the panel appears on the focused window's screen.

---

### Task 1: Placement, to-do helpers, scratchpad storage
**Files:** NotesLogic.js; services/NotesService.qml; tools/notes-check.mjs; tools/notes-service-check.mjs.
**Produces:** `sidePlacement(win, screen, opts) -> {x, y, w, h, side: "right"|"left"|"inside"}` (win {x,y,w,h} or null, screen {x,y,w,h, top} where top = free area start below the bar, opts {w: 340, gap: 8, minH: 320}); `todoRows(items, now) -> {open: [...newest first], doneToday: [...]}`; NotesService: `padText` (readonly-ish property), `setPad(text)` (debounced write ~600 ms to notes-pad.txt in stateDir), `flushPad()`, loads on start, watches the file.
- [ ] Tests first for each (placement: right, left, inside, null window, clamp to screen/bar, min height; todoRows; pad save/load/flush via the service harness). FAIL → implement → PASS. Commit.

### Task 2: Side window, ink crawl, routing; Margin removed
**Files:** Create modules/notes/NotesSideWindow.qml (+ an ink edge component if needed); Modify NotesHost.qml, services/Ui.qml (notesSideOpen, toggleNotesSide with grab-reopen guard, noteSideTodoDraft; in exclusiveOverlays), shell.qml notes() body (full view open → close it; else toggle side), modules/bar/NotesModule.qml right click, services/Hypr.qml blur regex (notes(-capture|-side)?); delete NotesMarginWindow.qml, NotesMargin.qml, MarginList.qml, MarginWeek.qml, the margin checks, margin-only Ui members and NotesLogic helpers (marginRows/weekDays/marginHeader) if unused.
- [ ] Window on the focused window's screen; tracks the focused window rect (Hyprland data the repo already uses — see modules/WindowFocusOverlay.qml); placement via sidePlacement; input only on the panel, click outside closes; ink line crawls down the edge then the panel unfolds (reverse on close); reduced motion → fade. Offscreen check: placement wiring, one overlay at a time, open/close. Commit.

### Task 3: Scratch + to-do content, keys, finish
**Files:** Create modules/notes/NotesSide.qml (+ SideTodoList.qml if needed); docs (README/PRODUCT; margin spec "superseded").
- [ ] Scratch TextArea bound to NotesService.padText/setPad; to-do field + list (todoRows), tick = ink strike → done row, Delete, Up/Down, Tab switching, Esc, Ctrl+E; header "NOTES · SUN 13 DEC" (English). Real-key offscreen check (type into scratch, close, reopen → text there and on disk; add/tick/delete to-do; Esc never loses text). qt-qml-review inline. QA screenshots on the real compositor via a QA copy (keyFocus None) beside a real window, + fps during open. Commit.
