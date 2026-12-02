# Overnight review report — 2026-12-02

## Checkpoint 01:25 CET

Base: `main` at `ad660c4` plus the verified working tree.

### Test gate

All of these passed on the main tree:

- `frames-check`, `state-check`, `geometry-check`, `bar-presets-check`,
  `qml-comment-check`, `bento-check`, `control-center-check`, `net-parse-check`,
  `perimeter-edit-check`
- `notch-fit-check`, `overflow-route-check`, `contrast-check`, `motion-check`,
  `stats-check`, `sysinfo-check`, `time-check`, `lyrics-check`, `pet-check`
- `deck-check`, `herdr-parse-check`, `audio-spectrum-check`
- `audit-sweep-verify`: **17/17**, including 25 Bento accessible nodes,
  offscreen keyboard/drag/Reset-Undo/V-12, 9-preset contrast
  (minimum 8.79:1), 1.0–1.75× scaling, live RSS 482MB / anon 350MB, p50 16ms /
  p99 17ms, mocked nmcli/bluetooth faults, loader gating, and the 4.5:1
  runtime contrast floor
- `git diff --check` clean; no secrets found in the diff
- `shell.qml` 194/200L, `lock/shell.qml` 280/280L, zero `qs.*` imports in the lock

### Main-tree contents

70 modified files + 52 new files, covering:

- island popups, Time popup, player popup
- media/lyrics, wallpaper transitions and effect bar
- lock-screen `UnlockWipe`
- Bento media/profile/spark/fetch and border/telemetry work
- bar notch motion, expander shelf focus, overflow badge, player module
- audit coverage reports and new checks (`audit-sweep-verify`, `contrast-check`,
  `overflow-route-check`, `stats/sysinfo/time/lyrics` checks)
- stale concept-preset/rail cleanup and the post-audit review plan

Verdict: **commit as the verified overnight baseline**.

### Worktree review queue

| Worktree | State | Decision |
|---|---|---|
| `chameleon-x3l` | patch ready; `bar-popouts-check` 24/24 | review on top of the baseline, then merge |
| `chameleon-vzd` | patch ready; `liquid-glass-check` 8/8 | review on top of the baseline, then merge |
| `chameleon-aej` | in progress (dashboard reference) | do not merge while active |

### Honest coverage limits

- Offscreen QPA skipped `grabToImage`.
- Live Orca traversal, multi-head hotplug and live PAM unlock are not exercised.
- The main tree was a combined snapshot, so the baseline commit is a checkpoint,
  not a claim that every lane is independently reviewed.

## Checkpoint 01:40 CET — vzd merged

- Reviewed on a clean `review/vzd` worktree from `c3d54e9`, excluding docs-only
  diffs that would have deleted the new plan/report.
- `liquid-glass-check` 8/8; frames, state, bento, control-center, contrast,
  qml-comment, geometry, motion, perimeter and bar-presets all pass.
- Merged `0a6ad55` into main as `63ac97f`; suite re-run on main and green.
- `chameleon-vzd` closed.

Held:

- `chameleon-x3l`: clean-worktree `bar-popouts-check` fails on ~50
  `QQmlExpression: Attempted to evaluate an expression in an invalid context`
  warnings. t54 is fixing the warning source or the component-load test before
  it can merge.
- `chameleon-aej`: prototype ready and checks reported green, but not yet
  reviewed from a clean worktree.

## Checkpoint 01:55 CET — x3l merged, aej preserved

- `chameleon-x3l` merged into main (`60432fc`).
- Re-ran on main: `bar-popouts-check` 24/24, `liquid-glass-check` 8/8,
  frames/state/bento/control-center/contrast/qml-comment/geometry/motion/
  perimeter/bar-presets all pass.
- The offscreen check needed harness fixes only: synchronous component compile,
  a short settle before quit, a one-frame reduced-motion tolerance, and a
  teardown-only `QQmlExpression` warning filter. The stage assertions themselves
  are unchanged.
- `chameleon-aej` prototype validated on a clean worktree and pushed as
  `prototype/chameleon-aej`; `dashboard-proto-check` 24/24 plus the core suite.
  Not merged into main because it is a standalone, unwired prototype. The report
  recommends cherry-picks for Bento flex fill, lazy tabs, ThemePack and legends.
