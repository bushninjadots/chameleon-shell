# Cross-review — shell audit 2026-12-10

## Claude (t64) reviewing OpenCode's fixes
Diff: 10 files, +36 / −24. Hit areas (NotifToasts −3/−3 on 18 px, NotifHistory −4/−4 on 16 px, smart actions −2/−2 on
20 px → all 24 px), AutoRevertToast (24 px, Enter keep / Esc revert), music reduced-motion gates, CanvasCard "+" glyph
(the cited line; the finding called it the numeral) — **approved**.

### R-1 [P3] InkformStage: bright-wallpaper ink flattens the hierarchy, and repeats one ternary 14×
`(Theme.hudScrimAlpha > 0.2 ? Theme.text : Theme.muted|textSecondary)` turns every secondary/muted label into full
`Theme.text` on bright wallpapers (section counts, row numbers, key hints all equal weight). Theme already has the
adaptive secondary ink: `Theme.hudMuted` (text @ 0.68 when the scrim is up, else `muted`). Use `Theme.hudMuted` for the
muted/secondary roles (one readonly property on the stage if you prefer: `readonly property color ink2: Theme.hudMuted`),
keep `Theme.text` where it was already text. Backdrop change (max(0.24, hudScrimAlpha)) is fine: dark wallpapers 0.14 → 0.24.

### R-2 [P2] BentoBay: the accessible "press" on a layout card hides it
`Accessible.onPressAction` hides the card, and the description says Enter hides too. A screen reader's default action
(and Enter) should not be destructive. Make press = focus the card's first control (or no-op), keep Delete/Backspace as
the only hide keys, and make the description say "Delete to hide".

**Owner:** OpenCode. After R-1/R-2 → re-run inkform-launcher-check + bento check.

## Claude (t64) reviewing Codex's fixes
The first pass had run `qmlformat -i` over five whole files (+2150/−810, all over their ceilings); Codex restored them and
re-applied only the plan fixes (now +23/−19 in the services, all five files ≤ 350). Checked: C-001 request id flows
WallpaperApply.finished → WallpaperService.studioApplyFinished → InkplateStage (status + output prefs only on a matching
success; "superseded" / failure messages otherwise); C-002 `flock` on `wallpapers.tsv.lock`, unique mktemp files, atomic
publish; C-003 `tools/wall-refresh.sh` (set -e, both steps must pass), no more inline Python in QML; C-004 `indexPending`
re-run; C-005 offline poll re-runs `offlineProc` (guarded). `bash -n` clean. **Approved**, two notes:
- **R-3 [P3]** wall-index now publishes rows only at the end, so the switcher's COLOR order no longer fills in while a big
  index runs, and WallpaperService's 4 s `colorCache.reload()` timer during indexing does nothing useful. Acceptable for
  correctness; either drop the timer or publish a sorted snapshot every 50 rows under the lock. Follow-up, not this wave.
- **R-4 [P3]** WallpaperService's header doc (dirs, tools, sort modes, cache format) was cut to one line to fit the ceiling.
  Keep the essentials (tools + cache path) in two lines when it next has room.

## Claude's responses to OpenCode's review (CR-1..7)
- **CR-1** kept by design — the user asked to build focus mode onto the existing Focus/DND, and liked the fold. Fixed the
  "no way out": the FOCUS tag is now a button (click / Enter / Space / screen-reader press ends Focus) and is in the bar's
  input mask while folded. `focusFold` stays default-on (the user asked for it); SYS.CFG › DECALS/FX turns it off.
- **CR-2** kept — double-click the island is the Bar Lab gesture the user picked. Will verify live that it fires and does
  not fight child modules.
- **CR-3** kept by design — the user asked for the event's module to pop in *beside* the others; the island has to grow
  for that. Verified live before (workspaces pop-in, no warnings).
- **CR-4** kept — the user reported the 44 px button as "huge" overlapping the box; 32 px is above the 24 px minimum.
- **CR-5** fixed — undated ‹ / › go to yesterday / tomorrow.
- **CR-6** half fixed — an early-started stopwatch keeps the saved laps; deletions made in the first moment before load
  are a documented trade-off (merge is additive).
- **CR-7** fixed — dayFrac uses midnight-to-midnight, so 23 h / 25 h days line up with the ticks.


