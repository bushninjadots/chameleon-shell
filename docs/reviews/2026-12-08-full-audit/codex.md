# Code audit — Chameleon services, components, bars, and overview

Read-only review of the current working tree across the assigned QML services, components, bar families, islands, overview, switcher, OSD, and their helper boundaries. Compared against the December 4 audit and December 5 round-two index. Read the latest 300 lines from the user service journal. Findings below distinguish live journal evidence from code-path conclusions. No live controls, state files, or service lifecycle were changed.

**16 findings · P0 0 · P1 9 · P2 7.** No present startup blocker was confirmed.

### MEDIA-1  [P1] MPD completion can invoke the wrong callback and stall the queue
- where: `services/MpdService.qml:39-73,105-110` (initial connection or recovery). Journal recorded an object reaching the album callback’s `slice()`, plus artist data arriving with missing fields.
- what: The runner treats `running === false` as available during completion. Its success handler sets `reachable` before reading the mutable `runner.cb`. A reachable-change subscriber can synchronously queue and start another operation, replacing the callback while the old result is still being delivered. The callback runs before the scheduled pump, so an exception also skips progressing the queue.
- why it matters: Album or artist views can stay empty, and later playback/library actions may sit behind the failed dispatch.
- fix: Keep an explicit in-flight job through stdout decoding and callback delivery. Snapshot callback and result first, validate the result shape per operation, and release/pump in a finally path. Test queuing a request directly from a reachable-change handler. **M**

### MEDIA-2  [P1] A quiet MPD connection is treated as offline every ten seconds
- where: `tools/mpd.py:24-27,331-333,379-384`, `services/MpdService.qml:133-152` (player selected, no MPD state changes).
- what: The ordinary ten-second socket timeout also applies to the blocking idle command. Timeout exits with the same code as connection loss. QML then clears reachability, waits five seconds, and runs refresh and idle again.
- why it matters: Library controls and readiness can flap while MPD is healthy, and a quiet connection periodically launches recovery helpers.
- fix: Separate long-lived idle reads from short request timeouts, retain a delivery timeout for normal commands, and distinguish transport failures from intentional idle wakeup or cancellation. **S**

### MEDIA-3  [P1] Inkform lyric clicks and line progress use the wrong timestamp field
- where: `services/media/LyricsParse.js:6-25`, `modules/music/MusicStage.qml:52-63`, `modules/music/LyricsView.qml:100-105` (a synced lyric is visible).
- what: The shared parser emits `{t, text}` while the full player reads `.time`. Line progress falls back to zero. A lyric click sends an undefined timestamp into the seek calculation, which produces NaN and is rejected by `MprisService.seekTo`.
- why it matters: Highlighting can still advance through the shared index, making the broken line seek and missing progress underline look intermittent.
- fix: Use the shared `t` field at both consumers and protect the seek entry point against non-finite timestamps. Add a parser-to-player contract check using a real LRC fixture. **S**

### WALL-1  [P1] The shell publishes a wallpaper before the renderer accepts it
- where: `services/WallpaperService.qml:261-289,330-333`, `tools/apply-wallpaper.sh:69-81` (invalid path, detached output or failed daemon).
- what: `apply()` sets `current` and `_shownWallpaper` and measures luminance before validation or successful application. The detached helper gives the service no result. A shader job that never reaches commit is dropped by its timer with the optimistic paths still installed. The helper itself publishes its persisted path after the wallpaper command.
- why it matters: Chameleon’s overview, preview bookkeeping and contrast calculations may represent an image that was never displayed. Later transitions can start from the wrong image.
- fix: Separate pending and committed wallpaper, report the helper exit to the service, and publish committed paths after acknowledgement. Make shader timeout either run a confirmed fallback or restore the last committed state. This is separate from the prior multi-output shader teardown finding. **M**

