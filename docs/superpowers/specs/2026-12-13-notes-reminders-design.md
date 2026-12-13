# Notes: actionable reminders, instant capture, follow-ups — design

Status: approved 2026-12-13 (user: "ok go" to items 1+2 of the improvement list).

## Goals
1. **Actionable reminders.** When a dated item's remindAt is due (NotesService._fireDue), the toast offers
   **Done** and **Snooze 10 min** (the shell's own NotificationService already supports actions). Done: a to-do is
   ticked; a note/scratch line is marked done (or, for kinds without done, just acknowledged). Snooze: remindAt = now +
   10 min, fired = false (the reminder re-arms through _aim). Dismissing the toast changes nothing. One toast per item;
   the text is the item's text, summary "Reminder" plus the window tag label when the item has src. Waiting for the
   action never blocks the shell (async process per reminder; argument arrays, no shell strings). If the action can't
   be read back (notify-send missing --wait/-A, other server), behaviour degrades to today's plain toast.
2. **Instant quick capture.** The first Super+Shift+T after start no longer pays the ~200–500 ms window-creation hitch:
   the capture window is created once, idle, a few seconds after the shell starts (unmapped while closed) and reused.
   Closed cost stays ~zero: no animation, FrameAnimation, timers or Hypr feed while closed.
3. **Follow-ups (bead chameleon-54ao):** a parked side-editor draft whose note vanished is not dropped silently
   (put its text into the side panel's new-note field, or keep the draft); the delete-undo offer does not lapse while a
   refused restore is showing its [!]; fix the services/Ui.qml comment order.

## Non-goals
Recurring reminders, custom snooze lengths, reminders for TimeService day notes.

## Constraints
Same as the notes window-tags plan: tokens only, Theme.animMs, motion gated, modules ≤350 / JS ≤480, typed text never
lost, notes.json additive only, QA copies guarded (no live compositor changes; notifications in QA must not reach the
live notification server — stub notify-send on PATH in the QA copy).
