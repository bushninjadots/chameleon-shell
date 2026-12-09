# Ryoku-inspired handover — resilience, evidence, contracts

**Date:** 2026-12-09 · **Tree:** `main` + dirty working tree (wallpaper-studio work in progress)
**Scope:** what to borrow from `Ryoku-dev/ryoku`, translated into Chameleon work. No visual redesign.
**Read first:** `AGENTS.md`, `ARCHITECTURE.md`, `DESIGN.md`, `PRODUCT.md`, then
`docs/reviews/2026-12-04-full-audit.md`, `2026-12-05-round2-index.md`, `2026-12-08-full-audit/PLAN.md`.
This report adds to those; it does not replace their fix queues.

> **Working tree warning.** 19 files are modified (mostly `modules/wallpaper/*`, `WallpaperStudioService`,
> `RuntimeCustomizer`, `ThemeTab`, `state/StateDiff.js`) and `design/generated*.png` are untracked.
> Treat all of it as another agent's live work: do not revert, reformat or "clean" it. The only file this
> report adds is itself. `tools/state-revert-check.mjs` is untracked and is the test for the revert engine
> below — commit it with W3 rather than rewriting it.
>
> **Status update, later the same day.** The resilience layer landed in HEAD while this was being written:
> `services/state/Invariants.js`, `services/StateDoctor.qml`, `tools/chameleon-doctor.mjs`,
> `tools/state-snapshot.sh`, `tools/lint-contract.mjs` (+ `smoke.sh --static`), and
> `EditJournal.js` / `EditSession.qml` / `PresetApply.js` with `ShellState.beginEditSession/revertSession`.
> **W1 and W3 are done; W2 is done except `modules/SafeBar.qml` and the `shell.qml` safe-mode gate;
> W4 and W5 are still open.** Run `git log --oneline -10` and `bd ready` before starting anything below —
> the gap list in this document is the state at writing time, not now.

---

## Goal of next session

Land the **resilience and evidence layer**: a green contract gate, a safe-mode recovery path, editor
session undo, and measured preset costs. Three outcomes, in this order:

1. A change can no longer silently break a rule or a state invariant.
2. A bad preset or hand-edited state can be undone from inside the shell, not by SSH.
3. "Quiet vs cockpit" has a number attached (idle CPU, wakeups) that a user can see before switching.

Not in scope: a daemon, a restart-on-switch, a plugin store, per-app theming, a visual pass.

---

## Verdict

Ryoku's most useful lesson is not a widget. It is that **the UI is disposable and the state is not**:
one owner for state, a safe fallback when a surface fails, a generated index instead of a static registry,
and a measured cost per look. Chameleon already matches Ryoku on most of the *component* decisions; the
gap is in the *operational* layer — proof, fallback, undo.

Do **not** copy Ryoku's restart-on-switch. Chameleon's promise is live morphing; the right translation is
"live for values, reload for structure", plus a safety net around both.

---

## State of play

### Already aligned — do not rebuild

| Capability | Chameleon today | Ryoku equivalent |
|---|---|---|
| Single writer, debounced atomic saves | `services/ShellState.qml` (`dir`, `saveDebounceMs: 200`, `StateFile` with `atomicWrites`) | `ryoku-shell` is the sole writer of `shell.json` |
| Explicit type validation on IPC | `services/state/StateValidator.js` (`checkPath`, `checkValue`, `checkIpcType`) used by `shell.qml:24` | daemon validates intents |
| Failed module never vanishes silently | `modules/bar/BarModuleSlot.qml:35,86,105` — amber `[!]` tag on `Loader.Error` | `BarProducts.markBroken` → Sumi fallback |
| Failed popup clears cleanly | `modules/island/IslandPopupHost.qml:76` | generic host hides a failed contribution |
| Corrupt state falls back to defaults | `services/ShellState.qml:342–346` (`onLoadFailed`) | missing key → shipped default |
| Precise 10 s risky-change revert | `modules/RuntimeCustomizer.qml:35–70` + `state/StateDiff.js:50` (`revertChange`) | draft/rebaseline save flow |
| Escape hatch | `ShellState.resetSafe()` + `chameleon resetSafe` (`shell.qml:163`) | `ryoku doctor`, `ryoku recovery` |
| Lazy heavy surfaces | `LazyLoader` in `shell.qml`; SYS.CFG built on first open (2026-12-02 perf) | settings windows loaded on first use |
| Runtime surface smoke | `tools/smoke.sh` opens every IPC surface, greps the log | lab checks per contribution |
| Measured idle cost | `docs/reviews/2026-12-02-performance.md` (4.48 % → 0.05 %) | `bin/ryoku-dev-perf-baseline` |