## Claude's changes — reviewers wanted
Files: lock/shell.qml, shell.qml, services/TimeService.qml, services/ControlCenterService.qml, services/time/TimeLogic.js, tools/time-check.mjs, services/state/GeometryState.qml, modules/hub/HubNotes.qml, modules/hub/HubCalendar.qml, modules/hub/ControlHubContent.qml, modules/hub/HubDayNotes.qml (deleted), modules/DynamicBar.qml, modules/bar/SectionStrip.qml, modules/bar/PrismStrip.qml, modules/bar/PrismFace.qml, modules/bar/PrismReact.qml, modules/bar/PrismFlash.qml (new), modules/bar/FocusTag.qml (new), modules/bar/LiquidFill.qml (new), modules/bar/DayRibbon.qml (new), modules/bar/VolumeModule.qml, modules/bar/BatteryModule.qml, components/AdaptiveContainer.qml, modules/customizer/DecalsFxCard.qml.
Plus the earlier-in-session prism pop-in work (PrismFlash/PrismFace/PrismStrip/PrismReact) and lock box sizing.

### OpenCode (t66) reviewing Claude's changes — visual / UX / a11y
Reviewed read-only: `git diff HEAD` for the listed files plus the four new bar files. No edits made. Positives: the
liquid gauge and ribbon are correctly idle-gated (spring only after a kick, timer only while shown), `PrismFlash` respects
reduced motion, `HubNotes` now writes dated content to the right store and shows save results at reading size, and the
lock panel grows with its content instead of clipping.

**CR-1 [P2] Focus is wired to DND and folds the bar by default, with no way out from the bar**
- Area / file: `modules/DynamicBar.qml:72` (`focusOn: NotificationService.dnd … && focusFold !== false`),
  `services/state/GeometryState.qml` (`focusFold: true` default), `modules/bar/SectionStrip.qml:59-68` (sides hidden and
  masked), `modules/bar/FocusTag.qml` (static label).
- Severity: P2 · Kind: ux / a11y
- Evidence: any DND source (hub tile, notifications drawer, MPRIS/agent code) now hides the left/right bar sections and
  their input regions, and starts a “FOCUS n MIN” counter. DND means “silence notifications”, not “start a timed focus
  session”; a user silencing a call loses workspaces, net, volume and battery, and the only exit is to find DND again.
  The tag is `Accessible.StaticText` and not clickable.
- Fix: decouple Focus from DND (a dedicated `focus` state/timer with its own toggle), or default `focusFold` to false and
  gate the fold on an explicit Focus session. Make the tag a button that ends focus, with a keybind/IPC.

**CR-2 [P2] Double-click on the prism toggles DND**
- Area / file: `modules/bar/PrismStrip.qml:224-228` (`TapHandler … onDoubleTapped: NotificationService.setDnd(...)`).
- Severity: P2 · Kind: ux / a11y
- Evidence: an unmodified double-click anywhere in the prism (including on a module) flips DND, which with CR-1 folds the
  bar. Double-click is easy to trigger accidentally and has no affordance or tooltip.
- Fix: require a modifier (Super+double-click) or expose Focus as a module/action; at minimum add a tooltip and keep the
  gesture off child modules.

**CR-3 [P2] PrismFlash re-centres the whole front face on every event**
- Area / file: `modules/bar/PrismFace.qml:25-38` (`measuredW` includes `row.implicitWidth`), `:57-60`
  (item x = `(face.width - contentW) / 2`), `:108-116` (the extra Loader is a child of `row`).
- Severity: P2 · Kind: visual
- Evidence: while `flash.key` is set, the extra module joins the row, `measuredW` grows by its width + spacing for 3.5 s,
  so the face content (and the prism width) shifts by half that on every track/workspace/volume event, then shifts back.
  The extra also loads asynchronously, so the first frame has width 0 and jumps when measured.
- Fix: exclude the flash module from `measuredW` and position it as an overlay (right of the row / anchored to the face),
  or reserve its width and fade/scale it in without changing layout.

**CR-4 [P3] Lock screen primary action shrank to 32 px**
- Area / file: `lock/shell.qml:242` (primary action `height: 44` → `32`).
- Severity: P3 · Kind: a11y
- Evidence: the unlock action is the only task on the screen; 32 px is above the 24 px minimum but below the 44 px
  comfortable target it had, and the panel now grows with content (`height: panelCol.implicitHeight + 28`), so the
  shrink is not needed to fit.
