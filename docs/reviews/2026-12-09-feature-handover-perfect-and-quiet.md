# Feature handover — "perfect" list + quiet wave

**Date:** 2026-12-09 · **Tree:** `main` at/after `4c298f7` (working tree has wallpaper-studio changes)
**Scope:** the six "perfect, not add" items from the Ryoku feature review, plus takes #2 (voice clock) and #3
(smart auto-hide). No new services where an existing one can carry the work.
**Read first:** `AGENTS.md`, `ARCHITECTURE.md`, `DESIGN.md`, `PRODUCT.md`, then
`docs/reviews/2026-12-09-ryoku-inspired-handover.md` (status block at the top) and the two feature discussions
in `docs/reviews/2026-12-08-full-audit/PLAN.md`.

> **The tree is moving.** Other agents are working in this repo right now. Before starting a wave:
> `git log --oneline -10`, `git status`, `bd ready`. If a file below already has the change, verify and skip —
> do not re-implement. Do not touch the wallpaper-studio working set.

---

## Goal of next session

Ship the "quiet" wave and close the six small perfects, in an order where every item is independently
landable and testable:

1. **Cost labels** — finish what is already wired (run the existing measurement tool, commit its data).
2. **Per-output bar** — one key, one gate, an hour.
3. **Herdr queue** — a flat needs-you list sorted by wait, one-key jump.
4. **Voice clock** — the clock becomes the one node that cycles time → track → notification.
5. **Smart auto-hide** — window-aware hide on top of the existing reveal system.
6. **Launcher at-rest + one ranking** — a plate when idle, one scored list when typing.
7. **Lock presets** — `state/lock.json` + presets, no `qs.*` in the lock.
8. **Calendar events/holidays + weather** — read-only, cached, absent when unavailable.

Not in scope: agent usage module, package search, Stage/parallax, store/plugins, any new daemon.

---

## State of play (verified against the tree)

| Item | What already exists | What is actually missing |
|---|---|---|
| Cost labels | `modules/customizer/LooksGallery.qml` already reads `presets/cost/looks.json`, renders `cpuPct · wakeups/s · MB · TIER`, honours `_meta` and `notIdle`, never uses amber. `tools/perf-baseline.py` exists and writes that file. | The generated `presets/cost/looks.json` is absent (no `presets/cost/` dir). The tool's docstring says `presets/cost.json`; it writes `presets/cost/looks.json`. |
| Per-output bar | `LayoutState.screenProfiles[output]` exists and is carried across presets (`PresetApply.LAYOUT_PREFS`). `DynamicBar.activeProfile` already resolves it; `activeBar` gates on `cfg.enabled`. | No `barEnabled` in the profile and no `activeProfile` check in `activeBar`. No UI to set it. |
| Herdr queue | `HerdrParse.model()` computes `needsYouCount`, `oldestWaitSeconds`, per-agent `waitS`, `rawSpaceId`, `address`; `HerdrService.jumpToAgent(rawSpaceId, address)` and `markSeen()` exist. Drawer has tabs 0 (workspaces) and 1 (trace). | No flat agent queue sorted by wait. Opening the drawer calls `markSeen()` unconditionally (`modules/bar/HerdrModule.qml:100`), so a queue cannot stay unacknowledged. |
| Voice clock | `modules/bar/ClockModule.qml` already shows `IslandActivity` beside the time; priority is recording > event > Song ID > timer. `IslandPopupHost` page keys: `time`, `player`, `volume`, `net`, `battery`, `overview`. `MprisService.togglePlay()` exists. | `IslandActivity.pick()` returns text only, no page; click always opens `time`; no wheel page-stepping; no middle-click transport. |
| Smart auto-hide | `DynamicBar` already has a reveal system: `reveal.mode` (`all`/`center`/`left`/`right`/…), `trigger` (`pinned`/`module`/`edge`), `revealFrac`, `Behavior`, per-section masks, `reservesEdge`. | Reveal is section-peek, not window-aware. No mode that hides when the focused workspace has windows, and `reservesEdge` ignores reveal state. |
| Launcher | `modules/Launcher.qml` ranks apps by fuzzy score + frecency; `LauncherSources.qml` holds usage, files, translate, clipboard, emoji. `InkformStage` draws a ring/particle canvas and the "INKFORM" header. | No at-rest clock/date/art plate. Modes short-circuit (`fileQuery`, `transQuery`, `Commands` early return), so sources never compete in one list. |
| Lock presets | `lock/shell.qml` already reads `state/theme.json` and the Matugen palette directly (zero `qs.*`), with its own token fallback, HSL shift and grid. | No `state/lock.json`, no lock preset files, no LOCK tab. Layout (grid, clock, message, battery, scale) is hardcoded. |
| Calendar/weather | `HubCalendar.qml` and `modules/bento/cards/CalendarCard.qml` are month grids with today selection. `ChronoService` handles timezone/format. | No events, no holidays, no weather service or module. No data source at all. |

