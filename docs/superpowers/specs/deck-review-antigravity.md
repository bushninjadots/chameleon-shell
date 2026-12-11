# Inkform Deck review (Antigravity, 2026-12-10)

Read the four renders and the code (CommandDeck, DeckList, DeckHeader, DeckInk). Nothing was edited and the live deck was not opened. Ranked, highest first.

## 1. Rows 0–7 invisible in review-2-query.png, and the tab plate is on the wrong tab
Screenshot: KEYS content with a blank gap above "Network and Bluetooth", and the plate sits on TOOLS while the prompt says "Search keybinds…".
- Likely a harness artifact. The cascade sets `row.opacity = 0` and an `OpacityAnimator` brings it back (DeckList.qml:106-111). Animators and `Behavior on x` (DeckHeader.qml:37) don't advance in an offscreen capture. The blank rows are exactly the first 8, which fits.
- It is still a real fragility: a row left at opacity 0 stays invisible if the animator never completes. Add `onStopped: row.opacity = 1` to `cascadeIn` (DeckList.qml:108) and reset `row.opacity = 1` in `ListView.onReused`.
- Re-render at about 400ms after the tab change, or force `Theme.reducedMotion`, before judging layout from these PNGs.

## 2. Keyboard scroll hides the group header
`DeckList.qml:37` uses `positionViewAtIndex(currentIndex, ListView.Contain)`. Moving up onto the first row of a group puts that row flush with the viewport top and clips its 30px section header. Fix: after Contain, if the row is a group start (`anchorsList` contains its index), set `contentY = Math.max(0, contentY - 30)`. Home and PgUp (`jumpGroup`) also land on group starts.

## 3. Inspector is half empty and has no primary action
- review-1: below the anatomy list, about 200px is blank. review-2 (KEYS): only the title and one cap row, with a huge void.
- Bottom action buttons (review-1) are all identical 1px outlined boxes. Make Run · Enter the primary button (`Theme.signal` fill, `Theme.base` text) and the others ghost buttons with a hover fill.
- On KEYS rows hide Run and Background (Enter does nothing there) rather than only showing Copy and Pin. That also frees space.
- Fill the void with something useful: for keys, the raw Hyprland `bind =` line and the dispatcher, plus a "same key family" mini-list. For tools, the `tldr` or `--help` first 6 lines, or "last run" from frecency.
- The inspector's "SUPER + CTRL + ALT + L" is one box with `+` separators, while the list uses separate caps. Reuse the list cap style so both match.

## 4. Selection plate draws two selection marks
`DeckList.qml:24-29`: 12% tint plus a 1px signal border, plus a 2px signal bar at x:34. Together with the +2px text nudge and the inverted caps, that is five cues, and the bar fights the rounded left border. Either drop the left border (keep tint, bar and an outline only on top, right and bottom) or drop the bar. I'd drop the bar: the border plus inverted keycaps already read clearly in review-1.

## 5. Offsets are not on one grid
Plate x:34, list dot x:46, text x:60, group header text x:44, hairline after the count, and the stage pad 18. Pick one gutter: plate x 30, dot 42, text 56, header text 42, and make the header count baseline match. The header label at y:12 and the hairline at y:19 are hand-tuned. Anchor the hairline to the label's `verticalCenter` instead.

## 6. No-match state is weak
- review-3/4: a one-line grey sentence at the top of an empty 480px column, and the orb shows the arbitrary tab letter ("L", "K") because `match.primary = Ui.deckTab` (DeckInk.qml:21). Use a dedicated "empty" primary (a `∅`/`?` glyph, or a dimmed orb) when `deckWin.rows.length === 0 && query`.
- Centre the message in the list, with the query echoed ("Nothing for "zzzz"") and one next step, such as "Esc clears · Tab searches all tabs" (the current text is fine but could carry the query).
- The inspector shows the generic COMMAND DECK help here. Good. It could also list the 3 closest tabs' counts for the query ("KEYS 0 · TOOLS 0 · COMMANDS 0").

## 7. Footer hints are static
`CommandDeck.qml:194`: 10 hints in one string at sizeXs, elided on narrow screens. It lists Enter run and Shift+Enter background even on a KEYS row, where they do nothing. It omits Alt+1..3 and Home/End. Make it context-aware (KEYS: ↑↓ · Alt+Y copy · Alt+P pin · Esc; TOOLS/COMMANDS: the full run set), and render the key part as small caps (reuse the cap component) so the footer matches the rows.

## 8. Matching and detail polish
- Match highlight only covers the name. Tools frequently match on the blurb (e.g. "reflog" for "lost commits"). Highlight blurb matches too, using the same `marked()` with a dim ink, or add a small "· blurb" tag when the name doesn't match.
- `DeckService.isPinned(row.it.id)` is called per delegate (DeckList.qml:150). Verify it re-evaluates when `togglePin` fires (the binding depends on a property read inside the function). If it doesn't, the PIN tag will lag until the row is recreated.
- The CAPTURE cap shows an empty dark thumbnail box with no placeholder glyph. Use a dashed outline plus a small camera glyph or "NO CAPTURE".
- UPD "up to date" could carry the last-checked time ("checked 12:03") so RECHECK has feedback.