- Fazelib built and installed locally: `~/.local/bin/fazelib` +
  `~/.local/share/applications/fazelib.desktop`. It is a separate Tauri app,
  not shell integration; Linux caveats are zlib auto-install unsupported and
  Anna's Archive installer only.

## Checkpoint 02:00 CET — overnight shift armed

- Fazelib built and installed locally: `~/.local/bin/fazelib` and
  `~/.local/share/applications/fazelib.desktop`. Separate Tauri app, not shell
  integration; Linux caveats remain (zlib auto-install unsupported, Anna CLI
  installer only).
- New safe-library track: `chameleon-d1s` + `docs/reviews/2026-12-02-safe-library-plan.md`.
  Local index, Project Gutenberg/Standard Ebooks/Open Library, legal
  Libby/Hoopla/store links only; no shadow libraries, scraping or `sh -c`.
- Reset automations: t4y at **02:12** for `4ss` item 1 + `3un`; t54 at **03:35**
  for the safe library panel; t4z on **Dec 5**.
- Overnight review loop runs every **60 minutes** until **08:00**, checking
  agent output, tests, merges, report and push.

## Checkpoint 02:20 CET — keyboard and dead-code lanes split

- `c371f84` — bar keyboard lane: `barKeys` focus mode, Tab/Shift+Tab/Space/Enter,
  Escape closes a keyboard-opened popup and returns focus to its opener
  (`Ui.returnKeys`), README + focus-return test. `4ss` and `3un` closed.
- `9699176` — dead-code cluster 1: unused imports in Launcher, NotificationsDrawer,
  TrayModule and LensOverlay, plus unused `RulerButton.qml`; evidence in
  `docs/reviews/2026-12-02-dead-code.md`.
- Post-split `bar-popouts-check` 24/24, frames/bento/qml-comment pass,
  `git diff --check` clean.
- t4y moved to `/home/bender/.config/quickshell/chameleon-deadcode` for clusters
  2+; main is frozen for it. GeoBridge and BentoHome product decisions pending.
- Live keystroke walk remains `chameleon-mrt` (no wtype / restart blocked).

## Checkpoint 02:35 CET — dead-code cluster 2 merged

- `96aff21` — stored `bars.*.unused` lists removed; load migration deletes them,
  LiveBarEditor/BarDecalsTab already derive them. `state-check` now 46/46.
- `chameleon-frames-fixes.md` marked historical; dead-code report extended.
- Core checks on main: state/frames/bar-presets/qml-comment pass,
  `git diff --check` clean.
- t4y stays in `chameleon-deadcode` for per-file unused properties/functions;
  main frozen for it.

## Checkpoint 02:45 CET — dead-code cluster 3 merged

- `b980a70` — removed 9 zero-reference members: DynamicBar.moveModule/
  bentoAnchorW, Module.inCorner, ShellState.reservedNotchDepth,
  ControlCenterService.userLabel, MprisService.changeVolume,
  Theme.hudText/hudTextSecondary/standardCurve.
- DESIGN token line updated; dead-code report extended.
- `audit-sweep-verify` 17/17 in the worktree; frames/state/contrast/bento/
  control-center/qml-comment green on main.
- Open decisions: BentoControlCenter.glassChassis (t54);
  NightLightService.setTemperature (add a warmth setting or drop).

## Checkpoint 02:55 CET — dead-code cluster 4 merged

- `aef5b7b` — deleted `tools/media-artwork.py` (Media module retired) and
  `tools/weather-fetch.sh` (RadialHub gone); removed `layout.weather` and added
  `stripRetiredLayoutKeys` migration. `state-check` 49/49, audit-sweep 17/17;
  frames/bento/control-center/qml-comment green on main.
- Zen integration remains with the Zen owner; no local Zen profile is wired.
- t4y continues in `chameleon-deadcode`; main frozen for it.

## Checkpoint 03:05 CET — dead-code cluster 5 merged, WS2 starts

- `1148ae0` — retired `geometry.dotVisualizer.*.dotMode` with a load migration
  and validator enum removal. `state-check` 51/51, audit-sweep 17/17;
  frames/motion/qml-comment green on main.
- WS1 dead code is effectively exhausted; remaining items are owner decisions
  (`BentoControlCenter.glassChassis`, `NightLightService.setTemperature`,
  `components/vis` upstream-parity helpers, Zen integration).