---

## Workstreams

### F1 — Herdr queue (P1, S–M)

**Why.** `PRODUCT.md` journey 5 is "which agent needs an answer, one action to get there". The data and the
jump already exist; what is missing is a view that answers the question without scanning workspaces.

**Add**

- A **QUEUE** tab in `modules/HerdrDrawer.qml` (tab 2) or a queue section pinned above the workspace list in
  tab 0. Recommend a third tab: the workspace list is grouped by machine/space, the queue is flat.
- `modules/herdr/HerdrQueueView.qml` — a `ListView` of agents where `state === "needs"` (optionally `fault`),
  sorted by `waitS` descending, then state rank, then name. Row: wait age (`fmtWait`), app, space name,
  summary, address. Enter = jump; `x` = acknowledge this row; `A` = acknowledge all.
- `HerdrService.acknowledge(address)` — per-agent seen map (`{ [address]: ms }`), persisted with the other
  prefs in `savePrefs()`. `markSeen()` stays as the "ack all" implementation.

**Change**

- `modules/bar/HerdrModule.qml:100` — stop calling `markSeen()` on every open. Open the drawer, keep the badge,
  acknowledge on jump/ack. This is the behavioural change that makes a queue meaningful; call it out in the
  commit message.
- `modules/HerdrDrawer.qml` — tab count, width (`tab === 2`), keyboard `3` for queue, `1`/`2` unchanged,
  `Component.onCompleted` last-tab restore, `HerdrService.setLastTab`.
- `services/HerdrService.qml` — expose `queue` (derived, sorted) and `acknowledge`; persist the map.

**How.** Reuse `HP.model()` output; do not parse `herdr-app ls` again. `jumpToAgent(agent.rawSpaceId,
agent.address)` is the existing one-key jump. `waitS` is already computed in `HerdrParse.enrich`. Keep the
row's accent `Theme.signal` for needs and `Theme.warning` only for `fault` — that matches `HerdrRow.inkOf`.

**Done when.** Three waiting agents appear oldest-first; Enter jumps to the oldest and clears that row's
acknowledgement; `A` clears all; closing the drawer without acting keeps the badge; no new process is spawned.

**Risk.** Per-agent seen is a schema change to the prefs file. Read old prefs as "all seen before now" so the
upgrade does not replay old badges.

---

### F2 — Launcher at-rest plate + one ranking (P1, M)

**Why.** Ryoku's launcher is a place, not a search box: at rest it shows a clock and art, and typing merges
every source into one list. Chameleon already has the richest source set in the project; it just hides it
behind mode switches and has no idle state.

**At-rest plate**

- `modules/launcher/InkformStage.qml` — when `query === "" && !clipMode`, draw a plate in the stage area:
  large clock (`ChronoService.zoned`, `layout.clockFormat`), date, and either the current wallpaper thumbnail
  (`WallpaperService`) or the next calendar event (after F6; until then, omit). Keep the ring canvas behind it.
- No animation at rest: the clock ticks, nothing else moves. The ink ring is already static.
- Keyboard: typing replaces the plate with results; Esc on an empty query closes the launcher (existing).

**One ranking**

- `modules/Launcher.qml` — replace the early returns with a candidate pipeline:
  1. Collect candidates from every source: apps, commands (`Commands.rows`), calc, web (`WebRow`), files
     (only when the query looks like a path or the files chip is active), translate/emoji/clip when their
     mode is active.
  2. Normalize each score to 0–1 and apply a source bias: calc 1.2 when the query is an expression, web 1.1
     when it is a URL, commands 1.05 on an exact trigger, apps 1.0, files 0.9.
  3. Sort once; keep `frecency` as a bonus inside the app score, not as a global term.
  4. A chip (`APPS`, `FILES`, `CALC`, …) filters the final list by `source`; it does not switch the pipeline.
- Keep the source badge (`modelData.kind`) so a mixed list is readable.
- Keep the "no results" rows for busy/empty states.

**Done when.** `2+2` shows calc first, `firefox` shows the app first, `~/Doc` shows files, `git status`
shows the command, all in one list; clicking `FILES` filters to files; `Esc` clears and returns to the plate.