### Real gaps (status at writing time)

1. **[DONE]** **Contract gate.** `tools/lint-contract.mjs` + `contract-baseline.json` + `smoke.sh --static` landed
   after this section was written. Verify it is green before building on it.
2. **[PARTIAL]** **Safe mode.** State falls back to defaults, and `StateDoctor` now raises a fatal finding, but
   there is still no `modules/SafeBar.qml` and no `shell.qml` gate: a valid state with a hostile value
   (bar `height: 0`, `opacity: 0.05`, a preset with a NaN geometry) still needs `chameleon resetSafe`.
3. **[DONE]** **Good-state snapshot.** `tools/state-snapshot.sh` + `StateDoctor.snapshot()` keep
   `state/snapshots/good-1..5` after a stable boot.
4. **[DONE]** **Editor session undo.** `EditJournal.js` / `EditSession.qml` + `ShellState.beginEditSession`,
   `revertSession`, `sessionChanges` are in. The remaining work is only the visible `REVERT SESSION` action
   in `RuntimeCustomizer`.
5. **[OPEN]** **No repeatable perf measurement or cost label.** The one measurement is a review document. The
   preset gallery shows no cost, so "dense" is sold on looks alone.
6. **[OPEN]** **Presets stop at shell state.** `presets/*.json` carry only `name/theme/geometry/layout`; a
   "cockpit" preset cannot set Hypr gaps or blur, and if it could there is nothing to restore.
7. **[OPEN]** **IPC preset applies are unguarded.** `shell.qml:103` calls `ShellState.applyPreset()` with no
   snapshot and no revert window; only the customizer's `previewPreset()` is guarded.

---

## Workstreams

Each is independently landable. Effort: S ≤ half day, M ≤ 2 days, L > 2 days.

### W1 — Contract gate and one static command (P1, S–M)

**Why.** Every other workstream edits QML that the prose rules protect. Without a gate, the fixes drift
within a week — the audit already proved that manual review does not scale.

**Add**

- `tools/lint-contract.mjs` — dependency-free Node scanner, two modes:
  - `--staged` (default) / `--files a b c` — only files under review, so the first landing is green.
  - `--all --report` — full tree, prints counts, exits 0 (never a blocking gate).
- `tools/contract-baseline.json` — per-file violation counts, frozen from the first `--all`.
  Fail only when a count **increases**; `--update-baseline` after a green wave. This is the ratchet that
  avoids re-litigating 1,500 findings.
- `tools/smoke.sh --static` — runs the pure checks in one shot: `lint-contract --staged`, `state-check.mjs`,
  `state-revert-check.mjs`, `geometry-check.mjs`, `bar-module-contract-check.mjs`, `bar-presets-check.mjs`.
  Keep the existing runtime path untouched; `--static` must not start or stop the shell.
- `.githooks/pre-commit` — calls `node tools/lint-contract.mjs --staged`; install instructions in
  `README.md` (`git config core.hooksPath .githooks`). Do **not** install it automatically.

**Rules** (path-aware; ceilings from `ARCHITECTURE.md §2`)

