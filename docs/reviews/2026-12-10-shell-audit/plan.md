# Fix plan — shell audit 2026-12-10

Merged from `claude.md` (CL-*), `codex.md` (C-*), `opencode.md` (*-n). 25 findings: P0 1 (fixed) · P1 5 · P2 13 · P3 6.
Each fix has one owner; owners edit **only** the files listed against their name. No service restarts (Claude restarts
and verifies live), no `state/*.json`, no commits (Claude commits once everything is cross-reviewed).

## Owners and files

### Codex (t65) — wallpaper pipeline, services
| ID | Sev | Fix | Files |
|---|---|---|---|
| C-001 | P1 | InkplateStage shows "Set on…" / saves output prefs only on the matching successful apply (request id through WallpaperService.apply) | modules/wallpaper/InkplateStage.qml, services/WallpaperService.qml |
| C-002 | P1 | wall-index.sh: `flock` on a cache lock, unique `mktemp`, atomic `mv` for every cache write | tools/wall-index.sh |
| C-003 | P2 | replace inline `python3 -c` in WallpaperStudioService.runIndex with `tools/wall-refresh.sh` that propagates failure; success text only on exit 0 | services/WallpaperStudioService.qml, tools/wall-refresh.sh (new) |
| C-004 | P2 | WallpaperService.index(): `indexPending` re-run after the current run exits | services/WallpaperService.qml |
| C-005 | P2 | HerdrService offlinePoll `onTriggered` → re-run offlineProc (guarded) | services/HerdrService.qml |
| CL-4 | P2 | WallpaperStudio.qml ≤ 350 lines (extract the viewer/fullscreen block) so `tools/smoke.sh --static` passes | modules/WallpaperStudio.qml, new modules/wallpaper/*.qml |

### OpenCode (t66) — panels, a11y, contrast
| ID | Sev | Fix | Files |
|---|---|---|---|
| LAUNCH-1 | P1 | launcher backdrop from Theme.hudScrim / glassFloor (no 0.42 cap); adaptive text on bright wallpapers | modules/launcher/InkformStage.qml (+ Theme.qml helper only if needed — tell Claude first) |
| NOTIF-1 | P1 | 24 px minimum hit areas on toast + history actions (visual size unchanged) | modules/notif/NotifToasts.qml, modules/notif/NotifHistory.qml |
| LAUNCH-3 | P2 | smart actions 24 px hit area | modules/launcher/LauncherSmartActions.qml |
| OVERVIEW-1 | P2 | workspace numeral textSecondary at rest; signal on the frame only | modules/overview/canvas/CanvasCard.qml |
| CFG-3 | P2 | KEEP / REVERT 24 px hit areas; Enter = keep, Esc = revert | modules/customizer/AutoRevertToast.qml |
| MUSIC-1 | P3 | reduced motion on AlbumDisc / TabRail / PlaylistsView transitions | modules/music/AlbumDisc.qml, TabRail.qml, PlaylistsView.qml |
| BENTO-1 | P3 | layout card: instructions → Accessible.description, name = title, pressAction | modules/bento/BentoBay.qml |
| capture | — | after fixes: QA-copy screenshots of launcher (bright + dark wallpaper), toast, overview, auto-revert into `shots/`. Claude can run the QA copy on the display if your session has no compositor — ask. | shots/ |

### Claude (t64)
| ID | Sev | Fix | Files |
|---|---|---|---|
| CL-2 | P0 | ✅ done — early notes merged, notes.json never written before load | services/TimeService.qml, services/ControlCenterService.qml, services/time/TimeLogic.js, tools/time-check.mjs |
| C-006 | P2 | timers / stopwatch changed before load survive the load | services/TimeService.qml, services/time/TimeLogic.js |
| CL-1 | P1 | optional panels load by URL so a broken file can't stop the shell (WallpaperStudio, WindowSwitcher, UpdatesPanel) | shell.qml |
| CL-3 | P2 | ✅ done — dated notes in the hub's Notes block; HUB-1 (status at reading size) ✅ done | modules/hub/HubNotes.qml, HubCalendar.qml, ControlHubContent.qml |
| CL-7 | P2 | measure memory (pixmaps) on a QA copy; fix only what the numbers show | TBD |
| CL-9 | P3 | check DynamicPillHost.qml:75 binding break | modules/bar/DynamicPillHost.qml |

### Decision for the user (not fixed in this wave)
- **LAUNCH-2** — the default launcher is the full-screen Inkform surface, while PRODUCT.md promises a compact 460 px panel.
  Either keep Inkform (update the doc, add a SYS.CFG switch) or make compact the default. Ask the user.

## Order
1. Owners fix (parallel; files above are disjoint).
2. Each owner runs: `qmlformat` on changed QML, `bash -n`/`py_compile` on tools, the relevant `tools/*-check.mjs`, `tools/smoke.sh --static`.
3. Cross-review (read-only): **Codex reviews OpenCode's diff**, **OpenCode reviews Codex's diff**, **both review Claude's**
   (`git diff -- <files>`). Findings appended to `review.md`.
4. Claude fixes review findings in its files / relays others, restarts the live shell, verifies live, commits and pushes.
