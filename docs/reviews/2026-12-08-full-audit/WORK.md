# Fix plan — 2026-12-08 (user approved: everything in REPORT.md; Lens fixed by direct upload to Google)

Rules for everyone: edit only files you own below (ask t5w before touching anything else); no commits, no `git add`,
no `tools/smoke.sh`, no service restarts, never edit `state/*.json`. Register with Concord `start_work` (task id
below, expected_files = your files) and `finish_work` at the end. After each finding: qmlformat the QML you touched
(`/usr/lib/qt6/bin/qmlformat f.qml >/dev/null`), `python3 -m py_compile` / `bash -n` for tools, and the node checks
that cover it (geometry-check, herdr-parse-check, deck-check, reactor-check). Respect ceilings (modules 350,
components 250, services 350) and CLAUDE.md colour/size rules. Log each finding as one line in
`fixes-<you>.md` here: id · what changed · files · check run. Report to t5w with hc send when done or blocked.

## Phase 1 (parallel, disjoint files)

| owner | concord task | findings | files (owned) |
|---|---|---|---|
| Codex t5p | fix-codex-services | C-MEDIA-1..6, C-WALL-1..4, C-BAR-4, C-LOCK-1, C-LENS-2, C-LENS-3, R-4, R-6 | services/MpdService.qml, tools/mpd.py (+mpd-check.py), services/LyricsService.qml, services/media/LyricsParse.js, modules/music/MusicStage.qml, modules/music/LyricsView.qml, tools/lyrics-fetch.py, services/WallpaperService.qml, tools/apply-wallpaper.sh, services/WallhavenService.qml, modules/WallpaperSwitcher.qml, services/ShellState.qml (preset path only), services/state/LayoutState.qml, services/AudioService.qml, modules/bar/BarDotState.qml, lock/*, modules/lens/LensOverlay.qml (hit-test only), services/LensService.qml, tools/lens-capture.sh |
| opencode t5q | fix-opencode-ux | all O-* (STASH-1, PRIV-1/2, CFG-1/2, UPD-1, CONN-1, WIFI-1, TELEM-1, LAUNCH-1, WALL-T1, HERDR-1, COPY-1, BENTO-1, DAY-1..4, DECK-1..3), C-MIXER-1, C-BAR-3, V-8, V-10 (updates + switcher), V-12 | modules/customizer/*, modules/editor/*, LiveBarEditor.qml, modules/stash/*, PrivacyPanel.qml, UpdatesPanel.qml, WindowSwitcher.qml, modules/connections/*, modules/bento/*, modules/launcher/LauncherLensPreview.qml, modules/wallpaper/*, modules/herdr/*, modules/daybreak/*, modules/notif/*, modules/deck/*, modules/mixer/*, modules/bar/DynamicPillHost.qml, components/TacticalToggle.qml, components/PanelAction.qml (hit area only) |
| Claude t5w | fix-claude-shell | V-1, V-2, V-3, V-4, O-LAUNCH-2, V-6, V-9, V-13, V-14, C-BAR-1, C-BAR-2, C-OVERVIEW-1, R-1, R-2, R-3, R-5, C-LENS-1 (direct upload) | PowerMenu.qml, services/Ui.qml, shell.qml, modules/reactor/*, Launcher.qml, modules/launcher/* (except LensPreview), modules/bar/* (except DynamicPillHost, BarDotState), DynamicBar.qml, components/DotVisualizer.qml, modules/hub/*, modules/overview/*, WorkspaceOverview.qml, tools/lens.sh, FaultlineBorders.qml |

V-6 touches lock/shell.qml (Codex's): Codex adds the clock-format read there while doing LOCK-1; Claude does the rest.

## Phase 2 (after phase 1, Claude leads, sequential)
O-UX-1 shared ChamLabel/ChamButton/SoloMenu, V-5 PanelHeader, V-7 close + hint bar, V-11/O-DASH-1/O-NOTIF-1 decisions.

## Phase 3 (after phase 2) — file splits (C-ARCH-1, O-ARCH-1), one file per agent at a time, behaviour unchanged.