| ID | Rule | Allowlist |
|---|---|---|
| R1 | File ceiling: services 350 (Hypr 420), components 250, modules 350 (DynamicBar 720), lock 280 | — |
| R2 | No `#rrggbb` outside the token pipeline | `services/Theme.qml`, `matugen/`, `presets/`, `components/shaders/`, `integrations/` |
| R3 | No `sh -c` / `bash -c` / string-built command | `tools/` only |
| R4 | No literal `font.pixelSize: <number>` | `components/shaders/`, `tools/` |
| R5 | No `JSON.parse(JSON.stringify(` | `tools/`, `*.mjs` |
| R6 | No `hyprctl` / `Quickshell.execDetached` outside the bridge | `services/Hypr.qml`, `tools/` |
| R7 | No `import Quickshell.Hyprland` in components/modules | `services/`, `shell.qml` |

**How.** Parse with regex + a tiny line-based state for comments, not a QML parser — this is a tripwire, not
a compiler. Emit `path:line  Rn  message`. Read ceilings from a table keyed by path prefix so one edit
changes both the doc and the tool. Baseline key format: `"path::Rn": count`.

**Done when.** `bash tools/smoke.sh --static` is green on `main`; a deliberately added hex literal in a
`components/` file fails `--staged` with a file:line; `--all` prints the baseline summary without failing.

**Risk.** False positives on `Theme.hueColors` consumers and generated files. Mitigate with the allowlist
above and by starting in `--staged` mode only.

---

### W2 — Safe mode, doctor, and good-state snapshots (P1, S–M)

**Why.** Ryoku's `sumiActive` gate is the difference between "this style is broken" and "this desktop is
broken". Chameleon has module-level degradation but no shell-level one, and a hand-edited `state/*.json`
can be valid JSON and still unusable.

**Add**

- `services/state/Invariants.js` — pure, unit-testable (`check(domains) -> findings[]`). Rules:
  bar `height` 24–60, `opacity` 0.2–1.0, `cornerRadius` 0–32, `width > 0`, every geometry number finite,
  notch count ≤ 12, `hypr` gaps 0–40 / rounding 0–32, theme text tokens parse as colours.
  Levels: `fatal` (bar invisible / non-finite geometry) vs `warn`.
- `services/StateDoctor.qml` (`Singleton`, ≤ 120 lines) — on `ShellState.loaded` run the invariants; expose
  `fatal`, `findings`, `snapshot(label)`, `restoreGood()`, `reset()`. Start a 10 s stability timer after a
  clean load; on success write a snapshot.
- `modules/SafeBar.qml` (≤ 180 lines) — one per screen, always loadable: clock, workspaces, network, battery,
  and a `[!] SAFE MODE` hazard strip with three actions: `RESET STATE`, `RESTORE LAST GOOD`, `RELOAD`.
  It reads `Theme` only — no `ShellState.geometry`, no notch math.
- `tools/chameleon-doctor` — offline (service stopped) validation of `state/*.json`, `presets/*.json`,
  module catalog paths, and the invariants. Flags: `--check`, `--fix` (move bad file to
  `state/<file>.bad.<ts>` — the existing `.gitignore` already covers `state/*.bad.*`), `--restore`,
  `--snapshot`.
- `state/snapshots/<ts>-<label>/` — copies of the five state files. Keep 5. Add `state/snapshots/` to
  `.gitignore`.

**Change**

- `shell.qml` — `readonly property bool safeMode: Quickshell.env("CHAMELEON_SAFE") === "1" || StateDoctor.fatal`,
  `visible: !shell.safeMode` on both `DynamicBar` variants, and one `SafeBar` per screen when true.
  **Never** write state while `CHAMELEON_SAFE=1`.
- `shell.qml:103` — `preset()` takes a look snapshot before applying and returns the snapshot id; add
  `chameleon presetKeep <id>` (or a `keep` suffix) to suppress the 10 s revert. This closes gap 7 without
  changing the customizer path.
- `tools/smoke.sh` — accept `--safe` to launch with `CHAMELEON_SAFE=1` and assert the SafeBar answers IPC.

**How.** Invariants run on the *merged* domains, after load, not on disk — so a bad preset is caught even
when the file is fine. Snapshot writes are plain `cp` through a `Process` with argv arrays (no `sh -c`),
or `FileView` copies if simpler. Restore stops the service, swaps files atomically, starts it; from inside
the shell, restore calls `ShellState.reset` per domain and reloads the runtime instead of restarting.

