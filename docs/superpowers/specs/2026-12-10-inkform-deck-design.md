# Inkform Command Deck — design

Date: 2026-12-10. Asked for: "redesign the deck (Super+H, Super+Shift+T: keys, tools, commands) to look and function way
better", with Inkform's motion and particles. The user handed over the how ("sure do it"); every call below is mine.

## Why
The deck is a 260px left blade: rows are 24px, names elide, key combos are squeezed into a tag, the inspector pops out
beside it, and updates/capture hide behind disclosures. It reads as a debug list, not part of the Inkform family
(launcher, overview search, music) the rest of the shell now uses.

## Goals
- One centred Inkform stage (about 1180 x 720, smaller screens shrink it) instead of the edge blade.
- Readable: 34px rows, full names, key combos drawn as key caps on the row, matched letters highlighted.
- Living ink: the Inkform orb beside a large prompt, typed letters burst into ink strokes, a tendril runs from the orb
  to the selected row, the orb re-forms into the selected item (its icon or first letter) on every move and tab switch.
- Inspector always docked on the right (no layout jump); updates and capture always visible under it.
- Tabs show their counts. Everything the keyboard did keeps working (Tab, Alt+1..3, Ctrl+J/K, PgUp/PgDn groups,
  Enter / Shift+Enter, Right/Tab into placeholders, Alt+Y copy, Alt+P pin, ? help, Esc clears then closes).

## Non-goals / anti-goals
- No change to the data side: deck-scan.py, DeckRank.js, DeckService.qml stay as they are.
- Ink never delays typing or selection; it is decoration behind the list.
- No idle cost: the deck stays Loader-gated (nothing exists while closed); ink runs only while open and stops under
  reduced motion (static orb, no bursts).

## Approaches considered
1. **Reuse CanvasSearchInk (chosen).** The overview's compact Inkform orb already does orb + letter bursts + a tendril
   to a selected row, driven by plain properties (query, activeMatch, selectedRowY). The deck feeds it, nothing copied.
2. Reuse the full launcher InkformCanvas (1450 particles, big ring): heavier, and its layout assumptions (ring left,
   rows right, icon morph) fight a three-part deck.
3. Write a deck-only ink canvas: a third copy of the same engine to maintain.

## Layout
```
┌ INKFORM // DECK ─────────────────────────── KEYS 63 · TOOLS 155 · COMMANDS 110 ┐
│ (orb)  > query typed large…                                               328 │
├──────────────────────────────────────────┬─────────────────────────────────────┤
│ PINNED                                   │ GROUP                               │
│ ● git status                    CMD      │ name (large)                        │
│~~● yazi                         TUI  ◄── │ blurb · how it runs                 │
│ KEYS // WINDOWS                          │ $ command <chip>                    │
│   Close window          [SUPER] [Q]      │ anatomy / help                      │
│ …                                        │ [Run · Enter] [Copy · Alt+Y] …      │
│                                          ├─────────────────────────────────────┤
│                                          │ UPD   12 pending · 3 AUR   UPGRADE  │
│                                          │ CAPTURE [thumb] [SHOT] [REC] [LENS] │
├──────────────────────────────────────────┴─────────────────────────────────────┤
│ ↑↓ move · Tab tabs · Enter run · Shift+Enter background · Alt+P pin · ? help · Esc │
└────────────────────────────────────────────────────────────────────────────────┘
```
The tendril leaves the orb, runs down the left gutter and lands on the selected row.

## Files
- `modules/deck/CommandDeck.qml`: window, state, centred stage, scrim (rewritten layout; state/functions kept).
- `modules/deck/DeckHeader.qml` (new, replaces DeckSearch): micro header, tabs with counts, display prompt, all keys.
- `modules/deck/DeckInk.qml` (new): feeds CanvasSearchInk from the deck window.
- `modules/deck/DeckList.qml`: 34px rows, key caps, highlighted matches.
- `modules/deck/DeckInspector.qml`: width from the stage, transparent fill, empty state.
- `modules/deck/DeckUpdCap.qml`, `DeckCaptureCap.qml`: unchanged, now always shown.
- Removed: DeckBlade.qml, DeckRuler.qml, DeckSearch.qml.

## Left to the builder
Exact spacing, fonts within Theme tokens, and the small-screen fallback (stacked inspector under the list below
~900px wide).
