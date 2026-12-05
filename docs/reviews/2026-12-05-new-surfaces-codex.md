# New surfaces and tools: keep / merge / remove audit

**Tree reviewed:** `8316397` plus the current shared working tree. **Scope:** new JS, tools, presets, Pen surfaces, wallpaper helpers, and their mount points. **Mode:** read-only recommendations; no product surfaces or files were removed. The unrelated dirty files present during this review were left untouched.

## Verdict matrix

| Surface | Evidence and current wiring | Recommendation | Confidence |
|---|---|---|---|
| Cyber / Neon Noir bar and CRT treatment | `shell.qml:61` mounts `PenSurfaces`; `modules/PenSurfaces.qml:35-45` lazily mounts `CyberBar` from `layout.barStyle` and `CrtOverlay` from the Cyber skin/CRT setting. | **KEEP.** The old audit's “unhosted” claim is stale. CRT remains opt-in. | High |
| Relay bar and Relay desk HUD | `modules/PenSurfaces.qml:39-41,58-60` mounts the bar and desk HUD from their state keys. Relay's geometry and wheel input are shared through `modules/PenBar.js` and `modules/PenWheel.js` (`modules/relay/RelayBar.qml`, `RelayBanks.qml`, `RelaySlider.qml`). | **KEEP.** Keep the shared helpers; they centralize geometry/input across consumers. | High |
| Daybreak / Faultline bars, inbox and workspace peek | `modules/PenSurfaces.qml:47-56` mounts both bars and the inbox. `modules/daybreak/DaybreakPeek.qml` hosts `WorkspacePeek`; `DaybreakBarContent.qml` wires the peek. | **KEEP.** The earlier unhosted-surface finding is fixed in the current tree. | High |
| Plain desk widgets and procedural wallpaper | `modules/PenSurfaces.qml:31-33,62-65` mounts procedural wallpaper per screen and plain desk widgets on demand. `ProceduralCatalog.js:8-22` defines seven render styles; `ProceduralWallpaperContent.qml` resolves the catalog. | **KEEP.** These are distinct background/desktop effects and are demand-gated. All 11 shader sources have matching compiled `.qsb` files. | High |
| Corner Reactor | `PenSurfaces.qml:18,67-69` exposes the `reactor` IPC toggle and mounts `CornerReactor` when enabled. | **KEEP.** The prior “never instantiated” claim is stale. | High |
| Control Hub | `PenSurfaces.qml:74` hosts `ControlHub`; the surface is gated by `Ui.controlHubOpen`. | **KEEP.** It supplies controls for the themed-bar family. Long-term Hub versus Bento consolidation is a **NEEDS-USER** product choice; both are currently useful in different bar families. | High |
| Dashboard prototype | `modules/dashboard/DashboardOverlay.qml:7-8` labels itself a prototype. A repository search finds no host reference from `shell.qml` or another module. | **NEEDS-USER.** It is currently dead code; recommend either explicitly host it as a product surface or remove the prototype module. Do not delete until its intended role is decided. | High |
| Classic and Pen preset galleries | `tools/bar-presets-check.mjs` validates 18 JSON presets; each has a distinct bar signature. Classic presets and Pen looks are presented in separate customizer areas (see `docs/reviews/2026-12-05-new-surfaces-keep-remove.md`, §1/§4). | **MERGE** into one Looks gallery grouped by Everyday / Cockpit / Themed; **KEEP all 18** pending a user choice on near-duplicates. Distinct signatures are not sufficient reason to remove a named preset. | High |
| `PenBar.js` and `PenWheel.js` | `PenBar.js` is imported by Cyber, Relay and Daybreak bars plus SettingsPanel/BarSurfaceCard. `PenWheel.js` is imported by Relay controls and Reactor dial. | **KEEP.** They are shared code, not duplicate implementations. | High |
| Wallpaper Studio and `wall-prep-scan.py` | `shell.qml:79` lazily hosts `WallpaperStudio`; `modules/WallpaperStudio.qml:19` starts a scan; `WallpaperStudioService.qml:134-139,159-166` invokes the scanner. Its ImageMagick path uses `magick identify -ping -format ... -- PATH[0]` (`tools/wall-prep-scan.py:31-38`), valid with installed ImageMagick 7.1.2. | **KEEP.** Image triage, panel creation and indexing are a distinct workflow from wallpaper selection. | High |
| Gallery download via `gallery-dl` | `WallpaperStudioService.qml:222-228` launches `gallery-dl -d FOLDER URL`; installed `gallery-dl --help` confirms `-d/--destination PATH` and positional URLs. The wallpaper deck also documents gallery-dl for Pinterest/galleries. | **KEEP** this as the single general gallery downloader. **P1 follow-up:** `jobProc` clears `busy` only in `onExited` (`WallpaperStudioService.qml:323-334`). If the optional executable fails to start and Quickshell emits only `runningChanged`, the Studio can remain busy. This service is outside the current network/JS fix files; route a focused follow-up to its owner. | High |
| `pinterest-wall.py` | No references outside its own file; the active UI path uses gallery-dl. The script duplicates Pinterest image retrieval and adds a `requests` dependency (`tools/pinterest-wall.py:12-15`). | **REMOVE candidate** as unreferenced duplicate. **NEEDS-USER** only if a standalone Pinterest-only CLI is intentionally supported. No deletion made. | High |
| Network commands and `localgo` | `NetworkService.qml` builds nmcli argv through `NetActions.js`; password Wi-Fi uses `tools/wifi-connect.sh` with stdin, `setsid`, and `timeout`. Current `nmcli --help` confirms the used command/field/timeout interface. `PhoneSendService.qml:50` uses `PhoneSendLogic.buildCommand`; installed `localgo send --help` confirms `--timeout` (seconds, default 30). | **KEEP.** The contracts match the current CLI surfaces; `phone-send-check` passes. | High |
| Wallpaper ImageMagick helpers | `WallpaperService.qml` and `WallpaperStudioService.qml` invoke `magick`; `tools/wall-prep-scan.py` checks for it and falls back to `vipsheader` when available. | **KEEP.** The installed ImageMagick 7 CLI accepts the `magick identify` form used here. | High |