**Done when.** Setting `geometry.bars.top.height` to `2` via IPC puts the shell into safe mode on next boot
and the SafeBar's `RESTORE LAST GOOD` brings the previous layout back; `chameleon-doctor --check` exits 1 on
that state file and 0 after `--fix`; the normal boot writes one snapshot.

**Risk.** Safe mode that triggers on a cosmetic warning is worse than none. Keep `fatal` to the four rules
that make the bar unreachable; everything else stays `warn` and only appears in the doctor.

---

### W3 — Editor session undo (P2, S)

**Why.** The 10 s revert protects against a bad preset; it does not protect a 30-minute SYS.CFG session from
its own last five edits. Ryoku's Bar Studio solves this with an explicit draft; Chameleon can get the same
outcome with an undo journal and keep auto-save.

**Add (in `services/ShellState.qml`)**

- `beginEditSession(id)`, `endEditSession()`, `sessionDirty`, `revertSession()`.
- Inside `set()`, when a session is active and the value actually changes, append
  `{file, path, old, had}` to `_undo`. `revertSession()` walks it backwards: `had ? set(file, path, old) :
  unset(file, path)`.
- Reuse `StateDiff.changedPaths` only for the toast count; do not build a second diff engine.

**Change**

- `modules/RuntimeCustomizer.qml` — begin the session on `Component.onCompleted`, end on destruction
  (commit, because the model is auto-save), and add a `REVERT SESSION` action beside the existing
  `AutoRevertToast`/`keep()` UI. `risky()` keeps its behaviour and marks its journal entry so
  `revert()` still undoes only that call.
- `services/state/StateDiff.js` — no rewrite; `revertChange` stays the tested primitive for `risky()`.
- `tools/state-check.mjs` — add session cases: last-write-wins, absent path becomes unset again, array leaf,
  and "revert after an external change keeps the external change" (mirror the existing `revertChange` test).

**Done when.** Open SYS.CFG, change five values across Bar/Theme/Geometry, change the wallpaper palette from
the bar, press `REVERT SESSION`: the five values return, the palette stays. `node tools/state-check.mjs`
is green.

**Risk.** Recording every `set()` grows memory in a long session. Cap the journal at 500 entries and roll
the oldest (drop the ability to undo the first edits, not the last ones).

---

### W4 — Perf baseline and visible preset cost (P2, S–M)

**Why.** The product claim is "one engine, quiet or dense". Ryoku publishes idle CPU and wakeups per style
and labels the heavy ones before you switch. Chameleon has one measurement in a review doc and no label.

**Add**

- `tools/perf-baseline.sh` — `--preset <id> --seconds 60 --json out --gate`.
  - Owns the lifecycle: stop `chameleon.service` if active, launch `qs -p`, wait for `qs ipc … show`,
    apply the preset over IPC, settle 20 s, sample 60 s.
  - Samples per second: `utime+stime` from `/proc/<pid>/stat`; `VmRSS`/`RssAnon` from `/proc/<pid>/status`;
    `voluntary_ctxt_switches` summed over `/proc/<pid>/task/*/status` (wakeups/s); children via `pgrep -P`.
  - Startup: time from spawn to the first successful IPC reply.
  - Writes a markdown row and updates `presets/cost.json`.
- `presets/cost.json` — generated only, with `_meta` (`generatedAt`, `method`, `machine`):
  `{ "<id>": { "cpuPct": 0.8, "wakeups": 120, "rssMb": 360, "tier": "light" } }`.
- `tools/perf-gate.mjs` — compares a run to thresholds and to the previous run; used by `--gate`.

**Change**

- `modules/customizer/LooksGallery.qml` — under each card's hint, show `0.8% · 120/s · 360 MB` and a muted
  `LIGHT`/`HEAVY` word. **Do not** use amber for heavy: `DESIGN.md` reserves warning for faults. Use
  `Theme.textSecondary` for the numbers and `Theme.muted` for the tier.