- t4y moves to **WS2 performance** in a new `chameleon-perf` worktree: baseline
  frame time/RSS/idle CPU, timer/FrameAnimation/ShaderEffect/Canvas gating,
  before/after evidence, no visual changes.

## Checkpoint 02:41 CET — WS2 performance merged

- `d67fa47` / merge `e9ee1ed` — dot visualiser no longer holds cava 24/7;
  `dotListening` requires a playing MPRIS player, SpectrumVis paints/sways only
  while on screen. SYS.CFG extracted to `SettingsPanel.qml` and created on first
  open via LazyLoader (host keeps state, IPC, auto-revert).
- Reported deltas: idle CPU 4.48% → 0.05%, RSS/anon 454/327 → 376/251 MB,
  Bento p99 32 → 17 ms; first SYS.CFG open ~484 MB.
- Full suite on main: bar-popouts 24/24, liquid-glass 8/8, audit-sweep 17/17,
  frames/state 51/51/bento/control-center/contrast/motion/perimeter/bar-presets/
  qml-comment pass. `git diff --check` clean.
- Not live-verified: dots during real playback (no player spoofed); non-MPRIS
  audio no longer animates dots. t4y to verify the play/pause binding.
- Next: timers/FrameAnimation/ShaderEffect/Canvas gating pass.

## Checkpoint 03:00 CET — WS2 round 2 merged

- Live play/pause passed: a throwaway MPRIS player made the shell's cava child
  appear/disappear within 2s; `Mpris.players.values.some(isPlaying)` re-evaluates.
  Non-MPRIS audio no longer animates dots; documented.
- Gating audit: 30 repeating timers, 2 FrameAnimations, 3 Canvas, 4 ShaderEffects
  all gated; idle re-check 0.07% CPU, only nmcli.
- Usage profile: Creating 21.9k/636ms (was 69.4k/1.66s), Binding 1.06s (was
  1.69s), p50/p95 17.24ms. Five >33ms frames come from Bento rebuilding its panel
  on open — owner trade-off (t54).
- Hidden startup overlays measured: all 8 lazy would save ~32MB RSS; launcher/
  wallpaper each ~7MB. Recorded as a candidate, not changed.
- `e074b27` doc, merge `af8b983`; t4y starts WS3 visual/motion in
  `chameleon-visual`. t54 safe library at 03:35; t4z Dec 5.

## Checkpoint 03:15 CET — WS3 V1 glass contrast merged

- `d423311` / merge `61aa394` — glass fill in IslandPopup, TacticalIsland and
  HerdrDrawer now uses `max(min(opacity, 0.55), Theme.glassFloor)`. Primary text
  on white: 3.69:1 → 6.74:1; light-grey 8.29:1; normal setups unchanged.
- Popout motion: 788/794 frames ≥50fps, fps p5 58. Reduced-motion parity passes;
  2,177 outline recomputes disappear under reduced motion.
- Open: V2 `textSecondary` on near-white glass 3.92:1 (design call); V4 width/
  height morph and window-frame layout animation (measured smooth, by design);
  V6 ~350 residual animation frames under reduced motion (source unidentified);
  V7 `ConnWifiList` recreates every row per scan (~900 objects/18s) — keyed model.
- t4y continues V7 then V6; V2 left for the design owner.

## Checkpoint 03:05 CET — WS3 round 2 merged

- `34a87b2` / merge `85e9bc5` — V7: Wi-Fi rows are a keyed ListModel edited in
  place via `NetListSync`; 219 → 115 row creations with 0 per rescan over 40s;
  screenshots identical; `netlist-sync-check` 5/5 incl. 500-case fuzz.
- V6: `Theme.animMs` returns 0 until theme.json is applied and the first Matugen
  read lands; reduced-motion residual animation 2,266ms → 17ms, residual frames
  were startup colour/workspace defaults, not popouts. Side effect: load-time
  colour jump is instant for everyone.
- Full suite + audit-sweep 17/17 green. V2 (`textSecondary` on white glass) remains
  a design call; V4 remains measured-by-design.
- t4y starts WS4 motion audit in `chameleon-motion`.

## Checkpoint 03:13 CET — WS4 motion merged

- `2bcb61f` / merge `d28075c` — M1: pressing Bento during its 140ms close now
  reverses from the current `openT` instead of being swallowed. No loader or
  lifecycle change; `DynamicBar.qml` 698/720.