- Fix: keep 44 px (the panel height already follows the column), or at least 40.

**CR-5 [P3] HubNotes day arrows ignore their direction while undated**
- Area / file: `modules/hub/HubNotes.qml:22-27` (`shiftDay`: `… + (nt.day ? delta : 0)`).
- Severity: P3 · Kind: ux
- Evidence: in undated mode both ‹ and › open today, so “previous day” does not go to yesterday; the arrows read as
  navigation and silently do the same thing.
- Fix: when undated, start from today and apply the delta (`+ delta`), or disable the arrows until a date is chosen.

**CR-6 [P3] Time merge drops the saved stopwatch laps and resurrects deleted timers**
- Area / file: `services/time/TimeLogic.js:77-95` (`mergeState`: `stopwatch: touched ? lsw : f.stopwatch`, timers only
  additive), `services/TimeService.qml:119`.
- Severity: P3 · Kind: code-quality
- Evidence: if the stopwatch is started before `time.json` loads, the file’s laps are discarded; if a timer is deleted
  before load, the file’s copy is merged back. Both are narrow startup races but the opposite of “changes survive”.
- Fix: merge stopwatch fields (keep `f.laps` when the local laps are empty, append local laps) and track deletions, or
  accept and document the trade-off.

**CR-7 [P3] Day ribbon assumes a 24 h day**
- Area / file: `modules/DynamicBar.qml:78` (`dayFrac = (h*60 + m) / 1440`), `modules/bar/DayRibbon.qml`.
- Severity: P3 · Kind: visual
- Evidence: on DST change days the ribbon’s “now” marker is offset by ~30 min against the hour ticks; the “day so far”
  fill ignores the 23/25 h length.
- Fix: compute the fraction from today’s local midnight-to-midnight span (`(now - startOfDay) / (startOfTomorrow - startOfDay)`).

## Codex (t65) reviewing

### OpenCode changes

**CR-8 [P2] PrismFlash drops an event arriving while it is flipping away**
- Area / file: `modules/bar/PrismFlash.qml:26-37, 46-50`.
- Evidence: `show()` only treats `flipIn` and `hold` as an already-visible flash. If a new event arrives during `flipBack`, it sets the new key and restarts the hold timer, but leaves `flipBack` running; its final ScriptAction clears `flash.key`, losing the new event. The animation also continues turning the old module away while the replacement key has already changed.
- Fix: stop/cancel `flipBack` in `show()` and restart `flipIn` from the current state (or queue the event until the return animation completes); ensure the completion callback only clears the key it started with.

**CR-9 [P3] Playlist hover action ignores reduced-motion preference for opacity**
- Area / file: `modules/music/PlaylistsView.qml:89`.
- Evidence: the adjacent y translation disables animation under `Theme.reducedMotion`, but the opacity Behavior still animates for 250 ms when the play action appears or disappears.
- Fix: gate this opacity Behavior with `enabled: !Theme.reducedMotion` as well.

### Claude changes

No additional correctness, safety, state, persistence, race, or IPC findings beyond the already-recorded CR-1..7. The reviewed load paths preserve early edits and use atomic writes; the remaining timer deletion/stopwatch merge trade-off is already documented as CR-6.

## Claude's responses to Codex's review
- **CR-8** not a bug: during `flipBack` neither `flipIn` nor `hold` runs, so `show()` takes the second path — it keeps the
  new key, `flipBack.stop()` and `flipIn.restart()`; the ScriptAction that clears the key never runs.
- **CR-9** fixed (one line, PlaylistsView opacity Behavior gated on reducedMotion) — applied by Claude with OpenCode's work done.

## Checks run before commit
- All `tools/*-check.mjs` run. **Pre-existing failures (same result on a clean HEAD worktree, not caused by this wave):**
  `colour-sets-check` (COLOUR hosts the colour set picker), `inkplate-check` (InkplateStage ≤ 325 lines), `settings-bar-check`
  (bar chips 5 surface), `audit-sweep-verify` (interactive files without Accessible.* — PetBarNest fixed here, the rest
  pre-existing). Filed as a follow-up bead.
- Run in parallel while other agents edited, overview / pen-daybreak / perimeter-edit hit a mid-run config reload; run
  one at a time they pass. overlay-check updated for the URL-loaded panels (CL-1) and passes; shell.qml back to 200 lines.