- `docs/reviews/2026-12-02-performance.md` — add a "method now scripted" line pointing at the tool; do not
  rewrite the historical numbers.

**Done when.** `bash tools/perf-baseline.sh --preset minimal-islands` produces a row and updates
`presets/cost.json`; the gallery shows it without a restart; `--gate` fails when a preset is over threshold.
Set thresholds after the first full run, not before.

**Risk.** Measurement noise on a busy machine. Require an idle check (load average and a shell CPU pre-sample)
and record the machine in `_meta`; never gate in CI-less environments on absolute numbers, only on deltas.

---

### W5 — Preset `system` block + restore look (P2, M)

**Why.** Presets currently morph the shell only. A convincing "cockpit" preset should also set the variables
the shell lives inside (gaps, rounding, border), and it must be reversible.

**Add**

- `presets/*.json` may carry `system`:
  ```json
  "system": {
    "hypr": { "general:gaps_in": 4, "general:gaps_out": 8, "decoration:rounding": 8 }
  }
  ```
  v1 allows **only keys already persisted by SYS.CFG's Hypr tab** (`ShellState.hypr`,
  `geometry.hyprPersist`). Arbitrary `hyprctl getoption` snapshotting is v2 — do not build it yet.
- `state/snapshots/look-<ts>.json` — the pre-apply clone `{hypr, hyprPersist, theme}`. Written by
  `ShellState.applyPresetData` before it touches anything.
- `restoreLook(id)` — re-applies the clone through `Hypr.setOptions()` and `ShellState.set()`, then
  `Hypr.refreshRuntime()`.

**Change**

- `services/ShellState.qml:270` `applyPresetData` — apply `p.system.hypr` via `Hypr.setOptions()` after the
  geometry/layout/theme blocks; skip unknown keys with a `console.warn` (the doctor reports them as warn).
- `modules/customizer/AutoRevertToast.qml` — offer `RESTORE PREVIOUS LOOK` when a look snapshot exists, next
  to `KEEP`.
- `tools/bar-presets-check.mjs` — validate `system.hypr` keys against the allowlist and that values are
  numbers/booleans.

**How.** Never rewrite `~/.config/hypr` files. `Hypr.setOptions` already writes through `hyprctl eval` /
`hyprctl keyword` (Lua and classic paths), which is exactly the boundary `AGENTS.md` asks for. The snapshot
is read from state, so no `getoption` parsing is needed for v1.

**Done when.** A test preset that sets `general:gaps_in` changes `hyprctl getoption general:gaps_in`, the
toast offers restore, and restore returns the previous value. `node tools/bar-presets-check.mjs` is green.

**Risk.** A preset that fights `perimeterManaged` gap sync. `Hypr.setOptions` already drops `gaps_out` under
perimeter management; document that in the preset schema comment and in the doctor warning.

---

### W6 — Design notes only (do not build yet)

These came out of the Ryoku reading and belong to the product backlog, not this handover:

- **Surface ownership (`owns`/`activeOwns`).** Add a `owns` array to the preset schema only when a preset
  actually ships its own notifications/OSD/dock. Until then it is a field nobody reads.
- **A single "voice" node** (clock → track → notification → recording, scroll to step pages) — a real
  minimal-islands win, but a product decision. Reference the Figma slices and
  `docs/reviews/chameleon-inspiration-brief.md`; do not start it inside an infrastructure wave.
- **One-process-per-surface / control plane.** Revisit only if the launcher, store or lock is split into its
  own `qs -c`. The prerequisite is already true: everything writes through `ShellState`. Do not build a
  daemon for a single-process shell.
- **Plugin/preset kit.** After W1 and a real `owns` consumer exist; the contract needs something to protect
  before it can be enforced usefully.

---

## Wave plan and claims

Waves 1 and 3 are already landed (see the status update); wave 2 is one file plus a gate away. Treat the
table as the full sequence and skip what HEAD already contains.

