# Notes Margin — design

Status: superseded by Notes Side (docs/superpowers/specs/2026-12-13-notes-side-design.md); the Margin was removed 2026-12-13. Was: approved ("ok go", 2026-12-12); built 2026-12-12 (modules/notes/NotesMargin*.qml, MarginList, MarginWeek; NotesLogic searchItems/marginRows/weekDays)

## Intent
The full-screen Inkform Notes view is too heavy for the everyday "what's on today / jot this" moment, and quick
capture is too small to show anything. The user wants a smaller, quicker view that is still useful, keeps the Inkform
look (ink ring, tendril, ink bursts, silk) and is its own shape — not the full view shrunk. They picked the
**Margin** (a slim notebook-margin column at the screen edge) fused with the Inkform search effects.

## Goals
- Super+T opens the Margin (replaces the full view as the default). The full view stays one key away.
- Glance: today's date, a week of ink dots, today's to-dos, recent scratch lines — in one look.
- The field is also a search: typing narrows the list; the ink ring forms the typed word and its tendril points at the
  best match, like the launcher.
- Jot: Enter in the field saves a line (Tab arms a to-do, `@fri 14:30` dates it — the existing grammar).
- The rest of the screen stays visible.

## Non-goals
- No new store, no new grammar (NotesService / NotesLogic as they are).
- No editor in the Margin: opening an item expands to the full view with that item open.
- No day ribbon in the Margin (the week dots are its small cousin).

## Anti-goals
- A launcher clone squeezed into a column.
- Enter that sometimes saves and sometimes opens depending on what matched (typing a line that resembles an old note
  must never open it instead of saving).
- Motion that keeps running when the Margin is closed, or under reduced motion.

## Approaches (picked: B fused with Inkform search)
- A · Ink drop: a round pad under the module, to-dos as tendrils off a date ring. Glanceable but holds few items.
- **B · Margin**: a slim column at the right edge. Most useful while staying small. **Picked**, with the launcher's ink.
- C · Ink thread: a band under the bar, to-dos as beads on a timeline. Smallest, least readable.
- Key decision: Super+T **replaces** (Margin by default, a key expands to the full view) — my pick, user said go.

## Design
**Window.** A layer-shell panel on the focused screen's right edge, under the bar (top margin = bar reserve), down to
a bottom margin; width ≈ min(420, 24% of the screen). Namespace `chameleon-notes-margin` (blurred like the others),
overlay layer, exclusive keyboard, a focus grab that closes it on an outside click. Slides in from the right
(Translate, `Theme.animMs`), ink and silk fade in with it. `Ui.notesMarginOpen`, in the exclusive-overlay set.

**Column, top to bottom.**
1. Date in large display type ("SAT 12") and "DECEMBER · N OPEN".
2. Week: 7 day cells from today, an ink dot on days with items (NotesService.days). Click a day → the list shows that
   day (notes.json items on it + time.json lines); click again / Esc → back to today.
3. List.
   - Empty field: open to-dos (overdue and today first, then undated), then the last few scratch lines faint below,
     done items struck through with an ink stroke (drawn across, scale on X, `Theme.animMs`).
   - Field with text: search results over all items (text and body, case-insensitive; prefix > word start > contains;
     pinned first; done items last).
4. Field at the bottom, the ink ring forming the typed word around it (InkformCanvas reused), tendril to the selected
   or best-matching row; faint InkformSilk behind the column; a one-line hint/status under the field.

**Keys.** Field focused on open. Enter in the field **always saves** (capture). Down / Ctrl+J into the list; in the
list Enter opens the item in the full view, Space ticks, P pins, Delete removes, Up on the first row / Esc back to the
field. Tab arms to-do (field with text). Esc: non-empty field clears (undoable), empty closes. Ctrl+E (or Shift+Enter)
expands to the full view, carrying the typed text as its draft.

**Routing.** IPC `notes()` (Super+T) toggles the Margin. The full view opens from the Margin (Ctrl+E / Enter on a
row) and from the bar module's middle click. Bar module: left = quick capture (unchanged), right = Margin.

**Reuse.** NotesService, NotesLogic.parseCapture, InkformCanvas, InkformSilk, the full view (NotesWindow) with a new
`Ui.noteOpenId` so it opens with an item in its editor.

## Left to the builder
Exact sizes, the number of scratch lines shown, the ink ring's placement within the column, the strike stroke's look.
