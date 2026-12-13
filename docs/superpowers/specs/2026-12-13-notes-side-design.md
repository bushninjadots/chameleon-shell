# Notes Side — design

Status: built 2026-12-13 (modules/notes/NotesSideWindow.qml, NotesSideFrame.qml, NotesSide.qml, SideTodoList.qml; NotesLogic sidePlacement/todoRows; NotesService padText/notes-pad.txt). Approved ("follow yes go", 2026-12-13). Replaces the Notes Margin (user: "looks horrible") and the Ink Sheet (user: "very difficult to see, i hate it" — both the look and the idea).

## Intent
Press Super+T on whatever window is focused: ink crawls down that window's side and a slim notes panel grows out of that edge,
attached to the window, unobtrusive. It holds a persistent scratchpad and a to-do list. The same notes follow you to every
window (not per-window). Press again (or Esc) and it withdraws into the edge.

## Lessons from the rejected designs (binding)
- READABLE FIRST: solid opaque panel (Theme.surface / elevated), full-contrast text (Theme.text), Theme.sizeMd/Lg body text,
  muted only for secondary info. No see-through panel, no text over wallpaper, no fades into the desktop.
- Plain, familiar structure: a text area and a checklist. No canvases, rulers, scattered notes, particle text.
- Ink is MOTION only: the crawl along the window edge on open/close, and a short ink strike on ticking a to-do.

## Goals
- Super+T toggles. Placement: against the focused window's right edge, outside it, top-aligned with the window, height = window
  height clamped to [320, screen free height]; width 340. If there's no room on the right, the left side; if no room either
  side, inside the window's right edge (overlapping it). No focused window → right edge of the focused screen, vertically centred.
  Always on the focused window's screen; never under the bar.
- The panel follows the focused window's geometry while open (it moves/resizes with it). If the window closes, the panel stays
  where it was.
- Open: an ink line crawls down the chosen edge (top → bottom, ~300 ms), then the panel unfolds sideways from that line.
  Close: reverse. Reduced motion: plain fade.
- SCRATCH (top ~45%): one multi-line plain-text area, always there, saved automatically (debounced) and on close/teardown.
  Stored in its own file notes-pad.txt in the notes state dir, owned by NotesService.
- TO-DO (bottom): open to-dos (existing notes.json to-do items), newest first; an "add a to-do" line at the top: Enter adds
  ("@fri 14:30" dates it, shown small and muted). Click or Space ticks: ink strike, then it moves into a collapsed "N done" row
  (done today) — expandable. Delete removes the selected one. Up/Down select.
- Keys: typing goes straight into whichever part has focus (scratch on open); Tab / Shift+Tab switch scratch ↔ to-do field;
  Esc closes (never loses text); Ctrl+E opens the full notes view. Clicking outside closes.
- Header: tiny, "NOTES" + today's date (English), nothing else.

## Non-goals
Per-window notes, search, note titles/bodies editing (full view does that), markdown, multiple scratchpads.

## Anti-goals
Translucent or low-contrast anything; covering the window's content when there is room beside it; losing typed text; idle cost when closed.

## Constraints
Repo rules (CLAUDE.md/ARCHITECTURE.md): modules ≤350 lines, JS ≤480, shell.qml ≤200 (only notes() body may change);
tokens only; Theme.animMs; signal = focus/selection, nominal = done; motion gated on shown && !Theme.reducedMotion;
animate opacity/Translate/scale only. QA copies only, scratch CHAMELEON_STATE_DIR. The Margin is removed.

## Approaches
- Follow you (picked): one scratchpad + to-do list beside whichever window is focused.
- Per-window/app notes: rejected by the user.
- Serpantinum-style edge panel: the solid, plain list is taken as the readability model; attachment to the window is ours.

## Left to the builder
Exact ink crawl drawing (Shape/ShaderEffect/Rectangle), debounce timing, done-row details, colours within tokens.