| Wave | Work | Files | Gate |
|---|---|---|---|
| 0 | File this report; create beads; run one baseline perf pass | this file, `.beads` | `bash tools/smoke.sh --static` (after W1 lands) |
| 1 | W1 contract gate | `tools/lint-contract.mjs`, `tools/contract-baseline.json`, `.githooks/pre-commit`, `tools/smoke.sh`, `README.md` | green `--static` + a deliberate failure case |
| 2 | W2 safe mode + doctor + snapshots | `services/state/Invariants.js`, `services/StateDoctor.qml`, `modules/SafeBar.qml`, `services/ShellState.qml`, `shell.qml`, `tools/chameleon-doctor`, `tools/smoke.sh`, `.gitignore` | boot with `CHAMELEON_SAFE=1`, doctor on a hostile state |
| 3 | W3 session undo | `services/ShellState.qml`, `modules/RuntimeCustomizer.qml`, `tools/state-check.mjs`, commit `tools/state-revert-check.mjs` | five edits + revert, palette preserved |
| 4 | W4 perf | `tools/perf-baseline.sh`, `tools/perf-gate.mjs`, `presets/cost.json`, `modules/customizer/LooksGallery.qml` | one full run, gallery shows cost |
| 5 | W5 preset system | `presets/*.json` (one test preset), `services/ShellState.qml`, `modules/customizer/AutoRevertToast.qml`, `tools/bar-presets-check.mjs` | gaps change and restore |

Claim each wave in Concord (workspace `/home/bender/Projects`) and a beads issue before editing. One agent
per wave; waves 1 and 4 can run in parallel, wave 3 touches `ShellState` so it must follow wave 2.

---

## Open decisions (resolve before the wave that needs them)

1. **Safe-mode trigger.** Recommend automatic on `fatal` invariants, with `CHAMELEON_SAFE=1` as an override
   and never as the only path. Alternative: env-only, which leaves the detection work for later.
2. **IPC preset revert.** Recommend arming the 10 s revert by default and adding `keep` for scripts. This
   changes scripting behaviour (`chameleon preset` currently commits); document it in `README.md` and the
   shell header comment.
3. **Snapshot retention.** Recommend 5 good-boot + 5 look snapshots, filenames timestamped, pruned oldest
   first. Alternative: time-based (keep 7 days).
4. **Perf thresholds.** Set from the first real run; suggested starting gate: default preset < 1.5 % of one
   core and < 400 wakeups/s at idle on the reference machine.
5. **`system` block scope.** Recommend Hypr options only in v1. Fonts and palette already flow through
   `theme`; adding them to `system` duplicates the source of truth.

---

## Do not do (with reasons)

- **A control-plane daemon.** Chameleon is one process; `ShellState` already gives single-writer semantics.
  A daemon is justified only after a second `qs -c` process exists.
- **Restart on preset switch.** It contradicts "live morphing, never restart". Use reload only for
  structural edits (new module key, new file) and keep values live.
- **A plugin store or kit.** Ryoku's catalogue works because its contract came first. W1 is the contract;
  the catalogue is a later product.
- **Per-app theming/Matugen templates for kitty/btop.** Out of scope for this repo's ownership; the Zen
  companion is the one exception and stays untouched.
- **Amber "heavy" labels.** `DESIGN.md` reserves `Theme.warning` for faults. Cost is data, not a fault.

---

## Skills to use

- `qt-qml` — every QML edit in W2/W3/W5; the singleton/loader patterns are the risky part.
- `qt-qml-review` — before finishing each wave, on the changed files only (not the whole tree).
- `60fps-animation` — only if the SafeBar or toast adds motion; translate to `Translate`/`opacity` and
  `Theme.animMs()`, gated on `!Theme.reducedMotion`.
- `session-handoff` — refresh this document at the end of the next session instead of writing a second one.

---

## Artifacts

- This report: `docs/reviews/2026-12-09-ryoku-inspired-handover.md`
- Prior audit queues: `docs/reviews/2026-12-04-full-audit.md`, `docs/reviews/2026-12-05-round2-index.md`,
  `docs/reviews/2026-12-08-full-audit/PLAN.md`, `PLAN.md`'s worker files when they land.
