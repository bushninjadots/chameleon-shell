# TASK — Codex — Herdr needs-you queue (F1)

Bead: `chameleon-herdr-queue` · Feature brief: `docs/reviews/2026-12-09-feature-handover-perfect-and-quiet.md` §F1
Read `AGENTS.md`, `ARCHITECTURE.md`, `DESIGN.md`, `PRODUCT.md` first. Claim the bead before editing.

## Goal

PRODUCT journey 5: “which agent needs an answer, and one action to get there.” The data and the jump already
exist; the missing piece is a flat queue, oldest first, with a one-key jump and an explicit acknowledgement.

## Add

1. **Pure queue function** in `services/herdr/HerdrParse.js`
   - `function queue(agents, acked)` where `agents` is the `model().agents` map and `acked` is
     `{ [address]: ms }`.
   - Include `state === "needs"` and `state === "fault"`; drop entries whose `acked[address]` exists.
   - Sort: needs before fault, then `waitS` descending, then `spaceName`, then `address`.
   - Return flat rows with `{ address, rawSpaceId, spaceId, spaceName, app, summary, state, waitS, ageText,
     isChild }` (whatever `enrich()` already provides; do not re-parse `herdr-app ls`).
   - Add assertions to `tools/herdr-parse-check.mjs`: order by wait, fault after needs, acked removed,
     children included, empty input.

2. **`modules/herdr/HerdrQueueView.qml`** (new)
   - `ListView` over `HerdrService.queue`; row: wait age (`fmtWait`), app, space, summary, `[!]` for fault.
   - Enter/Space: `HerdrService.jumpToAgent(row.rawSpaceId, row.address)` then acknowledge that row.
   - `x`: acknowledge the selected row; `A`: acknowledge all.
   - Keyboard: up/down (and j/k), Home/End, Esc handled by the drawer. Empty state: “No agent is waiting.”
   - Use `Theme.signal` for needs, `Theme.warning` + `[!]` for fault, muted for age. No new colours.

3. **`services/HerdrService.qml`**
   - `property var acked: ({})`; `acknowledge(address)`, `acknowledgeAll()`, persisted with the other prefs
     (`savePrefs`/`readPrefs`), keyed by terminal address.
   - `readonly property var queue: HP.queue(agents, acked)` (or recompute in `recompute()`).
   - Keep `markSeen()` for `unseenFinishedCount`; do not conflate it with the queue.
   - Migration: a prefs file without `acked` reads as `{}`; old `seenAt` still works.

4. **`modules/HerdrDrawer.qml`**
   - Add a third tab **QUEUE** (tab 2): tab bar, width, `3` key, last-tab restore.
   - Mount `HerdrQueueView` for tab 2; keep tabs 0/1 unchanged.

5. **`modules/bar/HerdrModule.qml`**
   - Remove the unconditional `markSeen()` on drawer open (line ~100). Acknowledge on jump/`x`/`A` instead.
     The unseen-finished badge should stay until acknowledged; call this out in the fix log.

## Do not

- Do not touch Prism, Pet, Studio, Theme, StateValidator or the motion files (other agents own them).
- Do not add a second Herdr poller or process; reuse `HerdrService` and `HerdrParse`.
- No commits, no `git add`, no pushes, no `chameleon.service` restart, no `state/*.json` edits.

## Verify

```bash
node tools/herdr-parse-check.mjs
/usr/lib/qt6/bin/qmlformat services/HerdrService.qml modules/HerdrDrawer.qml \
  modules/herdr/HerdrQueueView.qml modules/bar/HerdrModule.qml >/dev/null
node tools/lint-contract.mjs --files <the files you changed>
bash tools/smoke.sh --static   # note: the changed-files contract may fail on the shared Prism/Studio tree
```

Offscreen QA for the drawer/queue if possible; do not restart the live service for a visual check.

## Acceptance

- Three waiting agents appear oldest-first; Enter jumps to the oldest and clears that row; `A` clears all.
- Closing the drawer without acting keeps the bar badge; jumping acknowledges only what was visited.
- No new process or timer; `herdr-parse-check` passes; no QML warnings in an offscreen load.

## Log / report

`docs/reviews/2026-12-09-motion-audit/` is not yours; write
`docs/reviews/2026-12-09-feature-handover/fixes-herdr-queue.md` with one line per change (what · files · checks).
Then `hc send t66` with the bead id, files, and results.