## 9. Motion (low priority, you already weighed these)
- Close animation: the unload is instant, so open is animated and close is a cut. A 90ms fade is cheap: `active: Ui.deckOpen || closing`, run a 90ms opacity fade, then clear the flag. Do it only if the shell's other overlays (launcher, overview) fade out too, so they stay consistent.
- The selection plate slides while the ink tendril snaps (the tendril follows `selY`, which jumps when `currentItem` changes). Where the highlight animates 120ms and the tendril lands instantly, the two can look out of sync. Bind the tendril target to `highlightItem.y + height/2` (the animated plate) instead of `currentItem.y`, so both move together.

## What already works well
- The centred stage, the key caps, the count in the group headers and the always-docked inspector read far better than the old blade (review-1).
- Matched letters in prismPrimary keep Theme.signal for selection only, which is correct.
- Prompt and caret behaviour, Esc clears-then-closes, and the Alt-letter scheme are sound.

---

# Round 2 (v2 renders, grabbed 900ms after each state)

Verified from the renders: one selection mark, the 30/42/56 grid, the filled Run button, the "?" orb, the centred "NOTHING FOR "zzzz"", the context footer (KEYS drops run hints), "ALSO IN APPS/SYSTEM", and the CAPTURE "NONE" placeholder. Header stays visible when stepping up (v2-3b). All good. Ranked remaining issues:

## 1. Help text is cut mid-line and shows raw markdown (v2-2, DeckInspector.qml ~250-260)
The tldr block ends in half a line ("- Clone a remote Git repository from the internet:") directly above the action bar, and it renders raw tldr markup (`# git`, `> `, backticks, `- `).
- Strip the markup before display: drop `# title`, turn `> ` into plain text, `- desc:` into a muted line, and `` `cmd` `` into a command line in `Theme.text`.
- Clip at a line boundary: set the container height to `floor(h / lineHeight) * lineHeight`, or add a 16px bottom fade (a gradient from transparent to the inspector fill) so the cut never looks accidental.
- `maximumLineCount: 40` plus an inner scroller is fine, but nothing shows it scrolls. Wheel scroll with a fade is enough.

## 2. Action row wraps to two lines (v2-1, v2-2)
"Help · Alt+/" drops to a second row, so the bar's height changes with the label set (KEYS has 2 buttons, TOOLS 5). Options: shorten labels to "Run ⏎", "BG ⇧⏎", "Copy ⌥Y", "Pin ⌥P", "Help ⌥/" (with the glyph in a dim colour), or use `Flow` with the bar anchored to the bottom and a fixed height of 2 rows reserved so the help area doesn't jump. Shortening is cleaner and fits one row.

## 3. Long titles wrap badly (v2-3b)
"Lofi mode (focus, warm light, lofi radio\n, rain)": a comma orphaned on line 2 because `wrapMode: Text.WrapAnywhere` (DeckInspector.qml:67). Use `Text.Wrap` (word-boundary, falling back to anywhere) for names with spaces and keep WrapAnywhere only for paths/commands. Also drop the title to `Theme.sizeLg` when it exceeds ~28 characters, or cap at 2 lines with elide.
The command path in v2-1 also breaks mid-word ("tools/s | creenshot.sh"). With `WrapAnywhere` that's expected, but prefer breaking after `/`: insert `\u200b` after `/` before display.

## 4. ALSO IN list: no overflow cue, no hover, no keyboard path (v2-3b)
- The SYSTEM group has more siblings than fit (the list stops at "Audio mixer", right above the buttons) with no "+N more". Add a final muted row "+4 more · ↓ in the list", or make the area a scroller with a fade.
- Rows are clickable (TapHandler, `Accessible.Button`) but show no hover fill or pointer. Add a `HoverHandler` with a `Theme.surface` fill and `cursorShape: Qt.PointingHandCursor`.
- Sort so the nearest siblings (same modifier set, or the next/previous in the list) come first, so clicking is predictable.

## 5. Selected row hugs the list edge (v2-3, v2-3b)
`ListView.Contain` pins the selection flush to the bottom or top, so while holding ↓ the plate sits on the footer hairline (v2-3: bottom edge at ~680 vs the hairline at 690) and you never see what comes next. Add scroll padding: after Contain, if the selected row is within 2 rows of an edge, scroll so it keeps ~2 rows of look-ahead (`contentY` adjust, bounded). In v2-3b the same applies upward, with the header already handled.

