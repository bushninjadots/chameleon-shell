# Notes window tags, side notes, stronger ink, clipped capture — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development. Steps use checkbox (`- [ ]`) syntax.

**Goal:** Stronger ink, a NOTES mode in the side panel, window tags on notes/to-dos, and a window-clipped quick capture.
**Architecture:** additive `src` field + pure helpers in NotesLogic (node-tested); NotesSideFrame gains a compact mode
and exposes the tracked window, reused by a rewritten quick capture; new SideNoteList/SideNoteEditor components.
**Tech Stack:** Quickshell (Qt 6 QML), node checks, offscreen QML checks.
**Spec:** docs/superpowers/specs/2026-12-13-notes-window-tags-design.md

## Global Constraints
- READABLE FIRST: panels opaque; settled text is real Text/TextEdit; particles never cover readable text > ~500 ms.
- Every grain dies within 0.5 s at any speed preset; per-panel cap 300; typing ≤12 grains per key.
- Zero cost at rest/closed: particle FrameAnimation runs only while grains are alive.
- Gate motion on shown && !Theme.reducedMotion; Theme.animMs for durations; animate opacity/Translate/scale only.
- Tokens only; Theme.signal only for caret/nib/selection; modules ≤350 lines, JS ≤480.
- Typed text never lost (pad, fields, capture draft, note editor flushed on close).
- notes.json: `src` is additive and optional; items without it load and save unchanged.
- QA copies: CHAMELEON_STATE_DIR scratch copy, keyFocus None, hyprctl wrapper on PATH dropping eval/keyword/reload/dispatch
  etc., Hypr runtime file pointed at scratch, and focus-window actions stubbed — the live compositor must not change.
  Kill only your own processes by PID.

## Review Focus
- The tracked window closes while the capture or panel is open → falls back to the screen's right edge; the tag saved
  is the window at open time; a tag click on a gone window does nothing.
- Very long window titles / empty class / titles with emoji → tag stays one short line.
- Super+Shift+T pressed twice fast, or while the side panel is open → one capture, no stuck grains, draft kept.
- Note editor open when the panel closes (Esc, click outside, Super+T) → edits saved.
- Old notes.json without src and a notes.json written by this branch read by the old code path (normalize) → no loss.

---

### Task 1: Model + stronger ink
**Files:** Modify services/notes/NotesLogic.js (normalize/applyPatch keep `src` {app ≤64, title ≤200, addr} or null;
`cleanSrc(win)` from a Hypr client → src|null; `srcLabel(src)` → "app · short title" (title suffix " — App"/" - App"
stripped, ≤28 chars + "…", app lower-case; "" for null); `windowFirst(items, win)` stable: same addr, then same
app+title, then the rest). services/NotesService.qml (`add(kind, text, day, remindAt, src)`, `capture(text, mode, src)`
pass src through; `focusSrc(src)` → bool: focuses the window by address if it is in Hypr.clients, using the shell's
existing dispatch path, returns false otherwise). modules/notes/SideInkLogic.js (+ its callers): grains ≈2× per effect,
size 1.6–3.0, alpha 0.7–1.0, lives unchanged ≤0.5 s, typing ≤12/key. Tests: tools/notes-check.mjs,
tools/notes-side-ink-check.mjs, tools/notes-service-check (whatever exists) extended.
- [ ] RED tests for cleanSrc/srcLabel/windowFirst/normalize round-trip/applyPatch keeps src; ink counts/size/alpha/life.
- [ ] Implement; GREEN; check-all; commit.

### Task 2: Side panel — tags, window-first order, NOTES mode
**Files:** Modify modules/notes/NotesSideFrame.qml (expose `targetWin`: the tracked Hypr client at open, {address,
class, title} or null), modules/notes/NotesSide.qml (switch row "TO-DO · n   NOTES · n", Ctrl+Tab; adds pass
`N.cleanSrc(targetWin)`), modules/notes/SideTodoList.qml (tag line, tag click → NotesService.focusSrc, windowFirst
order). Create modules/notes/SideNoteList.qml ("+ New note" field + rows: title, first body line, tag) and
modules/notes/SideNoteEditor.qml (title TextInput + body TextEdit, 600 ms debounced update, flushed on back/close).
Deleting notes: Delete on a selected note row or the editor's "delete" removes it; undo line "NOTE DELETED · CTRL+Z UNDO" ~5 s restores it whole (NotesService.restore(item) or equivalent). Extend tools/notes-side-check.mjs / notes-side-content-check.mjs (offscreen): switch, add note with src, open/edit/back
saves, tag rendering, window-first order, close with editor open saves, delete + undo restores the same item, delete from the editor returns to the list.
- [ ] Offscreen checks RED → implement → GREEN; guarded QA copy screenshots (blur personal text); qt-qml-review inline;
  check-all; commit.

### Task 3: Window-clipped quick capture
**Files:** Modify modules/notes/NotesSideFrame.qml (compact mode: `compactH` > 0 → panel height = compactH placed at the
window's top edge, `NotesLogic.capturePlacement(win, screen, {w:340, h, gap:8})`; header text property), add
capturePlacement to NotesLogic.js (+ node tests). Rewrite modules/notes/NotesCapture.qml to sit in the frame (keep
NotesCapture's behaviour: Tab, @dating, Shift+Enter, Esc, parked draft, [!] faults), save with src, send-off ink
(glyphs fly to the edge line), ~600 ms answer hold, then fold. Whatever hosts the capture window (NotesHost / shell)
adjusts only as needed. Extend/create an offscreen capture check.
- [ ] RED → implement → GREEN; guarded QA copy: screenshots of open, typing, saved send-off, no-window fallback; fps;
  qt-qml-review inline; check-all; commit.