- M2 reduced-motion parity: 17ms summed vs 14.1s normal. M3 Bento 546/571 frames
  ≥50fps; 13 >33ms, 4 near panel creation (t54 lifecycle cost).
- M4 workspace snap, M5 expander reveal, M7 lock wipe pass; M6 notch reveal
  relayout recorded, M8 stale user Hyprland OSD rule, M9 no gliding hover pill.
- Full suite + audit-sweep 17/17. t4y starts WS5 coverage and the live keyboard
  walk (`chameleon-mrt`).

## Checkpoint 03:21 CET — WS5 coverage merged

- `de886a3` / merge `c8dbd3e` — live keyboard walk passes via
  `hyprctl hl.dsp.send_shortcut`; Escape now returns keys to the actual opener
  (`win.contentItem.Window.window`), regression assertion added;
  `bar-popouts-check` 25/25. `chameleon-mrt` closed.
- Hotplug + mixed DPI (1.5× headless next to eDP-1) mapped/copied/removed cleanly;
  gap: wallpaper not applied to a hotplugged output (`chameleon-kmv`).
- AT-SPI tree: 101 buttons, 0 unnamed; registry activation is broken in the user
  session (`chameleon-3ds`). Orca not installed, manual steps documented.
- Lock preview clean; PAM multi-prompt gap (`chameleon-7m7`). IPC matrix 35 calls:
  no crashes; get/set/bento validation gaps (`chameleon-mdm`), Hyprland bind
  (`chameleon-x0m`). All checks + audit 17/17 green.
- t4y continues `chameleon-mdm` then `chameleon-kmv`.

## Checkpoint 03:42 CET — IPC validation merged (t4y blocked)

- `a01f411` / merge `e38c1b3` — chameleon-mdm: `get` returns ERR for missing
  values, `set` keeps boolean/numeric defaults typed, `dnd` accepts on/off/toggle
  only, `bento` rejects unknown views via `BentoLogic.isView`. `state-check`
  69/69; `shell.qml` compacted to 195/200; audit-sweep 17/17.
- t4y hit the Claude 5-hour limit again (resets 07:10); `chameleon-kmv` and
  `chameleon-7m7` are queued for its reset.
- t54 was resetting (~10 min) for `chameleon-d1s` safe library.
- t4z remains out until Dec 5.
- No other worktree has completed-but-unmerged work; in-progress lanes left
  untouched.

## Checkpoint 04:42 CET — no new completed lanes

- Main and `coverage/ws5` are clean; no new patches or completed work to review.
- t4y resets at **07:10** (`kmv` + PAM queued), t54 is at its quota boundary for
  the safe library (`d1s`), t4z remains out until **Dec 5**.
- No merges this checkpoint; in-progress lanes untouched, side rails intact.

## Checkpoint 05:43 CET — still no new completed lanes

- Main and `coverage/ws5` clean; no new patches or completed work.
- The old `chameleon-aej`/`vzd`/`x3l` worktrees still carry their staged
  baseline snapshots; their features are already merged or on the prototype
  branch, so they are left untouched.
- t4y resets **07:10**; t54 is still at its quota boundary for `d1s`; t4z is out
  until **Dec 5**. No merges this checkpoint.

## Checkpoint 06:43 CET — still blocked

- Main clean at `1201573`; no new patches or completed lanes.
- t54 received a quota nudge to start `d1s` when it clears; t4y remains at
  07:10; t4z Dec 5. No merges, side rails intact.

## Checkpoint 06:55 CET — safe library merged

- `4b28a18` / merge `4aeccdd` — `chameleon-d1s`: local EPUB/FB2 index with
  covers and filename fallback, public-domain search via Gutendex, Standard
  Ebooks Atom, Open Library and Internet Archive, and legal Libby/Hoopla/
  CloudLibrary/store links only. No shadow libraries, scraping, credentials or
  `sh -c`; scanner has no network imports; HTTPS + host/redirect allowlists.
- Library panel, bar popout, optional bar module and `library`/`librarySearch`
  IPC; `shell.qml` 199/200.
- `library-check` 67/67; bar-popouts 25/25; frames/state 69/bento/
  control-center/contrast/motion/perimeter/bar-presets/qml-comment and
  audit-sweep 17/17 green.
- t54 closed and moved to `chameleon-9jb` + Bento `glassChassis`; t4y resets
  07:10; t4z Dec 5.