**Risk.** Ranking regressions are easy to argue about. Add a `--debug-rank` env flag that prints source and
score per row, and a `tools/launcher-rank-check.mjs` with a fixed query set and expected first result.

---

### F3 — Lock presets (P2, M)

**Why.** "The shape is the setting" currently stops at the session lock. The lock is already independent and
already reads state; giving it a small preset schema is cheap and makes the whole desktop coherent.

**Add**

- `services/state/LockState.qml` — a fifth slice, shaped like `HudState`, defaulting
  `{ preset: "default", grid: true, clock: "left", clockFormat: "HH:mm", message: "SYS.LOCK // SESSION SECURED", battery: true, user: true, scale: 1.0, blur: 0.55 }`.
- `presets/lock-default.json`, `presets/lock-minimal.json`, `presets/lock-cockpit.json` — same shape; selecting
  one copies it into `state/lock.json` through `ShellState`.
- `modules/customizer/LockTab.qml` + a `SettingsIndex.js` entry — preset cards and the knobs above.
- `lock/shell.qml` — a second `FileView` for `state/lock.json`, with the current hardcoded values as the
  fallback. Apply grid/clock position/format/message/battery/user/scale/blur. **No `qs.*` imports** — the
  lock stays standalone.

**Change**

- `services/ShellState.qml` — add the `LockState` slice, `property alias lock`, `defaultLock`, a `StateFile`
  for `lock`, and include `lock` in `resetSafe`, snapshots and `StateDoctor` invariants.
- `services/state/Invariants.js` — lock scale 0.5–2.0, blur 0–1, known clock positions.
- `tools/state-check.mjs` — a lock default/merge case.

**How.** The lock never resolves a preset id; the shell resolves it and writes one resolved `state/lock.json`.
That keeps the lock a pure reader and avoids a second state system. Keep the existing token fallback so a
missing or malformed file still locks.

**Done when.** `LOCK_PREVIEW=6 qs -p lock/shell.qml` shows the selected preset; switching presets changes the
lock without touching the main shell; invalid JSON falls back; `lock/shell.qml` still has zero `qs.*` imports.

**Risk.** The lock is the one surface that must never fail. Apply fields defensively (clamp, default per key),
never `Object.assign` an untrusted object into the token set.

---

### F4 — Per-output bar (P1, S)

**Why.** Multi-monitor is a daily case and the profile system already exists. One display should be able to
run no bar without disabling the bar everywhere.

**Change**

- `services/state/LayoutState.qml` — document `screenProfiles` as
  `{ "<output>": { barShape?: string, barEnabled?: boolean } }`; a missing key means enabled.
- `modules/DynamicBar.qml` — `activeBar` becomes
  `... && activeProfile.barEnabled !== false`; `visible` and `reservesEdge` already follow `activeBar`.
- `modules/customizer/GeometryTab.qml` — a new **OUTPUTS** card listing `Quickshell.screens`
  with a bar toggle per output, writing `layout.screenProfiles.<name>.barEnabled`.
- `tools/smoke.sh` — nothing new; verify by hand on two outputs.

**Done when.** Disabling the top bar on one output hides only that bar; the other output keeps its bar; the
choice survives a preset apply (it is already in `LAYOUT_PREFS`) and a restart.

**Risk.** `activeBar` is also used for keyboard targets and reveal. Confirm a disabled output does not leave
a stale `Ui.reportBarRect` or a hidden exclusive zone.

---

### F5 — Cost labels (P1, S)

**Why.** The UI and the tool are already written. This is the cheapest item in the list and it makes density
honest.

**Do**

1. Run the existing tool from a quiet machine:
   ```bash
   python3 -I tools/perf-baseline.py --settle 15 --seconds 30
   ```
   It copies the repo to `$XDG_RUNTIME_DIR/chameleon-perf`, uses its own HOME, applies each preset with
   `presetKeep`, and writes `presets/cost/looks.json`. Expect roughly 7 × (15 + 30) s plus startup.
2. Fix the docstring (`presets/cost.json` → `presets/cost/looks.json`) and make sure `presets/cost/` is not
   gitignored.
3. Commit the generated `looks.json` with its `_meta` (`generatedAt`, machine, method).
4. Optional: run `--gate` once and record the thresholds; do not wire it into `smoke.sh` (too slow).
5. Verify `LooksGallery` shows the hover cost and the `_meta` line, and that a `notIdle` look shows no number.