## 6. Tendril is long and straight (v2-3, v2-3b)
With a selection at the bottom of a long list the tendril becomes a 550px vertical line down the gutter. It reads OK (a nice "cable"), but at that length it adds noise next to the text column.
- Cap its opacity by distance (fade to ~0.45 beyond 300px), or end it with a short bright head and a dimmer tail.
- This lives in the shared CanvasSearchInk, so treat it as optional and verify the overview isn't affected before changing it.

## 7. Functional checks to run live (I can't open the deck)
- Fast ↓ scroll through 20+ TOOLS rows: confirm `autoHelp` (350ms hold, DeckInspector.qml:23-26) never spawns more than one `tldr`/`--help` process at a time, and that a result for a stale item can't overwrite the current one (`DeckService.helpFor` guards it, but check the Process finishing after a selection change).
- Click an ALSO IN row: confirm `selectedId` changes, the list scrolls to it (Contain) and the orb re-forms.
- Enter on a KEYS row: expected no-op, with the footer already hiding Run. Make sure it doesn't set a `message` or close the deck.
- Query then Tab: with no placeholders, Tab does nothing (cycleTab only runs on an empty prompt), yet the footer says "Tab or Alt+1..3 tabs" even with a query. Either make the footer say "Alt+1..3 tabs" while a query is typed, or let Tab leave the query.
- Reduced motion: set `Theme.reducedMotion` and confirm the cascade rows, the inspector crossfade and the stage-open all end at opacity 1 and scale 1 (they all start from 0 behind a `reducedMotion ? 1 : 0` binding, so check the animators don't still run).
- Narrow screen (<900px stage width): the stacked layout puts the inspector under the list with half the height each. The wrapped action row (item 2) will eat much of it, so check it after shortening the labels.

## 8. Small polish
- UPD shows "checking…" statically (v2-1). Pulse it (opacity 0.5↔1 at 1Hz, only while checking and not reduced-motion) so it reads as in progress.
- No-match inspector (v2-4) still has a mostly empty panel under the help paragraph. Show per-tab counts for the query ("KEYS 0 · TOOLS 0 · COMMANDS 0") and the three most recent items, so you can still launch something.
- The orb shows "?" for no match: good. Consider a small "ink splash" burst on the first no-match to confirm the state change (one-shot, skip under reduced motion).

## Verdict
The deck now reads as one coherent Inkform surface. Items 1–3 are the only visible rough edges; 4–5 are interaction polish; 6–8 are optional.

---

# Round 3 ideas (Antigravity)

Built so far (my files only): `DeckKeyMap.qml` (drawn keyboard), and in `CanvasSearchInk.qml` + `DeckInk.qml` a tendril that fades with length and glides to the new row, a one-shot no-match splash, and `burst("prism")` for a run pulse. All ink extras are gated behind new properties (`tendrilFade`, `noMatch`) that only the deck sets, so the overview renders as before.

Ideas below that touch files outside mine are marked **ASK**.

1. **Chord listen mode (ASK: DeckHeader).** Alt+L turns the prompt into a "press a combo" field: the next chord pressed is not typed, the deck jumps to the matching layer and key (or shows "FREE"). Answers "what is bound to Super+Shift+G?" without reading the list. Needs a key handler in DeckHeader plus `deckWin.keyMap = true`; the map already follows `selected`, so only the hook is missing.
2. **Free-key finder (mine, no ASK).** A "FREE" toggle chip on the key map that inverts the highlight: free keys light up and bound keys dim, so choosing a new bind takes one glance. Small, I can add it next.
3. **Collision view (ASK: DeckService).** Items sharing a combo (two actions on the same key) get a small `!` on the cap and a list in the inspector. `layers` already keeps only the first item per key, so DeckService would need to expose duplicates.
4. **Usage heat on the map (ASK: DeckService).** Tint caps by how often each bind runs (frecency data exists for TOOLS/COMMANDS; keys would need Hyprland event counts). Likely too much for the value; park it.
5. **Layer cycling from the prompt (ASK: DeckHeader).** `Alt+[` / `Alt+]` call `keyMapLoader.item.cycleLayer(∓1)` (already implemented in `DeckKeyMap`), so the layer can change without reaching for the mouse. Two lines in DeckHeader's key handler.
6. **Confirm ring for risky commands (ASK: DeckList / DeckService).** Rows tagged destructive (`rm`, `pacman -R`, `reboot`) turn the orb into a hold-to-run ring: Enter starts a 600ms ring fill, release cancels. Uses `burst("prism")` on completion. Nice, but only worth it if the deck gets many such rows.
7. **Orb listens while typing (mine).** The ring tightens a few pixels on each keystroke and relaxes after 200ms, so the orb feels responsive. Pure ink change inside the gated block. I can add it if you want it.
8. **Pulse on run (ASK: CommandDeck).** The deck closes on run, so a pulse would need a 120ms delay before the unload. Skip unless close gets a fade, which you decided against.

Suggested order: 2 and 7 (mine, cheap), then 5 (two lines for you), then 1.