### WALL-2  [P1] The default Skwd route can fail silently and Chameleon never receives Skwd’s result
- where: `services/state/LayoutState.qml:116`, `modules/WallpaperSwitcher.qml:9-27`, `services/WallpaperService.qml:164-178,282-289,336-345` (fresh install, Skwd absent, or Skwd applies an image).
- what: The default selector immediately clears its open flag after a detached executable launch with no availability or outcome check. Skwd selections bypass Chameleon’s native apply, state and Matugen path. The current shell wallpaper still drives the overview and native new-output restore.
- why it matters: Super+W can appear to do nothing on a machine without Skwd. On a working Skwd installation, the desktop image, Chameleon palette/overview and native restore path can disagree.
- fix: Probe the selected backend and expose a native fallback with useful feedback. Add a supported Skwd state/event bridge for successful selections, and select one rendering authority for output restoration. **M**

### WALL-3  [P1] Applying a visual preset silently restores Skwd as the wallpaper picker
- where: `services/ShellState.qml:281-291`, `services/state/LayoutState.qml:116-117` (choose Chameleon, then apply a preset containing layout).
- what: Preset application reconstructs layout from defaults and the incoming preset. The restored preference list includes wallpaper transition settings but omits `wallpaperPicker` and `wallpaperStyle`. Current shipped preset files do not set the backend field.
- why it matters: Choosing a visual preset can undo the explicit Super+W backend selection and switch the native picker back to Inkplate from Classic.
- fix: Preserve both picker preferences when layout presets omit them, alongside the existing wallpaper preference keys. Cover choice, preset application and disk reload in one regression test. **S**

### WALL-4  [P1] Rapid Wallhaven filter changes can discard a save or consume an old response
- where: `services/WallhavenService.qml:51-69,145-153,181-208` (two filter changes while a helper is active).
- what: Each configuration change stops the old process and starts another with only the latest field patch. A killed save can lose the earlier field. Search mutates the sequence field on the same process, then reads that shared field from the collector, so the sequence cannot identify which launch produced the bytes.
- why it matters: The search grid or filters can jump backward, mix pages, or show an invalid-response error from a canceled request. This is a still-open instance of the prior generic stop/restart warning.
- fix: Serialize saves and merge pending setting patches. Capture immutable search generations per job, publish only the newest response, and treat canceled results separately from failures. **M**

### BAR-1  [P1] Dot visualizer effective visibility participates in a binding loop
- where: `modules/DynamicBar.qml:524-527`, `modules/bar/BarDotVisualizer.qml:19`, `components/DotVisualizer.qml:25,72-94` (single chassis with dot renderer). The journal recorded three instances at the same QML location.
- what: The host’s `visible` derives from lift/audio settling. The base renderer derives motion from effective visibility, and its motion-change handler resets lift and smoothing while the visibility calculation is settling.
- why it matters: The effect can disappear or reset at the transition where sound or pointer motion decays. Warnings also obscure other scene failures.
- fix: Use an upstream enabled/paint-demand flag that does not read mutable settling values, and maintain repaint/settling independently. Check signal → silence and reduced-motion transitions on a single bar. **S**

### OVERVIEW-1  [P1] Workspace selection changes identity when the overview model changes
- where: `modules/WorkspaceOverview.qml:23-34`, `modules/overview/canvas/CanvasOverview.qml:67,90,462-466,591-609`, `modules/overview/canvas/CanvasCard.qml:21-22` (workspace added, removed or reordered with overview open).
- what: The sorted workspace list is reactive, while selection is stored only as an index and initialized when the view opens. Insertion before the selection silently retargets it. After removal, Enter can clamp to the last row while no card is selected at the old index.
- why it matters: Enter can switch to an unintended workspace, and Shift+Arrow can move the focused window using a shifted index.
- fix: Store selection by workspace ID, derive its index, and resolve an explicit fallback if the selected ID disappears. This is the Canvas workspace selection, separate from the Herdr workspace picker in the prior audit. **S**

