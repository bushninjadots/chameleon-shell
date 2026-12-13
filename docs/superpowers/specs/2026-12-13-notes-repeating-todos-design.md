# Repeating to-dos — design (2026-12-13)

## Why
Reminders now pop up with Done/Snooze. The user asked for to-dos that come back on a schedule, so routine tasks
("take meds @daily 9:00", "standup @weekdays 9:30", "bins @every-tue") don't need retyping.

## Grammar (capture line, side panel, quick capture, full view — everywhere parseCapture is used)
- New @tokens: `@daily`, `@weekdays` (Mon–Fri), `@weekly` (same weekday as the first due day = today), `@monthly`
  (same day of month, clamped to the month's last day), `@every-mon` … `@every-sun`.
- Optional HH:MM after the token, exactly like existing @fri 14:30 → also sets remindAt (a reminder popup each time).
- The existing one-off tokens (@fri, @tomorrow, ISO dates …) keep their meaning unchanged.
- A repeat token makes the item a to-do (kind "todo") even without `[] `.
- First due day: the next matching day starting today; if a clock is given and today's time has passed, the next match
  after today (never fail with "TIME HAS PASSED" for a repeat).
- Only one date token per line; a repeat token plus a one-off date token → the existing failure path with a clear [!] hint.

## Model
- Optional field `repeat`: one of "daily","weekdays","weekly","monthly","mon".."sun"; normalize() keeps only those
  values (else drops it). Old items without it are unchanged. For "weekly" also keep the anchor weekday implicitly via
  `day` (next occurrence = day + 7).
- Pure helper in NotesLogic.js: `nextOccurrence(item, now)` → {day, remindAt} of the next occurrence strictly after
  the current one AND not in the past (missed occurrences are skipped, never stacked).

## Behaviour
- Ticking a repeating to-do done (side panel, full view, reminder toast Done) does NOT mark it done: it advances
  day/remindAt to nextOccurrence, keeps done=false, fired=false. A brief confirmation is fine where the UI already has
  one (e.g. the existing undo/flash); do not add new chrome beyond a small marker.
- Snooze is unchanged (moves only this occurrence's remindAt).
- Deleting the item stops the repeat (existing delete + undo).
- Editing the text in the editor keeps `repeat` unless the user changes the @token (if parse paths re-run).
- The list rows show a small marker after the existing tag/date text: "↻ DAILY" / "↻ WEEKDAYS" / "↻ WEEKLY" /
  "↻ MONTHLY" / "↻ TUE", using existing tag/label styling (Theme tokens, Theme.textSecondary, no new colours,
  no literal font sizes).

## Constraints
- Repo rules in CLAUDE.md / ARCHITECTURE.md: no hex colours outside Theme, no literal font sizes, durations via
  Theme.animMs(). Files stay ≤ 350 lines (checks enforce this for NotesSide; keep NotesService.qml from growing past
  its current size if possible — put logic in NotesLogic.js).
- Pure logic goes in services/notes/NotesLogic.js with tests in tools/notes-check.mjs (or notes-service-check.mjs);
  every `node tools/notes*-check.mjs` and `bash tools/check-all.sh` must pass.
- Never touch Bento files, bar files, overview, customizer, or launcher. Never edit state/*.json or
  ~/.local/state/chameleon. Do not run tools/smoke.sh. Do not run qs against the live session.

## Non-goals
Custom intervals (every 3 days), end dates, a repeat picker UI, calendar sync.