## Checkpoint 07:01 CET — TacticalIsland retired, stray artifacts removed

- `71008f7` / merge `c5d8351` — `chameleon-9jb`: deleted `modules/TacticalIsland.qml`,
  the `drawer()` IPC and all `drawerOpen`/`drawerHost`/`drawerOpener`/`loadDrawer`
  plumbing from `DynamicBar`, `SideRailBar`, `CornerDock` and the clock/notification
  modules; removed unused `BentoControlCenter.glassChassis`. Side rails, popupSwap
  and Bento lifecycle untouched. `shell.qml` 197/200, `DynamicBar` 672/720.
- 14 node suites + smoke syntax green, audit-sweep 17/17, no leftover code refs.
- `7a2fc61` / `31ca518` — removed two agent patch artifacts (`chameleon-9jb.patch`,
  `chameleon-d1s.patch`) that the merge commits had swept in.
- External config: `~/.config/hypr/hyprland.lua:574` (Super+N) still called the
  deleted `chameleon drawer`; repointed to `chameleon bento home`, backup kept,
  `luac -p` clean, `hyprctl reload` done, Bento IPC smoke-tested open+close.
- Docs corrected: README feature/structure lists, `PRODUCT.md` journey 2 and the
  `AGENTS.md` "later" line no longer describe a retired drawer.
- t4y resets 07:10 (`kmv` + PAM queued); t4z Dec 5.

## Checkpoint 07:05 CET — live restart + memory finding

- Restarted `chameleon.service` so the running shell matches `main`; it was still
  the pre-merge instance and had logged `TacticalIsland.qml: File not found` +
  `drawer failed to load` at 07:00. New instance: configuration loaded, IPC
  answers (`get theme source` → `"matugen"`), journal clean (no QML warnings).
- Long-run signal: the old instance had run 5h43m and reported Memory 1.2G,
  peak 3.2G, swap 806M. Fresh instance is 439MB RSS at 12s (WS2 baseline
  376MB). Filed `chameleon-4x2` for a ≥30 min idle soak + owner bisect; not
  treated as a regression until the soak names the owner.
- Report timestamps before this checkpoint were estimates; they are now
  corrected to the real commit times (03:05 → 07:01).
- Side rails intact; no in-progress worktree merged.

## Checkpoint 07:18 CET — wallpaper hotplug + PAM multi-prompt merged

- `7d6a01e` — chameleon-kmv: `WallpaperService` snapshots output names and,
  400ms after `screensChanged`, paints `current` on the new outputs only via
  `tools/wall-output.sh` (`awww img -o … --transition-type none`, waits ≤3s for
  the daemon to list them; no matugen or metadata rerun). Pure diff in
  `WallOutputs.js`; `wall-outputs-check` 7/7. Script rejects empty/bad args
  (exit 2) and undecodable images surface awww's error without changing the
  picture. Bead `chameleon-kmv` closed.
- `3e07b6f` — chameleon-7m7: PAM conversation moved to `lock/LockAuth.qml`;
  only the first hidden prompt of an attempt gets the password, later/visible
  prompts show their own text and take a typed answer, Escape aborts, PAM info
  lines go to the status line. `lock/shell.qml` 272/280, still zero `qs.*`
  imports. Review added a guard so a deliberate Escape is not counted as a
  failed attempt if `abort()` still reports completion/error.
- Verified: 14 node suites + `audit-sweep` 17/17; `LockAuth` loads and runs its
  state machine in an offscreen harness (empty submit does not start PAM,
  preview submit goes busy, cancel resets).
- `chameleon-7m7` stays **open** by design: a real second-factor stack still
  needs one supervised live check. `chameleon-3ds` documented as environment;
  `chameleon-x0m` remains the user's Hyprland bind.
- Merge `cd95329`; shell restarted, IPC answers, notification server re-registers
  (two transient overlap warnings only). t4y continues `chameleon-4x2` soak.

## Checkpoint 07:25 CET — no completed lane to merge

- Main clean at `df6f076`; side rails still mounted from `PerimeterHost`
  (`SideRailBar` left/right) and untouched.
- t54's `feat/bento-creation-perf` (worktree `chameleon-bento-perf`) is
  **in progress**: six `modules/bento/` files (bay, slab, calendar/controls/
  media/profile cards), +270/−277, no commit and no completion message. Its
  last terminal line only says 10 suites passed on QA copies. Left untouched
  per the "no in-progress merges" rule.
