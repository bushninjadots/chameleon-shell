# Shell audit — Claude (t64) — bar, prism, pet, Hyprland, performance, new features

**Date:** 2026-12-10 · **Method:** live CPU sampling (/proc/<pid>/stat over 30 s), A/B lock previews, offscreen QA harnesses
with a throwaway HOME (note persistence), a QA copy of the shell on the live display (its own state + IPC socket),
qt-qml-review linter + qmllint over modules/bar, modules/pet, DynamicBar, DeskPet, hub notes, lock, AdaptiveContainer
(full output: `$SP/lint-claude.txt`; 1836 hits, ~1300 of them qmllint "unqualified"/unresolved `qs.*` noise).

**Counts: P0 1 (fixed) · P1 1 · P2 5 · P3 3**

### CL-1  [P1] One broken optional panel takes the whole shell down
- **Area:** `shell.qml:72` (`LazyLoader { active: Ui.wallStudioOpen; WallpaperStudio {} }`) and the other inline LazyLoaders.
- **Kind:** safety / resilience
- **Evidence:** tonight an unfinished edit in `modules/WallpaperStudio.qml` (`onClosing`, `minimumWidth/Height` on a
  FloatingWindow) made `Type WallpaperStudio unavailable` → *Failed to load configuration* → no bar, no notifications,
  no launcher for ~7 min. The panel was never open: an inline LazyLoader component is still compiled with shell.qml.
- **Fix:** optional panels load by URL — `LazyLoader { active: …; source: "modules/WallpaperStudio.qml" }` (Quickshell's
  LazyLoader has `source`), so a compile error only breaks that panel when it opens (and logs). Apply to WallpaperStudio,
  WindowSwitcher, UpdatesPanel. Add a check that `qmlformat`-parses every file changed in a wave plus an offscreen
  instantiation of those panels. **Owner: Claude** (touches shell.qml one line each). **S**

### CL-2  [P0 → fixed] Notes typed before the store loaded were lost; the scratchpad could wipe every saved note
- **Area:** `services/TimeService.qml`, `services/ControlCenterService.qml` (notes FileView).
- **Kind:** bug / data loss
- **Evidence:** harness: first touch of TimeService = `addNote` → `time.json` never written, note gone after restart.
  ControlCenterService skipped the load when a note was already dirty and then wrote only the new note over notes.json.
- **Fix (done):** both stores merge early notes with the file on load (`TimeLogic.mergeNotes`, id-based in CCS) and never
  write notes.json before it has been read. `tools/time-check.mjs` covers the merge; the harness proves both orders
  (files present / fresh HOME). 

### CL-3  [P2] Two note systems, one of them hidden behind the calendar
- **Area:** hub Notes (undated scratchpad) vs calendar day notes (HubDayNotes under the calendar).
- **Kind:** ux
- **Evidence:** the user wrote a dated note into the undated scratchpad and read it as "notes don't persist / can't pick a date".
- **Fix (done):** HubNotes has a ‹ date › control (no date = scratchpad; a date = calendar notes, `14:30 text` = reminder);
  clicking a day in the calendar points it there; HubDayNotes removed (one place to write). Bento NotesCard is still
  undated only — **P3 follow-up**: same date control there.

### CL-4  [P2] `modules/WallpaperStudio.qml` is 354 lines (ceiling 350) — `tools/smoke.sh --static` contract FAILS
- **Owner:** Codex (wallpaper studio). Extract the viewer/fullscreen block. **S**

### CL-5  [P2] DynamicBar at 716 / 720 lines
- Any further bar feature must extract first (candidates: the reveal/hover block, the masks). **Owner: Claude**, only if a
  fix needs room.

### CL-6  [P2] Lock screen cost while locked (fixed in ea7b369 + this wave)
- 60 fps caret fade redrew the full lock surface: 3.3 % → 0.2 % CPU (A/B preview). Minute clock unless the format shows
  seconds. This wave: the auth box sized to its content (button spilled out of a fixed 196 px box).

### CL-7  [P2] Main shell resident memory 515 MB (lock 213 MB)
- **Kind:** performance. Idle CPU is fine (0.5–0.6 % over 30 s, screen on, music paused); memory has never been profiled.
- **Measured (this wave):** RSS 634 MB = 435 MB anonymous heap (395 MB of it transparent huge pages, so the real
  working set is smaller), 43 MB JS GC heap, 35 MB LLVM (Mesa shader JIT), the rest shared libraries. No single bad mapping;
  the heap is most likely decoded images (wallpaper + blur copies, thumbnails, album art). Not fixed blind: follow-up bead.
- **Fix:** one `qt-qml-profiler` memory/pixmap pass on a QA copy; check pixmap cache (wallpaper blur copies, album art,
  lock snapshot `Image` without `sourceSize` at `lock/shell.qml:134`). **Owner: Claude**, measure first. **M**

### CL-8  [P3] Still unmeasured: CPU with music playing (visualisers, dots, spectrum)
- Needs music playing on the live session. Tracked on bead chameleon-45p.

### CL-9  [P3] Linter items worth a look (rest are intentional or qmllint noise)
- `modules/pet/PetPerchHost.qml:54,61`, `PetPerch.qml:109`, `PetQuirks.qml:49`, `DeskPet.qml:227`: imperative `=` on
  bound properties — all intentional state writes (no binding meant), leave.
- `modules/bar/DynamicPillHost.qml:75` `root.expanded = …`: checked — `expanded` is a plain `false` property, no binding
  to break (linter false positive). No change.

### CL-10 [P3] Prism pop-in creates a second instance of the module (PrismFlash)
- A module that registers popouts or holds services (player, workspaces) gets a twin for ~4 s. Checked live: workspaces
  fine, no warnings. Keep an eye on modules with side effects on creation.

## New features this wave (built, QA'd on a QA copy, settings in SYS.CFG › DECALS/FX)
- **Focus mode** = the existing Focus/DND tile + bar fold: sides slide in and fade, "FOCUS n MIN" beside the island,
  double-click the prism toggles it, the prism goes home and stops pop-ins. Toggle "Focus folds the bar" (default on).
- **Liquid gauges** (off by default): battery + volume chips hold liquid that sloshes on change, movement, hover;
  spring runs only after a kick; reduced motion = flat.
- **Day ribbon** (off by default): islands + prism surface = today's 24 h timeline (past lit, now marker, hour ticks),
  ticks once a minute.
- **Prism pop-in**: an event's module flips in beside the face (no roll, nothing replaced).
