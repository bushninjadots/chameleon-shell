# Inventory

Made by `node tools/inventory.mjs` from commit `6ee27f2` with changes not committed yet, 2026-12-31. Do not edit it; run it again.

1532 files, 160473 lines, 177 checks, 12 presets (centre-pill, classic-island, cutout-prism, floating-islands, glass-pills, minimal-islands, neon-noir, notch, pills, prism-wings, rounded-islands, straight).

"Named by a check" says that a check mentions the file, not that everything in it is tested.
What needs a real desktop: [TESTING.md](TESTING.md).

| Folder | Files | Lines | Longest file | Named by a check |
|---|---:|---:|---|---:|
| (top) | 1 | 199 | shell.qml (199) | 1 |
| components | 99 | 7732 | Geometry.js (472) | 57 |
| components/shaders | 96 | 7027 | frame-music-swell.frag (471) | 29 |
| components/vis | 6 | 1312 | circuitVisPaint.mjs (333) | 5 |
| integrations/dropdown | 2 | 349 | cham-fetch.py (254) | 0 |
| integrations/zen | 16 | 3064 | startpage-browser.sys.mjs (413) | 8 |
| lock | 12 | 1348 | SealFace.qml (246) | 8 |
| matugen | 1 | 29 | chameleon.json (29) | 1 |
| modules | 40 | 7119 | DynamicBar.qml (719) | 29 |
| modules/activity | 6 | 474 | ActivityFace.qml (158) | 1 |
| modules/apart | 41 | 2922 | ApartMath.js (246) | 8 |
| modules/bar | 104 | 10533 | ModuleCatalog.js (350) | 57 |
| modules/bento | 42 | 6673 | BentoSlab.qml (350) | 11 |
| modules/connections | 6 | 568 | ConnWifiList.qml (252) | 2 |
| modules/customizer | 134 | 11402 | ModuleRow.qml (349) | 58 |
| modules/deck | 20 | 2130 | CommandDeck.qml (305) | 3 |
| modules/editor | 23 | 2426 | ModuleInspector.qml (349) | 12 |
| modules/essentials | 13 | 1902 | TaskManagerDrawer.qml (303) | 12 |
| modules/games | 3 | 387 | GamesBody.qml (157) | 0 |
| modules/herdr | 9 | 1423 | HerdrDetailCard.qml (292) | 3 |
| modules/inkfx | 7 | 494 | WorkspaceInkSweep.qml (115) | 2 |
| modules/inkline | 12 | 1106 | InklineLayer.qml (311) | 7 |
| modules/inkwell | 27 | 2139 | InkwellPlayer.qml (347) | 10 |
| modules/island | 43 | 3681 | BarPopoutStage.qml (349) | 25 |
| modules/launcher | 34 | 5964 | emojis.json (1916) | 20 |
| modules/lens | 1 | 259 | LensOverlay.qml (259) | 1 |
| modules/mixer | 3 | 163 | MixerStreamList.qml (142) | 0 |
| modules/music | 34 | 2696 | MusicStage.qml (226) | 8 |
| modules/notes | 32 | 3071 | NotesGraph.qml (350) | 9 |
| modules/notif | 7 | 772 | NotifHistory.qml (347) | 3 |
| modules/overview | 50 | 7000 | OverviewInkEngine.js (350) | 36 |
| modules/pet | 17 | 2093 | PetBody.qml (292) | 5 |
| modules/relay | 13 | 1063 | RelayRail.qml (162) | 3 |
| modules/skins | 9 | 844 | SkinsView.qml (336) | 0 |
| modules/sleeper | 9 | 620 | AlbumInkFigure.qml (163) | 5 |
| modules/stash | 6 | 616 | StashDrawer.qml (270) | 2 |
| modules/visuals | 21 | 1393 | VisualsScreen.qml (185) | 11 |
| modules/wallpaper | 71 | 9652 | KoiPaint.mjs (381) | 26 |
| modules/widgets | 87 | 9289 | MediaOrbWidget.qml (282) | 48 |
| presets | 12 | 1373 | prism-wings.json (187) | 3 |
| presets/colours | 2 | 30 | neon.json (15) | 1 |
| presets/cost | 1 | 16 | looks.json (16) | 0 |
| services | 83 | 11572 | Hypr.qml (417) | 58 |
| services/activity | 1 | 96 | ActivityHeatmapMath.js (96) | 1 |
| services/deck | 10 | 820 | AppKeys.json (341) | 6 |
| services/display | 1 | 126 | DisplayParse.js (126) | 1 |
| services/drives | 1 | 79 | DriveParse.js (79) | 1 |
| services/frame | 4 | 506 | FrameRoom.js (228) | 4 |
| services/games | 2 | 126 | LibraryRules.js (84) | 2 |
| services/herdr | 6 | 681 | HerdrParse.js (240) | 5 |
| services/hypr | 12 | 636 | WindowQuery.qml (137) | 7 |
| services/input | 1 | 78 | InputParse.js (78) | 1 |
| services/media | 5 | 417 | EqMath.js (115) | 4 |
| services/net | 6 | 463 | NetParse.js (190) | 2 |
| services/notes | 8 | 1090 | NotesLogic.js (339) | 8 |
| services/notify | 4 | 244 | NotifKeep.js (80) | 3 |
| services/phone | 1 | 32 | PhoneSendLogic.js (32) | 1 |
| services/power | 1 | 17 | BatteryAlert.js (17) | 1 |
| services/procs | 1 | 73 | ProcessParse.js (73) | 1 |
| services/settings | 2 | 38 | Corners.js (26) | 1 |
| services/shadow | 3 | 295 | ShadowLook.js (154) | 3 |
| services/skins | 1 | 149 | SkinLook.js (149) | 1 |
| services/state | 24 | 2639 | StateHelpers.js (350) | 21 |
| services/stats | 1 | 78 | StatsParse.js (78) | 1 |
| services/sysinfo | 1 | 92 | SysInfoParse.js (92) | 1 |
| services/theme | 5 | 420 | Oklch.js (191) | 4 |
| services/time | 1 | 187 | TimeLogic.js (187) | 1 |
| services/timeline | 1 | 122 | TimelineMerge.js (122) | 1 |
| services/wallpaper | 11 | 795 | StudioBatch.qml (138) | 6 |
| services/weather | 1 | 99 | WeatherMath.js (99) | 1 |
| services/week | 2 | 197 | WeekRules.js (115) | 2 |
| services/widgets | 9 | 990 | WidgetLayoutMath.js (346) | 9 |
| tools | 141 | 13384 | games.py (716) | 81 |
| tools/fixtures | 3 | 362 | registry.json (172) | 3 |
| tools/qmltest | 5 | 96 | tst_wheelstepper.qml (42) | 3 |
| tools/skull | 2 | 121 | draw.py (96) | 0 |