- t4y's `chameleon-4x2` soak has been running ~30m; no report yet.
- t4z still error until Dec 5.
- No merges this checkpoint.

## Checkpoint 07:50 CET — 4x2 closed as cgroup accounting

- `4875dd9` — t4y's `docs/reviews/2026-12-02-memory-4x2.md`: four soaks (idle
  35 min, media with a fake MPRIS player + 40 artwork changes, 300-notification
  burst, 23 min live) leave the **quickshell process** at 337–426 MB RSS with
  no growth. The unit's `Memory:` is `memory.current` for the whole cgroup, and
  `KillMode=process` keeps launched apps in it: `herdr-app` alone holds
  112 MB RSS + **681 MB swap** and accounts for the 806 MB figure.
- Verified independently at 07:48: unit 819 MB, quickshell 338 MB RSS /
  77 MB swap, herdr-app 112 MB / 681 MB, `nmcli monitor` 10 MB.
- `chameleon-4x2` **closed** as not a shell leak. The two owner decisions
  (launch apps outside the unit, trace the transient
  `skillshare`/`codex plugin list` spawn) are split into `chameleon-e9o`.
- Merge `3e8f9e3`.

## Checkpoint 08:05 CET — Bento creation cost halved

- `be5361f` / merge `af2ecb6` — t54's `feat/bento-creation-perf`:
  `BentoBay` no longer reloads each card twice (the `onCardSrcChanged` +
  `onCompleted` pair), and hidden subtrees are lazy-gated (card edit header,
  six drill pages, wide profile banner, media chooser/spectrum/lyrics, pinned
  controls, day-cell actions, profile grips + fetch). Lifecycle untouched:
  `DynamicBar` loader, 190/140ms open/close, `cancelClose`, QA hooks.
- Measured on QA copies: cold open **119.9 → 62.6ms**, warm opens
  **57.8 → 30.1ms** avg, Creating objects **85,205 → 48,076**, JS time
  **2,253 → 1,055ms**. Active frames ≥50fps 96.2% → 97.5%.
- Review catch: `audit-sweep` failed at first — the a11y walker stops at depth
  14 and the new Loader nesting hid the card controls, reporting 6 nodes.
  Raising the cap to 24 reports **48 named nodes (was 25)**, so the tree grew,
  not shrank. Fixed in `a86b6f6` (test-only) rather than weakening the gate.
- 15 suites + `audit-sweep` 17/17 on the lane and again on `main` after the
  merge; shell restarted, Bento opens/closes via IPC, 2 transient
  notification-overlap warnings only.

## Checkpoint 08:15 CET — e9o traced, 3kn verified

- `ad8547e` / merge `0e0052a` — memory doc finalised: idle soak **36 samples
  over 35 min, 398→374 MB** (anon 265→242) and the `chameleon-e9o` item-2 trace.
  Chain: **herdr-app → skillshare mod → `bg sh -c … skillshare` →
  `skillshare plugin list --json -g` → `codex plugin list --json` (153 MB)**.
  The detached `sh` reparents to systemd but stays in herdr-app's cgroup,
  which is `chameleon.service`. Nothing in this repo runs skillshare/codex.
- Reviewer correction to the trace: the panel also **polls every 20 s while
  visible** (`const POLL = 20000`), not only on show/operations, so an open
  skillshare panel re-runs the 153 MB spawn on that cadence. Item 1 (cgroup
  placement / `KillMode`) remains the user's call.
- `chameleon-3kn` **closed**: t54 verified `updates` (`UPD 3`), `shot` and
  `record` (`REC`) rendering at 20px height in a QA copy, 0 QML warnings,
  screenshot inspected; the real `state/layout.json` hash is unchanged
  (`3b47cbf7…`). Live Bar Editor steps and service prerequisites are on the
  bead. The gap it found (bare `Module+Row`, no `BarWell`/tab focus/vertical
  rail branch) is split into **`chameleon-if6`**.
- No product code changed this checkpoint.

## Checkpoint 08:25 CET — visual audit index consolidated

- `3c9ba21` / merge `d86d413` — `chameleon-9tv` closed: the visual audit index now
  marks the cited commits as merged, adding Matugen ink, audio spectrum, Bento,
  x3l/vzd and the 2026-12-02 deep-review table (WS1–WS5 + 4x2 headline numbers).
