# Notes Side: window tags, notes section, stronger ink, window-clipped capture — design

Status: approved 2026-12-13 (user: "yes" to the four-part proposal). Builds on the live Notes Side + Inkform motion
(docs/superpowers/specs/2026-12-13-notes-side-design.md, …-notes-side-ink-design.md).

## Why
The user likes the ink side panel and wants: more visible particles; regular notes reachable from the side panel, not
only from the full view; notes and to-dos that remember which window they were taken on; and the Super+Shift+T quick
capture "improved and clipped to the window" like the side panel.

## Goals
1. **Stronger ink.** About twice the grains per effect, grains a bit bigger (≈1.6–3 px) and darker (alpha ≈0.7–1.0).
   Every grain still dies within 0.5 s at any speed preset; the per-panel cap stays 300; typing sheds ≤12 grains/key.
2. **Notes in the side panel.** Under the scratchpad, the lower area switches between TO-DO and NOTES (a two-label
   switch row: "TO-DO · n   NOTES · n"; click a label or Ctrl+Tab). NOTES mode: a "+ New note · Enter" field (Enter
   creates a kind "note" whose title is the typed text) and the latest notes (title + first body line, newest first).
   Clicking a note (or Enter on a selected one) opens it inside the panel: title field + body editor, autosaved
   (600 ms debounce, flushed on close/back); Esc or "‹ back" returns to the list. Ctrl+E still opens the full view.
   **Deleting notes** (user, 2026-12-13): Delete on a selected note row, or a "delete" action in the open note's
   header, removes it at once; an undo line "NOTE DELETED · CTRL+Z UNDO" stays ~5 s (Ctrl+Z or clicking it restores
   the note with its id, text, body, src and timestamps). No confirm dialog. To-dos keep their existing Delete key.
3. **Window tags.** A note or to-do created from the side panel or quick capture stores `src` = { app, title, addr }
   of the window the panel/capture is attached to (Hyprland class, window title, address). Rows show a faint tag
   "app · short title" (Theme.sizeSm, muted — sizeXs read too small) under the text. Clicking the tag focuses that window if it still exists
   (by address; else nothing happens and the tag stays a label). With the panel beside a window, that window's items
   come first (same address first, then same app + title), the rest keep their order. The scratchpad has no tag.
   Items without `src` (all existing ones) show no tag. Tags stay local in notes.json.
4. **Window-clipped quick capture (Super+Shift+T).** It opens beside the focused window with the same ink line crawl and
   unfold as the side panel, as a compact one-line box (≈340 px wide) at the window's top edge on its free side (same
   right/left/inside rule and screen-edge fallback as the side panel), and follows the window while open. Header:
   "CAPTURE → app · short title" (or "CAPTURE" with no window). On a successful Enter, the typed glyphs fly into the ink
   line as grains, the answer ("SAVED · TODO" etc.) holds ~600 ms, then the box folds back into the line. Tab (to-do),
   "@fri 14:30" dating, Shift+Enter (to the full view), Esc, click-outside close and the parked draft all keep working.
   The bar module's capture opens the same window-clipped box.

## Non-goals
Per-window scratchpads; syncing tags anywhere; editing tags; tags on scratch lines or day notes; markdown in notes.

## Anti-goals
Text that is hard to read (the user rejected two earlier designs for this): panels opaque, settled text always real
Text/TextEdit, particles never over text > ~500 ms. Anything that changes the live compositor from QA copies.

## Constraints
Tokens only (no hex, no literal font sizes); Theme.animMs for durations; motion gated on visible && !reducedMotion;
animate opacity/Translate/scale only; modules ≤350 lines, JS ≤480; zero cost when closed; typed text never lost;
notes.json stays readable by the current shell (new field is additive, ignored when absent).

## Approaches
- *Chosen:* extend the existing Notes Side frame (tracking, crawl, ink) so the quick capture reuses it with a compact
  height, and add `src` to the item model. One tracking/placement code path for both surfaces.
- Keep the capture as its own window with its own placement: duplicates tracking and ink; drift between the two.
- Per-window note stores: rejected earlier (user chose notes that follow you).

## Left to the builder
Exact title shortening (strip trailing " — App" / " - App" suffixes, ≤28 chars with "…"); how the note editor lays
out inside the panel; key details beyond those named here.
