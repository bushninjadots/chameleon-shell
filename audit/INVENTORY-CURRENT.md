# Inventory

Made by `node tools/inventory.mjs` from commit `2c5322c`, 2026-12-28. Do not edit it; run it again.

1404 files, 145566 lines, 157 checks, 8 presets (classic-island, cutout-prism, glass-pills, minimal-islands, neon-noir, prism-wings, rounded-islands, whisper-minimal).

"Named by a check" says that a check mentions the file, not that everything in it is tested.
What needs a real desktop: [TESTING.md](../docs/TESTING.md).

| Folder | Files | Lines | Longest file | Named by a check |
|---|---:|---:|---|---:|
| (top) | 1 | 200 | shell.qml (200) | 1 |
| components | 92 | 7241 | Geometry.js (453) | 52 |
| components/shaders | 62 | 5737 | frame-music-swell.frag (538) | 19 |
| components/vis | 6 | 1286 | circuitVisPaint.mjs (329) | 5 |
| integrations/dropdown | 2 | 345 | cham-fetch.py (254) | 0 |
| integrations/radio | 104 | 2786 | machine.py (316) | 7 |
| integrations/zen | 12 | 2203 | wallpaper.sys.mjs (404) | 4 |
| lock | 12 | 1348 | SealFace.qml (246) | 8 |
| matugen | 1 | 29 | chameleon.json (29) | 1 |
| modules | 37 | 7027 | DynamicBar.qml (719) | 27 |
| modules/activity | 6 | 474 | ActivityFace.qml (158) | 1 |
| modules/bar | 90 | 9697 | ExpanderModule.qml (342) | 52 |
| modules/bento | 42 | 6647 | BentoSlab.qml (350) | 11 |
| modules/connections | 6 | 568 | ConnWifiList.qml (252) | 2 |
| modules/customizer | 117 | 10210 | ModuleRow.qml (350) | 52 |
| modules/deck | 20 | 2129 | CommandDeck.qml (304) | 2 |
| modules/editor | 23 | 2433 | ModuleInspector.qml (348) | 12 |
| modules/essentials | 12 | 1757 | TaskManagerDrawer.qml (296) | 10 |
| modules/games | 3 | 387 | GamesBody.qml (157) | 0 |
| modules/herdr | 9 | 1423 | HerdrDetailCard.qml (292) | 3 |
| modules/inkfx | 7 | 494 | WorkspaceInkSweep.qml (115) | 2 |
| modules/inkline | 12 | 1105 | InklineLayer.qml (311) | 7 |
| modules/inkwell | 26 | 2082 | InkwellPlayer.qml (337) | 8 |
| modules/island | 41 | 3506 | BarPopoutStage.qml (346) | 24 |
| modules/launcher | 34 | 5912 | emojis.json (1916) | 20 |
| modules/lens | 1 | 259 | LensOverlay.qml (259) | 1 |
| modules/mixer | 3 | 163 | MixerStreamList.qml (142) | 0 |
| modules/music | 17 | 1980 | NowPlaying.qml (251) | 3 |
| modules/notes | 23 | 2073 | NotesListPane.qml (272) | 9 |
| modules/notif | 4 | 655 | NotifHistory.qml (350) | 3 |
| modules/overview | 32 | 5399 | OverviewInkEngine.js (350) | 19 |
| modules/pet | 17 | 2093 | PetBody.qml (292) | 5 |
| modules/radio | 8 | 636 | RadioPanel.qml (146) | 4 |
| modules/relay | 13 | 1063 | RelayRail.qml (162) | 3 |
| modules/sleeper | 9 | 620 | AlbumInkFigure.qml (163) | 5 |
| modules/stash | 6 | 610 | StashDrawer.qml (264) | 2 |
| modules/wallpaper | 71 | 9651 | KoiPaint.mjs (381) | 25 |
| modules/widgets | 85 | 9072 | MediaOrbWidget.qml (282) | 47 |
| presets | 8 | 705 | cutout-prism.json (115) | 2 |
| presets/colours | 2 | 30 | neon.json (15) | 1 |
| presets/cost | 1 | 51 | looks.json (51) | 0 |
| services | 77 | 11050 | Hypr.qml (418) | 54 |
| services/activity | 1 | 96 | ActivityHeatmapMath.js (96) | 1 |
| services/deck | 10 | 819 | AppKeys.json (341) | 6 |
| services/display | 1 | 126 | DisplayParse.js (126) | 1 |
| services/drives | 1 | 79 | DriveParse.js (79) | 1 |
| services/frame | 4 | 506 | FrameRoom.js (228) | 4 |
| services/games | 2 | 126 | LibraryRules.js (84) | 2 |
| services/herdr | 6 | 682 | HerdrParse.js (240) | 5 |
| services/hypr | 10 | 525 | WindowQuery.qml (93) | 5 |
| services/input | 1 | 78 | InputParse.js (78) | 1 |
| services/media | 4 | 302 | LyricsParse.js (103) | 3 |
| services/net | 6 | 463 | NetParse.js (190) | 2 |
| services/notes | 6 | 805 | NotesLogic.js (339) | 6 |
| services/notify | 2 | 106 | NotifJump.qml (69) | 1 |
| services/phone | 1 | 32 | PhoneSendLogic.js (32) | 1 |
| services/power | 1 | 17 | BatteryAlert.js (17) | 1 |
| services/procs | 1 | 73 | ProcessParse.js (73) | 1 |
| services/radio | 1 | 85 | RadioLogic.js (85) | 1 |
| services/settings | 1 | 12 | Touched.js (12) | 0 |
| services/state | 24 | 2449 | StateHelpers.js (303) | 20 |
| services/stats | 1 | 78 | StatsParse.js (78) | 1 |
| services/sysinfo | 1 | 92 | SysInfoParse.js (92) | 1 |
| services/theme | 4 | 385 | Oklch.js (191) | 3 |
| services/time | 1 | 187 | TimeLogic.js (187) | 1 |
| services/timeline | 1 | 122 | TimelineMerge.js (122) | 1 |
| services/wallpaper | 11 | 795 | StudioBatch.qml (138) | 6 |
| services/weather | 1 | 99 | WeatherMath.js (99) | 1 |
| services/week | 2 | 197 | WeekRules.js (115) | 2 |
| services/widgets | 9 | 990 | WidgetLayoutMath.js (346) | 9 |
| tools | 128 | 11645 | games.py (716) | 68 |
| tools/fixtures | 3 | 363 | registry.json (173) | 3 |
| tools/qmltest | 5 | 96 | tst_wheelstepper.qml (42) | 3 |