### MEDIA-4  [P2] Lyrics lookup failures are cached as genuine misses
- where: `tools/lyrics-fetch.py:20,29-36,93-119`, `services/LyricsService.qml:47-58` (offline, timeout, invalid response or provider error).
- what: The helper treats network errors and absent lyrics identically and caches the result for a day. The service marks the same track loaded, including parse failures, and reopening it in the same session does not retry.
- why it matters: A short network interruption can suppress lyrics for an otherwise supported track long after connectivity returns.
- fix: Distinguish authoritative missing lyrics from transient provider or transport failure in the helper protocol. Cache only the former and expose a retry path for the latter. **M**

### MEDIA-5  [P2] A paused seek can leave the shared lyric highlight stale
- where: `services/LyricsService.qml:24-30,47-65` (synced track paused, user scrubs).
- what: The service recomputes the lyric index on load or on its timer, and that timer runs only during playback. It has no position-change connection for seeks while paused.
- why it matters: The transport can show the new position with a different line still highlighted, until playback resumes.
- fix: Recompute on demand-gated position changes as well as playback ticks. Cover paused seeks in both directions. **S**

### MEDIA-6  [P2] Paging the MPD library repeatedly transfers the complete catalogue
- where: `tools/mpd.py:271-281`, `services/MpdService.qml:37-54,96-110` (large library, type in Songs search or page repeatedly).
- what: Each Songs page pulls and parses `listallinfo` before local paging. Favourites pulls it again. The same FIFO also services playback mutations, and artwork batches can occupy that FIFO.
- why it matters: List refresh and artwork work can delay play, favourite or queue actions on large or remote libraries. The UI page limit does not bound backend cost.
- fix: Cache a library index keyed by database version or use server-side filtering and paging where supported. Prioritize user mutations ahead of speculative artwork, and coalesce obsolete reads. **M**

### BAR-2  [P2] Focus eligibility can be removed before the current target gives up focus
- where: `modules/bar/WorkspacesModule.qml:193`, `modules/bar/OverflowBadge.qml:67`, `modules/bar/NotchMotionHost.qml:259` (edit mode, overflow or reveal eligibility changes while focused).
- what: Dynamic tab eligibility changes separately from focus handoff. The journal contains 53 Qt warnings about clearing `activeFocusOnTab` on the item that still owns focus. These source locations are candidates, since the journal warning has no item path.
- why it matters: The keyboard target can stay in a disappearing control or get a different Tab sequence from its visible state.
- fix: Instrument the transitions to identify the emitting item, move focus to a stable scope before clearing eligibility, and test rapid edit-mode and overflow changes with Tab and Escape. **M**

### BAR-3  [P2] The activity pill presents mute as a hardware fault
- where: `modules/bar/DynamicPillHost.qml:165-172`, compared with `modules/Osd.qml:58-68` (user mutes audio).
- what: The activity pill uses `Theme.warning` for the mute icon, rail and label. Muting is a user-controlled state. The OSD already shows mute in the muted text role.
- why it matters: A routine action is visually indistinguishable from a fault, and the same action reads differently in two playback surfaces.
- fix: Use the shared muted role for mute in both surfaces and reserve amber treatment for unavailable or failed audio. **S**

### BAR-4  [P2] A paused app stream can keep background spectrum sampling alive
- where: `services/AudioService.qml:55-69,136-160`, `modules/bar/BarDotState.qml:12-16,24-27,50-63` (visible bar with dots enabled, paused application retains its PipeWire stream).
- what: The service enumerates existing stream nodes without requiring active playback. The bar uses nonempty streams to hold spectrum demand, while only its drawing flag expires after silence.
- why it matters: Dots can be correctly absent while the spectrum subprocess still reads and parses silence. This is invisible in visual QA. CPU impact was not measured.
- fix: Base spectrum acquisition on an actual running playback stream where exposed, while preserving non-MPRIS apps. Test paused streams that remain allocated and resumed non-MPRIS playback. **M**