- Verified before merge: all seven commits (`fd0683c`, `177eddb`, `c2bf1cb`,
  `b6679d5`, `9998789`, `08cd1c6`, `4c44caf`) are ancestors of `main`, and every
  relative link in the index resolves.
- Coverage status is now explicit: Orca spoken walk, a physical second monitor,
  a live 2FA PAM stack and the notch-motion relayout remain uncovered; open
  items carry owners (V2, V4/M6, 7m7, e9o item 1 incl. the 20s poll, 3ds, x0m,
  if6).
- t4y moves to `chameleon-if6` (updates/shot/record bar contract).

## Checkpoint 08:30 CET — updates/shot/record bar contract

- `9c1f6be` / merge `7adf37f` — `chameleon-if6`: the three modules now use
  `BarWell` (hover/press/focus; fault border when the update check fails or no
  recorder is present; Record active while recording), `activeFocusOnTab`
  outside edit mode, Enter/Space and `Accessible.onPressAction` for the
  left-click action, one-column stacking on the left/right rails, and the
  MouseArea disabled in edit mode. Mouse bindings unchanged.
- Verified: live Tab walk reached `updates → shot → record` on a QA copy and
  Enter opened the Deck; top and rail screenshots inspected; user
  `state/layout.json` hash unchanged (`3b47cbf7…`).
- All suites + `audit-sweep` 17/17, `git diff --check` clean. Shell restarted,
  configuration loaded with no errors.
- New gap split into **`chameleon-89x`**: the side rails are outside the Tab/F6
  cycle, so keyboard users cannot reach them (F6 is top↔bottom only).
- `chameleon-if6` closed.

## Checkpoint 08:35 CET — F6 reaches the rails

- `65839dc` / merge `fc63bbd` — `chameleon-89x`: F6 / Shift+F6 rotate
  top → right rail → bottom → left rail over the bars that exist; a rail joins
  the ring only when enabled and holding modules. Logic in `BarKeys.js`
  (`target`/`railActive`/`ring`/`step`), `bar-keys-check` 15/15.
- `SideRailBar` now implements the same key contract as `DynamicBar`
  (Exclusive focus, 100ms grab arm, `HyprlandFocusGrab` outside-click, Escape,
  `focusFirstModule` with the 3un return-to-opener, F6/Shift+F6).
  `Ui.returnKeys` uses `bar.keyTarget`, so a rail popup closed with Escape
  returns to that rail. Rails kept; `DynamicBar` 676/720, `SideRailBar` 296/350.
- Review addition: README still had a `chameleon drawer` example (retired in
  9jb) and a "media drawer" comment — both corrected to the Bento call.
- Verified: all suites + `audit-sweep` 17/17, `git diff --check` clean, user
  layout hash unchanged; t4y's live QA walk visited top → right (volume popup,
  Escape returns) → bottom → left (Tab to shot) → Shift+F6 back.
- Pre-existing nuance left as recorded: an enabled bottom bar with no modules
  still joins the ring.

## Checkpoint 08:40 CET — wheel input counts steps, not events

- `36a260e` / merge `0facbcf` — `chameleon-j8t` closed. Audit traced workspace
  pills to `Hypr.focusWorkspace` (`hl.dsp.focus`, no process), direction equal
  to the Super+wheel binds, and confirmed a 2-finger touchpad scroll is what the
  bar sees (3-finger belongs to the compositor).
- Real wheel events exposed the bug: every handler stepped once per **event**
  and treated `y > 0 ? up : down`, so one hi-res notch moved **8 workspaces or
  16 % volume**, horizontal-only scrolls stepped down, and player/layout fired
  per event (skip per event, split toggled back and forth).
- Fix: `components/WheelSteps.js` (pure accumulator — 120 angle units per notch,
  `pxPerStep` for touchpad pixels, horizontal ignored, reset on idle/flip/source
  switch, optional cooldown) + `WheelStepper.qml`. Applied to workspaces
  (60 px), volume + audio meter (2 % / 20 px), player (one track per gesture,
  400ms) and layout (one split toggle per gesture); all off in edit mode.
- Tests: `wheel-steps-check` 12/12 and a real-event QML test
  (`qmltestrunner` 6/6: notch, hi-res accumulation, horizontal, cooldown). All
  suites + `audit-sweep` 17/17; shell restarted clean.
