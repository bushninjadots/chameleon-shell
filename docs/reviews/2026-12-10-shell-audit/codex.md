# Codex audit findings

Read-only review of the assigned services, IPC, tools, lock flow, wallpaper pipeline, and idle/polling behavior. Static QML lint and shell/Python syntax checks were run; lint's broad unresolved `qs.*`/unqualified warnings were excluded. No live overlays or service restarts were used.

### C-001 Wallpaper picker claims an image was applied before the apply job finishes
- Area / file: `modules/wallpaper/InkplateStage.qml:117-122`
- Severity: P1
- Kind: bug
- Evidence: `applyCurrent()` calls `WallpaperService.apply()` and immediately calls `_finishApplied()`, which updates the saved output preferences and displays “Set on…”. `WallpaperService.apply()` queues an asynchronous `apply-wallpaper.sh` job; `WallpaperApply.qml` emits `studioApplyFinished` after completion and indicates failure/supersession. InkplateStage has no handler for that completion signal. A failed or superseded job can therefore be presented as a successful apply and saved as the output's current wallpaper.
- Fix: Carry a request ID through `WallpaperService.apply()` and update InkplateStage's status/output preferences only for the matching successful completion. Show failure or superseded status otherwise. Files: `modules/wallpaper/InkplateStage.qml`, potentially `services/WallpaperService.qml`; small change.

### C-002 Wallpaper color cache can be corrupted by concurrent index runs
- Area / file: `tools/wall-index.sh:10-11, 21-33`; callers `services/WallpaperService.qml:139-143`, `services/WallpaperStudioService.qml:197-204`
- Severity: P1
- Kind: bug
- Evidence: The switcher and Studio can start `wall-index.sh` independently against the same `~/.cache/chameleon/wallpapers.tsv`. The script has no inter-process lock, both runs rewrite the same fixed `$CACHE.tmp`, and then both append directly to the shared cache before a final shared rewrite. Concurrent scans can overwrite a temp file or replace the cache with a snapshot that omits rows produced by the other run; this can leave color sorting/index results incomplete until another reindex.
- Fix: Serialize all index runs with a cache-scoped `flock` (and use a unique temp file plus atomic replacement for every cache update), or route callers through one shared indexing service. Files: `tools/wall-index.sh` and optionally `services/WallpaperService.qml` / `services/WallpaperStudioService.qml`; small-to-medium change.

### C-003 Studio refresh reports indexing success even when indexer or thumbnail generation fails
- Area / file: `services/WallpaperStudioService.qml:197-204`
- Severity: P2
- Kind: bug
- Evidence: `runIndex()` invokes both scripts through inline Python `subprocess.run(..., check=False)` and unconditionally prints “Wallpaper index & thumbs updated”. The Python process exits successfully even if either script fails, so `_finishJob()` receives success and the UI reports an updated index. This also embeds Python orchestration in QML instead of using a checked-in tool script.
- Fix: Replace the inline `python3 -c` with a small `tools/wall-refresh.sh` (or `.py`) that runs both commands and propagates failure, then display success only when its exit status is zero. Files: `services/WallpaperStudioService.qml`, new `tools/wall-refresh.sh` (or `.py`); small change.

### C-004 Reindex requests are dropped while the color indexer is already running
- Area / file: `services/WallpaperService.qml:139-143`
- Severity: P2
- Kind: bug
- Evidence: `index()` returns immediately when `indexer.running` is true and records no pending request. If the wallpaper directory changes during an index run, the follow-up scan calls `index()` but that request is discarded; the current run's initial file listing does not include newly added/changed files. Those images remain without color data until a later index trigger.
- Fix: Set an `indexPending` flag when `index()` is called during an active run, then launch one fresh run after `onExited` if the flag was set. Files: `services/WallpaperService.qml`; small change.

### C-005 Offline Herdr machine list refresh timer never refreshes
- Area / file: `services/HerdrService.qml:188-193, 298-311`
- Severity: P2
- Kind: bug
- Evidence: `poll()` starts `offlineProc` once and starts `offlinePoll`; the timer has a 15-second interval but no `onTriggered` handler. `offlineMachines` is populated only by `offlineProc`, and `HerdrWorkspacesView.qml:37` reads that property, so the list can remain stale for the full time the panel stays open.
- Fix: On timer trigger, start `offlineProc` when the service is active and not in demo mode, guarding against an already-running process. File: `services/HerdrService.qml`; small change.

### C-006 Timer and stopwatch edits made during startup load are discarded
- Area / file: `services/TimeService.qml:25-28, 43-52, 115-126`
- Severity: P2
- Kind: bug
- Evidence: `_commit()` marks any pre-load edit as pending. `onLoaded` merges pending notes, but unconditionally replaces `timers` and `stopwatch` with the loaded file values. A timer or stopwatch action before `time.json` finishes loading is therefore overwritten; the subsequent save persists the loaded values, not the user's action.
- Fix: Preserve pre-load timer and stopwatch values when merging the loaded state, or disable those actions until `_loaded` is true. File: `services/TimeService.qml`; small change. This is in Claude's active TimeService feature area, so coordinate before assigning implementation.

## Checks and boundaries

- `bash -n tools/*.sh` passed.
- Python AST parsing passed for all 21 `tools/*.py` files.
- QML lint ran across 80 files; its broad unresolved `qs.*` and unqualified-property warnings were not treated as semantic findings.
- `shellcheck` is not installed. No live UI or service restart was used.
- No shell source files were edited; only this audit report was created.