### ARCH-1  [P2] Five files exceed the QML line ceilings
- where: `modules/overview/canvas/CanvasOverview.qml` 900/350, `modules/DynamicBar.qml` 728/720, `modules/island/BarPopoutStage.qml` 368/350, `services/NetworkService.qml` 497/350, `services/WallpaperService.qml` 359/350.
- what: CanvasOverview combines interaction, window projections, choreography and rendering. NetworkService combines Wi-Fi, VPN and Bluetooth process lifecycles. The other overages are smaller.
- why it matters: The modules with the greatest lifecycle complexity have fewer boundaries for regression tests and more shared mutable state in one file.
- fix: Start with pure overview geometry/selection and an isolated Bluetooth backend. Extract existing coherent blocks from the remaining files with behavior checks for focus, wallpaper and popouts. **L**

## Prior findings and journal triage

- The older journal segment contains three startup failures for a missing `onBtBusyMacChanged` property. The current `modules/island/NetBody.qml:17,35` declares the property and its handler, so the historical error is not counted as current.
- Older audit findings D-019 and I-005 appear addressed. WindowSwitcher now scrolls selection into view, and UpdatesModule uses `effectiveVisible` for demand. The December 4 wallpaper scan finding refers to the current one-shot 2.2-second warm-up plus explicit picker scans, not a repeating two-second idle scan.
- Firefox disappearing from D-Bus and a PipeWire object error were logged. No specific Chameleon defect was established from those lines alone. The artist-view journal symptom is included under MEDIA-1 and should be shared with the music lane.
- Static scans found no shell-array `sh -c`, JSON stringify/parse deep-clone sequence, or fixed numeric QML font size in the searched primary directories. Palette definitions, deliberate token defaults and helper-facing effect colours require context before being treated as architecture violations.

## Systemic patterns

- Process wrappers need per-job ownership, explicit cancellation and distinct success, empty and error outcomes.
- User preferences, pending requests and externally confirmed state must have separate owners. Presets should state what they preserve.
- Visibility, motion demand and keyboard eligibility should flow from stable state. Visual settling must not feed back into the condition that runs it.
- Shared service payloads need consumer-facing shape tests. Parser checks in isolation do not catch a consumer reading a different key.

## Top 10 upgrades

1. Make the MPD runner deliver one immutable request at a time.
2. Keep healthy idle MPD connections online.
3. Exercise the synced-lyric timestamp contract from parser to seek.
4. Publish wallpaper state only after the backend accepts it.
5. Bridge Skwd selections into Chameleon and handle missing backends.
6. Preserve picker selection and native style across presets.
7. Serialize Wallhaven writes and isolate search generations.
8. Remove the dot renderer’s visibility feedback.
9. Preserve a stable workspace selection during live model changes.
10. Split the largest overview and network files along their existing responsibilities.

## Cross-check of claude.md

| Finding | Verdict and code evidence |
| --- | --- |
| V-1 | **Confirmed.** `modules/PowerMenu.qml:22-30,64-82,117,140-155` selects Lock on open, takes exclusive focus and accepts Space/Enter immediately. Start with no armed action, make navigation explicit, and ignore activation repeats so one held key cannot also confirm. |
| V-2 | **Confirmed for overlapping modals.** `services/Ui.qml:7,100-106,146` holds independent open flags and `shell.qml:125-136,175` toggles them independently. Centralize keyboard-owning overlay admission, with explicit exceptions for passive desktop widgets and nonmodal peeks. |
| V-3 | **Confirmed.** `modules/reactor/CornerReactor.qml:28-35` fixes the surface at Bottom, including its interactive panel and shelf. Raise pinned content to Top through its closing animation, preserving the shaped input mask and avoiding a hover-driven layer change that can invalidate its own hover. |
| V-6 | **Confirmed.** `modules/bar/ClockModule.qml:15-19` uses user format and zone, `modules/hub/HubProfile.qml:109,119` uses 24-hour time plus system locale, `modules/overview/canvas/CanvasSpine.qml:56-57` uses fixed patterns, and `lock/shell.qml:205-209` fixes 12-hour time and English date. Reuse the existing clock preference with per-surface precision and an explicit locale policy. Feed the isolated lock via persisted data, keeping it free of shell imports. |
| V-12 | **Visual ambiguity stands. Refuted as inverted toggle wiring.** `modules/customizer/QuickSwitch.qml:34-40` uses `TacticalToggle`, whose fill is always base, with nominal border/thumb when checked and hairline/muted when unchecked at `components/TacticalToggle.qml:133-179`. Check the active palette and adjacent focus/reset cues before changing toggle semantics. |
| R-4 | **Confirmed and compounded in memory.** `tools/mpd.py:231-254` never expires `.none`; `services/MpdService.qml:96-102` also caches the empty result by key. Expire or invalidate misses at both levels, preferably using an MPD database-change signal with a TTL fallback. |