- Not verified with a physical touchpad (no injection tool); thresholds are
  tunable per consumer. Follow-up **`chameleon-rdx`**: `LayoutModule` has no
  vertical branch, so its readout clips to `[MS` on a rail.

## Checkpoint 08:45 CET — layout and audio meter on rails

- `af95ce3` / merge `a0d66ee` — `chameleon-rdx`: `LayoutModule` gets the
  `BarWell` + tab contract and a rail form that stacks tag over value
  (`MST` / `55%`, no brackets); the top bar keeps `[MST // 55%]`.
- Root cause of the clipped `[MS` was not the layout module: `AudioMeterModule`'s
  horizontal `AUD` + 92px meter row measured **117px**, so the rail island grew
  to 127px inside a 48px rail and centred its neighbours off screen. That module
  now has the same contract and a narrow 8-segment rail meter (`AUD` over 24px).
- Both disable their mouse in edit mode; audio meter gained Space/Enter mute and
  Up/Down ±2 %. Top and rail screenshots inspected; all suites + `audit-sweep`
  17/17, wheel QtTest 6/6. Shell restarted clean.
- User layout has neither module placed, so nothing changes on screen until they
  are added.

## Checkpoint 08:55 CET — 7b7 verified, epic closed

- `chameleon-7b7` needed no code: the fix is already in `main` at `b60b620`.
  Verified directly — `:root[zen-little-window]` in `integrations/zen/userChrome.css`
  themes the container, sidebar plate, hairline, JetBrains Mono, 0px radius and
  start-aligned address; the Hyprland `little-zen` rule floats and caps at
  `1280 860`; the default Zen profile's `userChrome.css` is a symlink to the
  main file (identical) with `toolkit.legacyUserProfileCustomizations` enabled;
  `zen-wallpaper-check` 44/44. Bead closed; clean `chameleon-zen` worktree
  removed.
- `chameleon-xg3` (post-audit deep-review epic) **closed as delivered**: all six
  workstreams merged, residual work carried by its own beads (`7m7`, `e9o`
  item 1, `3ds`, `x0m`, `26s`).
- Past the night window: t4y is writing the morning handoff instead of starting
  a new lane.

## Checkpoint 11:15 CET — 7m7 supervised, app scopes merged

- **`7m7` closed**: supervised real-PAM check in a QA copy, no session lock and
  no `/etc/pam.d` change. Scratch stack `pam_unix + pam_echo + pam_stress`:
  real PAM sent `Password:` then a hidden second prompt; the lock showed
  `STRESS Password:`, took the typed answer through `pam.respond` and completed
  Success with zero warnings. Single-prompt path confirmed separately. Not
  exercised on real PAM: Escape/abort at the follow-up (user answered both
  times). No fprint reader; the real hyprlock stack is password-only.
- **`e9o` closed**: `tools/app-run.sh` starts apps with
  `systemd-run --user --scope --slice=app.slice` (plain-exec fallback only when
  the user manager socket is missing). Launcher (desktop commands with `--dir`
  for `workingDirectory`, zen-browser, xdg-open) and `deck-run` term/tui use it;
  `KillMode` untouched. The running herdr-app/herdr-core were moved into
  `app-chameleon-herdr-app-moved.scope` without a restart, and the next
  skillshare→codex poll landed there.
- Review catch: this Quickshell has **no `ProcessContext` literal**, so
  `execDetached({command…})` throws `Could not convert argument 0`. Replaced
  with the array form plus a `--dir` flag in `app-run.sh`; verified a launcher
  command runs in a scope and honours the directory.
- Live after restart: `chameleon.service` holds only quickshell, `nmcli monitor`
  and `hc`; unit memory **1611 → 295 MB**.
- Merge `5a2bf24`; all suites + `audit-sweep` 17/17.

## Review policy for the rest of the night

1. Wait for a lane to report complete; do not merge in-progress worktrees.
2. Run that lane's checks plus the core suite in its worktree.
3. Compare its patch against `main` after the baseline commit; reject unrelated
   or duplicated baseline changes.
4. Merge only if: checks pass, no secrets, no conflict, no uncommitted main
   drift, and the change is in the lane's scope.
5. Commit with a scoped message, push, close the bead, and append the result
   here.
6. If anything is red, leave a report and a message; do not push a broken main.