**Done when.** Hovering a look shows `x.x% CPU · n/s · n MB · TIER`; the meta line names the date; a
deliberately busy measurement is omitted; no amber anywhere.

**Risk.** The tool measures a copy, but the machine must be otherwise idle. Run it when no agent is compiling.

---

### F6 — Calendar events/holidays + weather (P2, M–L)

**Why.** The clock/calendar popup is the natural "today" surface, and Ryoku's version is the one place where
ambient information earns its space. Chameleon has the grid but no content.

**Calendar**

- `tools/calendar-events.py` — read `~/.local/share/chameleon/calendar/*.ics` (or `layout.calendar.paths`),
  parse `VEVENT` with stdlib only: one-off events plus `DAILY`/`WEEKLY`/`MONTHLY`/`YEARLY`; no `EXDATE`, no
  timezone database beyond `DTSTART;TZID` as local. Output `{ today: [...], byDay: { "YYYY-MM-DD": [...] }, next: [...] }`,
  cache 5 min in `~/.cache/chameleon/calendar.json`.
- `services/CalendarService.qml` — refcounted (`users`), runs the tool only while a calendar surface is visible.
- `modules/hub/HubCalendar.qml` and `modules/bento/cards/CalendarCard.qml` — a 3 px dot under a day with
  events, and a "TODAY" list of the next three (time + summary) under the grid.
- `modules/island/TimeBody.qml` — the same next-three list in the clock popup.

**Holidays**