## Missed-scope addendum

### LENS-1  [P1] Google Lens sends the selected image through an undisclosed third party
- where: `modules/lens/LensOverlay.qml:187-204`, `tools/lens.sh:20-25,36-46` (Google Lens action or Enter).
- what: The action labeled “GOOGLE LENS” uploads the crop to Uguu first and passes the hosted URL to Google. The action gives no indication that a separate image host receives the selection.
- why it matters: A user who intends to share an image with Google can also expose it to another service, including when Enter is pressed as the primary action.
- fix: Use the existing clipboard-plus-Google route so the user controls the upload, or make the third-party transfer explicit before it happens. **S**

### LENS-2  [P2] Frozen full-output images accumulate after Lens closes
- where: `tools/lens-capture.sh:9-11`, `services/LensService.qml:45-63,67-78` (cancel or finish a selection).
- what: Each capture creates a fresh temporary PNG. Close releases window demand, but leaves the file and path behind. The crop helper receives that file as input and does not own its cleanup.
- why it matters: Full screenshots can outlive the session action and keep consuming temporary storage.
- fix: Give each capture job explicit file ownership. Delete canceled captures immediately and committed captures when the corresponding crop job has finished reading them. **M**

### LENS-3  [P2] Clicking an overlapping window can select the window behind it
- where: `modules/lens/LensOverlay.qml:44-62` (floating window over a tile, or overlapping windows).
- what: Hit-testing takes the first workspace rectangle that contains the pointer, without determining which candidate is visible on top.
- why it matters: The selection frame and subsequent crop can have different bounds from the window the user clicked.
- fix: Resolve overlap using compositor stacking information and use one selected client for both hover outline and click. **M**

### LOCK-1  [P1] Cancel makes the lock accept another submission before PAM has settled
- where: `lock/LockAuth.qml:14-31,38-54` (Escape at a follow-up prompt, then immediately retry).
- what: The code explicitly anticipates asynchronous completion after abort, but clears `busy` immediately. A new submit can clear the shared canceled flag and call `start()` on the same context before the old attempt’s terminal signal is handled.
- why it matters: A fast retry can get stuck verifying or show the aborted attempt as the new attempt's failure. This is a source-level lifecycle finding, not a live authentication test.
- fix: Keep an explicit canceling state until the PAM context has delivered its terminal result and gone inactive. Ignore prompt callbacks while canceling, and only then accept a fresh submission. **M**

### MIXER-1  [P2] Per-app audio controls have no accessible names
- where: `modules/mixer/MixerStreamList.qml:108-129`, `components/TacticalToggle.qml:37`, `components/ParametricSlider.qml:42` (screen-reader or keyboard navigation across several app streams).
- what: Both controls set an empty label. The shared controls use that label as their accessible name, and the visually adjacent app name is not associated with either control.
- why it matters: A listener cannot tell which application an unnamed mute switch or volume slider controls.
- fix: Set action-specific accessible names from the stream card’s app name and keep the compact visual labels. **S**