- Contract source of truth: `ARCHITECTURE.md` §2–3, `DESIGN.md`.
- Perf method and history: `docs/reviews/2026-12-02-performance.md`.
- Upstream reading: `Ryoku-dev/ryoku` (`docs/barstyles.md`, `docs/performance.md`, `docs/plugins.md`,
  `docs/development.md`), `Ryoku-dev/ryostore-revamped` (`docs/shells.md`,
  `docs/modular-subshells.md`), and `ryoku/shell/quickshell/shell/modules/bar/BarProducts.qml` if it is
  present on the branch being read.

---

## Beads to create

```bash
LINT=$(bd create "Contract gate: lint-contract + smoke --static" -t task -p 1 \
  -d "Mechanical enforcement of ARCHITECTURE.md ceilings and rules; changed-files ratchet." \
  --acceptance "bash tools/smoke.sh --static green; deliberate hex/sh-c fails --staged" --silent)

SAFE=$(bd create "Safe mode, doctor, good-state snapshots" -t task -p 1 \
  -d "Invariants + StateDoctor + SafeBar + chameleon-doctor + state/snapshots; CHAMELEON_SAFE=1." \
  --acceptance "hostile state boots SafeBar; RESTORE LAST GOOD works; doctor --fix exits 0" --silent)
bd dep add "$SAFE" "$LINT"

UNDO=$(bd create "SYS.CFG session undo" -t task -p 2 \
  -d "ShellState edit journal + revertSession; RuntimeCustomizer action; state-check cases." \
  --acceptance "five edits revert, external palette change preserved" --silent)
bd dep add "$UNDO" "$SAFE"

PERF=$(bd create "Perf baseline tool + preset cost labels" -t task -p 2 \
  -d "tools/perf-baseline.sh, presets/cost.json, LooksGallery cost row, --gate." \
  --acceptance "one run updates cost.json; gallery shows cpu/wakeups; gate fails over threshold" --silent)
bd dep add "$PERF" "$LINT"

SYSTEM=$(bd create "Preset system block (Hypr v1) + look restore" -t task -p 2 \
  -d "presets may set allowlisted Hypr options; look snapshot before apply; restore from toast." \
  --acceptance "gaps change and restore; bar-presets-check green" --silent)
bd dep add "$SYSTEM" "$SAFE"
```

Then `bd update <id> --claim` before each wave; close with the gate output in the issue notes.

---

## Validation commands

```bash
# runtime (never inside the 2026-12-08 read-only audit)
bash tools/smoke.sh                 # every surface, log grep, restores the service
bash tools/smoke.sh --safe          # after W2
bash tools/smoke.sh --static        # after W1

# pure checks
node tools/state-check.mjs
node tools/state-revert-check.mjs   # currently untracked; commit with W3
node tools/geometry-check.mjs
node tools/frames-check.mjs
node tools/bar-module-contract-check.mjs
node tools/bar-presets-check.mjs
node tools/lint-contract.mjs --staged

# recovery drills (service stopped)
tools/chameleon-doctor --check
tools/chameleon-doctor --fix
tools/chameleon-doctor --restore
CHAMELEON_SAFE=1 qs -p ~/.config/quickshell/chameleon

# perf
bash tools/perf-baseline.sh --preset minimal-islands --seconds 60 --gate
```

---

## Handoff checklist (for the next agent)

- [ ] Read `AGENTS.md`, `ARCHITECTURE.md`, `DESIGN.md`, `PRODUCT.md`, and this file.
- [ ] `git status` — confirm the wallpaper-studio work is still not yours to touch.
- [ ] `bd ready` — claim the wave you are on; do not start two waves that touch `ShellState`.
- [ ] Run `bash tools/smoke.sh --static` before editing (after W1 exists) and record the baseline.
- [ ] One wave, one gate, one report to the coordinator. No commits or pushes without authority.