- `tools/holidays.py` with a small `data/holidays.json` table for one configured country (`layout.calendar.country`,
  default `ES` if that is the author's, else `US`), current year ±1. No network. If the country is unknown,
  return nothing rather than guess.
- Render holidays with `Theme.muted` and a `◇` prefix; never signal/nominal.

**Weather**

- `tools/weather.py` — Open-Meteo, no key, `layout.weather = { lat, lon, place }` (manual, written from
  SYS.CFG; GeoBridge may suggest values but never silently sets them). Cache 30 min in
  `~/.cache/chameleon/weather.json`.
- `services/WeatherService.qml` — refcounted, runs only while a weather surface is visible.
- `services/weather/Wmo.js` — WMO code → `{ glyph, label, day/night }`, the same mapping idea as Ryoku's
  `iconFor(code, day)`.
- `modules/bar/WeatherModule.qml` + `ModuleCatalog` entry: `18°` + glyph, no animation; click opens the
  Today popup. Add a Today row in `TimeBody` with high/low and precipitation.
- Absent/offline: no module and no row — never `0°`, never a spinner.

**Done when.** An ICS event appears on the correct day and in the next-three list; an unknown country shows no
holidays; weather shows only after a location is set and the network answered; hidden surfaces spawn nothing;
offline degrades to absence.

**Risk.** Recurrence parsing is a swamp. Ship the four simple rules, document the limits in the tool header,
and make "unsupported rule" a silent skip, not an error.

---

### Q1 — Voice clock (P1, M)

**Why.** The clock already picks one activity by priority. Turning that text into a page is the single most
Ryoku interaction and it mostly wires existing parts.

**Change**

- `modules/bar/IslandActivity.js` — `pick()` returns `page` as well as `kind`/`text`/`tone`:
  recording → `""` (status only), event → `"time"`, song → `"player"`, timer → `"time"`. Keep the priority order.
- `modules/bar/ClockModule.qml`:
  - Left click: if `activity.page` is non-empty open that page, else `time`.
  - Middle click: `MprisService.togglePlay()` when a player exists.
  - Wheel: cycle `time → player → notifications → time`, skipping pages whose source is absent. Use the
    module's own wheel handler; do not fall through to the bar's brightness/volume nudge.
  - Secondary line stays the activity text; add a tiny page glyph only when a page exists.
- `modules/island/BarPopoutStage.qml` — add `openByKey(key)` that opens a registered page by name (the clock
  cannot own the player host). If no player module is on the bar, fall back to `Ui.musicOpen = true`; for
  notifications, `Ui.notificationsOpen = true`.
- `modules/island/IslandPopupHost.qml` — expose `togglePage(key)` so the clock can ask the stage.

**How.** Do not add a new window. Reuse `PlayerPopup`, `TimePopup` and the notifications drawer. The clock is
the trigger, not the owner.

**Done when.** Playing music replaces the secondary line with the track; click opens the player; wheel steps
to notifications; middle-click toggles playback; recording still wins the line; Esc closes; keyboard
`Space`/`Return` still opens the default page; reduced motion is instant.

**Risk.** Wheel events on the clock already have meaning on the bar. Capture them at the clock only when an
activity page exists; otherwise keep the current behaviour.

---

### Q2 — Smart auto-hide (P1, M)

**Why.** The reveal system already hides sections; it just does not know whether the workspace is busy. Adding
that one condition completes the minimal half of the product.

**Change**

- `services/state/LayoutState.qml` — `reveal.mode` accepts `"smart"` (documented next to `all`/`center`/…).
  Keep `trigger`/`origin`/delays.
- `modules/DynamicBar.qml`:
  - `readonly property bool workspaceBusy` — true when the focused workspace has at least one client
    (`Hypr.clients` filtered by `workspace.id === Hypr.activeWorkspace.id`, or a new derived count in
    `services/Hypr.qml` so the filter lives in one place).
  - `smartHidden: revealMode === "smart" && workspaceBusy && !revealActive && !Ui.editMode`.
  - `revealFrac` target 0 when `smartHidden` (the existing `Behavior` animates it).
  - `reservesEdge` adds `&& !smartHidden`; `exclusionMode` follows.
  - A 2–6 px edge `HoverHandler` strip that stays active while hidden, so the pointer can reveal it. Keep the
    existing `revealTrigger: "edge"` semantics.
  - Fullscreen: `Hypr.activeWindow.fullscreen` counts as busy; reveal on edge only.
- `shell.qml` IpcHandler — `barReveal(): void` sets a short `revealPinned`/peek, for a keybind.
- `modules/customizer/BarMotionCard.qml` — add `SMART` to the existing **Auto-hide** card's
  "VISIBLE AT REST" picker, with a hint: "hides while a window is open; touch the edge to bring it back".

**How.** Never animate `exclusiveZone` per frame. Change it only when `smartHidden` flips, and let the
`Behavior` on `revealFrac` do the visual move. Keep the bar window visible (opacity 0) so the edge strip still
receives input; do not set `visible: false` or the hover can never re-arm.

**Done when.** With a window open the bar fades out after `closeDelayMs`; touching the screen edge reveals it;
windows expand into the freed band; no reflow loop in the journal; fullscreen stays hidden until the edge;
reduced motion is an instant cut.

**Risk.** Layer-shell exclusive-zone churn is the classic reflow bug. Gate the change on a debounced state
flag, and test with two windows tiled and one fullscreen.

---

## Order and dependencies

| Order | Work | Depends on | Why here |
|---|---|---|---|
| 1 | F5 cost labels | — | Finishes an already-wired feature; no code |
| 2 | F4 per-output bar | — | One key + one gate; unblocks multi-monitor testing |
| 3 | F1 Herdr queue | — | Core journey, existing data/jump |
| 4 | Q1 voice clock | — | Mostly wiring; highest delight |
| 5 | Q2 smart auto-hide | Q1 not required, but shares `DynamicBar` | Completes minimal mode |
| 6 | F2 launcher | — | Bigger scoring change; do after the quiet wave |
| 7 | F3 lock presets | ShellState slice | Touches state; serialise with other ShellState work |
| 8 | F6 calendar/weather | F2 optional (plate) | Largest content surface |

F4 and F5 can run in parallel with anything. F3 must not run concurrently with another `ShellState.qml` edit.
Q1 and Q2 both touch `DynamicBar`/`ClockModule`; keep them in one agent or serialise.

---

## Open decisions

1. **Per-output default.** A profile that exists but omits `barEnabled` must mean enabled. Confirm.
2. **Lock state ownership.** Recommend a fifth `LockState` slice in `ShellState` (single writer, snapshots,
   invariants) rather than a separate singleton. Confirm before F3.
3. **Queue acknowledgement.** v1 marks all seen on jump; v2 stores a per-agent seen map. Recommend v2 now if
   the prefs migration is small; otherwise ship v1 and file a follow-up.
4. **Calendar source.** ICS files only in v1; `khal`/`gcalcli` adapters later. Confirm the directory
   (`~/.local/share/chameleon/calendar/` vs an existing calendar dir).
5. **Weather location.** Manual lat/lon in `layout.weather`, with GeoBridge only suggesting. Confirm the city
   and units (°C default).
6. **Launcher ranking bias.** The table above is a starting point; the debug flag and the fixed query test
   are the way to settle it, not opinion.

---

## Skills to use

- `qt-qml` — every QML change; especially the stage page registry and the `DynamicBar` reveal state.
- `qt-qml-review` — on the changed files before each wave closes.
- `60fps-animation` — Q1/Q2 only: animate `opacity`/`Translate`, never `height`/`exclusiveZone`; gate on
  `!Theme.reducedMotion`.
- `session-handoff` — refresh this file at the end instead of writing another.

---

## Artifacts

- This handoff: `docs/reviews/2026-12-09-feature-handover-perfect-and-quiet.md`
- Infrastructure handover and status: `docs/reviews/2026-12-09-ryoku-inspired-handover.md`
- Feature rationale: the two prior feature reviews in this conversation; the design source remains
  `design/screens/slice-01..06` and `design/chameleon.fig`.
- Contract rules: `ARCHITECTURE.md` §2–3, `DESIGN.md` §Layout/Geometry.
- Existing measurement method: `docs/reviews/2026-12-02-performance.md`; tool `tools/perf-baseline.py`.

---

## Beads to create

```bash
COST=$(bd create "Run perf baseline and commit preset cost data" -t task -p 1 \
  -d "tools/perf-baseline.py exists; LooksGallery already reads presets/cost/looks.json. Run it, fix the docstring, commit the data." \
  --acceptance "looks.json committed; hover shows cpu/wakeups/rss/tier; no amber" --silent)

OUT=$(bd create "Per-output bar toggle" -t task -p 1 \
  -d "screenProfiles.barEnabled + DynamicBar.activeBar gate + OUTPUTS card." \
  --acceptance "one output without a bar; other unaffected; survives preset and restart" --silent)

QUEUE=$(bd create "Herdr needs-you queue" -t task -p 1 \
  -d "Flat agent list sorted by waitS; Enter jump; per-agent ack; stop marking seen on drawer open." \
  --acceptance "oldest first; jump works; badge persists until ack" --silent)

VOICE=$(bd create "Voice clock pages" -t task -p 1 \
  -d "IslandActivity page keys; click/wheel/middle-click; stage openByKey." \
  --acceptance "track line, click player, wheel notifications, middle play/pause" --silent)

HIDE=$(bd create "Smart auto-hide" -t task -p 1 \
  -d "reveal.mode=smart; workspaceBusy; edge strip; exclusiveZone on transition only." \
  --acceptance "hides with windows; edge reveals; no reflow loop; fullscreen" --silent)

LAUNCH=$(bd create "Launcher at-rest plate + one ranking" -t task -p 2 \
  -d "Empty-query clock/date plate; unified scored candidate pipeline; chips filter." \
  --acceptance "fixed query set first results; plate returns on clear" --silent)

LOCK=$(bd create "Lock presets" -t task -p 2 \
  -d "LockState slice, state/lock.json, presets/lock-*.json, LOCK tab; zero qs imports." \
  --acceptance "preview switches; invalid JSON falls back" --silent)
bd dep add "$LOCK" "$OUT"   # serialise ShellState edits after the bar gate

CAL=$(bd create "Calendar events/holidays + weather" -t task -p 2 \
  -d "ICS parser + holidays table + Open-Meteo cache; refcounted services; Today rows." \
  --acceptance "event on day; unknown country empty; weather absent offline" --silent)
bd dep add "$CAL" "$LAUNCH" # the at-rest plate can show the next event
```

Claim with `bd update <id> --claim` before editing; close with the gate output in the notes.

---

## Validation

```bash
# every wave
node tools/lint-contract.mjs --staged
bash tools/smoke.sh --static
node tools/state-check.mjs

# runtime
bash tools/smoke.sh
LOCK_PREVIEW=6 qs -p lock/shell.qml
qs ipc -p ~/.config/quickshell/chameleon call chameleon preset minimal-islands

# feature-specific
python3 -I tools/perf-baseline.py --gate          # F5
qs ipc -p … call chameleon barReveal               # Q2 (new IPC)
node tools/launcher-rank-check.mjs                 # F2 (new)
```

Manual checks that automation cannot cover: two outputs with one bar disabled (F4), three agents waiting and
an actual jump in Herdr (F1), a fullscreen window with the bar hidden (Q2), and a malformed `state/lock.json`
(F3).

---

## Handoff checklist

- [ ] `git log --oneline -10` and `git status` — the tree moved; re-verify the table above.
- [ ] `bd ready`; claim one item. Do not run F3 beside another `ShellState.qml` edit.
- [ ] Read `ARCHITECTURE.md` ceilings and `DESIGN.md` rules before the first QML edit.
- [ ] One item, one gate, one report. No commits or pushes without authority.
