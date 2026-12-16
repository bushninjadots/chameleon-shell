# Post-implementation verification and workload matrix

Scope: audit/critical-fixes, PR #6. Preserve the existing bar designs, presets, profile names and interaction contracts. This is a verification plan, not a record of passed live tests.

## Required portable checks

Run in a separate checkout with Node 22 and Python 3. The CI workflow requires deterministic PASS results even when a check also fails on main. The differential tier records other failures without calling them environmental until classified.

```sh
node tools/audit-contract-check.mjs
node tools/process-safety-check.mjs
node tools/state-check.mjs
node tools/state-revert-check.mjs
node tools/edit-journal-check.mjs
node tools/geometry-check.mjs
node tools/contrast-check.mjs
node tools/zen-profile-check.mjs
```

The signal test creates its own disposable child. It must never target a desktop application. Unsupported pidfd delivery is explicitly skipped only after checking refusal. Real lock tests require an isolated compositor and a recovery TTY.

## Workload ownership and profile policy

| Workload | Ownership / trigger | Existing policy and evidence needed |
|---|---|---|
| Basic CPU, memory, temperature | SystemStats users | Demand-gated, scaled 2s interval; check idle subprocess count |
| Detailed telemetry and histories | SystemStats detailUsers | Scaled 4s probe and 2s samples; reset history on interval change or gaps; verify close/reopen |
| Process table | ProcessService, task manager visibility | Identity-preserving PID scan; benchmark 100/500/2000 processes and model updates before tuning |
| Window snapshots | Hypr / WindowQuery | Demand and debounce; reject stale snapshots; measure focus/title/resize bursts before splitting focus/list demand |
| Weather, updates, Git, Herdr | Respective service owners | Cache age, current request identity and demand; scaled intervals/backoff; exercise missing network and repeated opens |
| Local activity | SystemActivityService | User-controlled tracking and optional app attribution; approximate 60s sample; do not scale time accounting as an optional poll |
| AppImage registrations | AppCatalog | Consent and launcher-open throttle; bounded archive work and partial scan report |
| Wallpaper scan, index, previews | WallpaperService / WallpaperApply | Coalesce optional jobs, serialize palette generation and committed applies; measure first open and cold startup |
| DBus, MPRIS, PipeWire, UPower | Service demand and native subscriptions | Inventory live objects and stream consumers; do not disable essential controls or notifications |
| Shaders, particles, media effects | Surface visibility and context flags | Gaming/Battery reduced motion and optional effects; measure GPU and wakeups when hidden |
| Lock and essential input | Lock owner, compositor | Never weaken security or responsiveness for a performance profile |

Profile names remain Off, Auto, Gaming, Focus, Battery, Coding, Music and Presentation. Off/normal, Coding and Music use 1× optional intervals; Focus/Presentation 1.5×; Gaming 2×; Battery 3×. Auto selects an existing context.

## Real-desktop acceptance matrix

Capture comparable before/after sessions on the target AMD/Mesa machine. Record versions, monitors, scaling, active profile, workload and time window. Use at least 60 seconds of idle sampling and repeated identical interaction sequences; record median and tail frame times, CPU, RSS/PSS, wakeups and relevant process counts. Do not equate fewer polls with verified lower GPU use.

| Area | Acceptance scenario |
|---|---|
| C01/C11 lock | isolated PAM success/failure, crash before/after secure, missing/failed fallback, repeated requests, monitor hotplug, private screenshot cleanup; no false successful unlock |
| C02–C04 state | invalid and newer schema, all preset IDs, pending local write plus external domain edit, missing/unwritable domain, simultaneous snapshots, interrupted recovery; never overwrite invalid input without recovery |
| C05/C19 cache | offline city/unit switch and A→B→A, repeated opens, update failure, stale Git data, forced refresh |
| C06/C16 process | disposable-child signal and refusal tests, unauthorized/unavailable identities, 100/500/2000-process benchmark |
| C07/C20 AppImage | renamed script, corrupt ELF/archive, huge PNG dimensions, missing decoder, non-owned/non-executable file, partial scan, old registrations preserved |
| C08/C09/C29–C31 dashboard | 1280×720 and 1366×768 at 100–150%, edit below fold, keyboard move/undo, text input and Escape, draft retention and demand counts |
| C10/C21 activity | lock/idle/suspend, midnight/DST/clock changes, disabled tracking, confirmed erase, orderly and abrupt exit; distinguish estimates from Git counts |
| C12/C13 CI/search | required test fails both on base/head; dynamic controls, unavailable search target, lazy page, keyboard and close-mid-jump |
| C14 compositor | current target Lua and supported legacy backend, alias migration, special workspace, restart, invalid reply and saved option parity |
| C15 theme | consumer-schema failure, download failure, duplicate names, invalid color/metrics, canceled import |
| C17/C18/C22–C26 performance | profile interval history labels, event storm counts, startup probes and first frame, rapid wallpaper changes, equality writes and component ownership |
| C27/C28/C34 settings | visible meaning and scope, keyboard focus, readable labels, first-run steps, 100/125/150/200% scaling |
| C32/C33 visuals | light/dark/busy wallpaper, composed contrast, focus/warning roles, hidden shader clock, zero duration, interrupted animation, frame-time tails |

## Boundaries and outstanding evidence

Source fixes do not prove these scenarios pass. The audit still requires real-desktop measurements, compositor/PAM verification, accessibility inspection, rendered contrast, and a complete QML runtime pass. Do not mark C16, C17, C22, C23, C26, C32 or C33 closed merely because source changes or a workload inventory exist. Multi-domain recovery stages and validates state but individual filesystem writes are not a crash-atomic transaction. Further architectural extraction should follow measured boundaries, not arbitrary line counts. DynamicBar and the existing bar designs remain protected.