## Needs a product decision

1. Dashboard prototype: host it, or remove its unhosted module and panel.
2. Preset curation: keep all 18 and regroup (recommended), or retire named near-duplicates.
3. Keep `pinterest-wall.py` as an explicitly supported standalone CLI, or remove it as an unused duplicate of the UI's gallery-dl path.
4. Long-term relationship between Hub and Bento: one surface per bar family or one adaptive control center.

## Verification evidence

- `node tools/bar-presets-check.mjs`: all 18 preset files and signatures passed.
- `node tools/pen-mounts-check.mjs`: static and offscreen mount smoke passed (run outside the sandbox so Quickshell could create its IPC socket).
- `node tools/pen-wall-check.mjs`: all catalog, parameter, seven shader compilation/freshness, uniform, and offscreen checks passed.
- `node tools/pen-hub-check.mjs`, `pen-cyber-check.mjs`, `pen-daybreak-check.mjs`, `pen-desk-check.mjs`, `pen-wsindex-check.mjs`, `reactor-check.mjs`, and `wall-carousel-check.mjs`: passed.
- Shader inventory: 11 `.frag` sources, 11 matching `.frag.qsb` outputs; none missing or orphaned.
- External contracts: `localgo send --help`, `gallery-dl --help`, `magick identify -help`, and `nmcli --help` were inspected. No download or external action was performed.

## Phase 2 lane note

The confirmed Wi-Fi P0 was fixed separately: each row now consumes only a completion tagged with its own request ID and SSID; superseded process results are ignored. The NetworkService queues the newest connect/disconnect until the prior process completes and has a 1.5-second no-exit fallback. Completion clears its request identity, and the fallback starts only for a still-live action, so either signal order cannot complete an action twice. The fallback drains both connect and disconnect requests.

Checks for this wave: `network-settle-check` passed both signal orders and queue-drain cases; `net-parse-check` (29), `netlist-sync-check` (5), `phone-send-check` (9), and `motion-check` passed; `git diff --check` passed. `quickshell -p ~/.config/quickshell/chameleon` reported “Configuration Loaded” under the active session and was stopped after 10 seconds. No real Wi-Fi connect/disconnect was attempted. The QML linter reported 89 findings including unresolved `qs.*` module imports and existing unqualified-access/style findings; it showed no syntax error.
