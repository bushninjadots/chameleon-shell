# Round 2 — Claude lane (pen surfaces + integration)

**Tree**: 1e8c623 chore(audit): drop dead LiquidSpan and Herdr machines/fmtAge · **Task**: CHAM-R2-CLAUDE under CHAM-AUDIT-ROUND-2 · **Date**: 2026-12-05
**Scope**: shell.qml, modules/PenSurfaces.qml, modules/PenBar.js, modules/{hub,daybreak,relay,cyber,desk,reactor,wallpaper}/, modules/customizer/pen/, presets/*.json — 133 QML files, 11,039 lines
**Method**: qt-qml-review Phase 1 (Python lint + qmllint, 2,347 rows; summary in the session scratchpad) and Phase 2 (7 shard agents, A1-A7 plus the CLAUDE.md colour, motion and refcount rules), presets run through StateValidator, project rules checked by hand.
**Baseline**: docs/reviews/2026-12-04-full-audit.md. Its pen items (#13, #14, never-hosted surfaces, CyberPwr nominal, RelayCardBody Bound, RelayRd hover/focus) were fixed by ffe7272 or are listed again below only where they still reproduce.
qmllint QL:missing-property rows on qs.* singletons are known noise (no .qmlls.ini offscreen) and are not reported.

Severity: **P1** = wrong behaviour a normal session hits, a broken a11y path, or a hard project rule; **P2** = edge case or quality; **Q** = a product decision needed, code left unchanged.

## Findings

| # | Sev | File:line | Finding | Conf | Status |
|---|---|---|---|---|---|
| 1 | P1 | modules/wallpaper/WallpaperFilmstrip.qml:58 | select() from keys, click or ruler never emits `selected` (guard compares two equal values), so the picker's counter, kept selection, swatch and Wallhaven paging go stale | 85 | |
| 2 | P1 | modules/relay/RelayWingLeft.qml:13, RelayRail.qml:113 | 12-hour clock formats `hh` without AP, so it shows 24-hour hours next to AM/PM ("15:04 PM") | 88 | |
| 3 | P1 | modules/hub/HubToggle.qml:66 | onPressAndHold is always connected, so a long press on tiles without a panel (Focus, Night light, Airplane, Caffeine) swallows the click and toggles nothing | 80 | |
| 4 | P1 | modules/hub/HubSlider.qml:54, reactor/ReactorDialHit.qml:42, relay/RelayBanks.qml:106, RelaySlider.qml:37, RelayRailBanks.qml:83 | Wheel handlers treat angleDelta 0 as "down" and step on every high-resolution event: a touchpad swipe seeks or jumps many steps or workspaces, and a horizontal swipe lowers the volume | 82 | |
| 5 | P1 | modules/daybreak/DaybreakEntry.qml:53,77 | Notification summary and app name render as AutoText (rich text from other apps, `<img>` included) while the body is PlainText | 80 | |
| 6 | P1 | modules/relay/RelayWave.qml:43 | Three CurveRenderer polylines re-tessellated every frame while music plays (CurveRenderer is the expensive path for changing geometry) | 80 | |
| 7 | P1 | modules/cyber/CyberPwr.qml:48 | Low battery blinks in Theme.nominal with no [!] (baseline appendix item, still reproduces) | 90 | |
| 8 | P1 | modules/hub/HubQuick.qml:73 | Low-battery header turns Theme.warning without [!] | 85 | |
| 9 | P1 | modules/customizer/pen/PenTokensCard.qml:36 | Validation error shown in Theme.warning without [!] (the write-failure path has it) | 85 | |
| 10 | P1 | modules/wallpaper/StudioBtn.qml:23, StudioCard.qml:24,61 | Wallpaper Studio buttons and cards announce Accessible.Button but cannot be focused or pressed by keyboard or assistive tech | 85 | |
| 11 | P1 | modules/relay/RelayDial.qml:55 | The desk dial's orbit marker sweeps 354° backwards every minute (Behavior on rotation across the 59→0 wrap) | 90 | |
| 12 | P2 | modules/customizer/pen/PenShellCard.qml:93 | CRT slider shows 0 when crt is unset while the overlay draws 0.55 | 88 | |
| 13 | P2 | modules/customizer/pen/SpringGraph.qml:38 | A curve that never reaches 90 % shows "-1000 MS" (t90 -1 used unchecked) | 82 | |
| 14 | P2 | modules/hub/HubProfile.qml:90 | Renaming back to the account name is silently not saved when a custom name exists | 85 | |
| 15 | P2 | modules/cyber/CyberNet.qml:21 | The oscilloscope samples only on rxRateChanged, so it freezes while the rate holds steady | 82 | |
| 16 | P2 | modules/cyber/CyberLog.qml:37 | Dismissing the newest notification logs the next one again as new | 80 | |
| 17 | P2 | modules/cyber/CyberVol.qml:15 | Volume dial takes Tab focus with no visible focus state | 85 | |
| 18 | P2 | modules/daybreak/DaybreakDayColumn.qml:21 | `fits` is computed but unused; on short side bars the workspace column can overlap the tool column | 80 | |
| 19 | P2 | modules/relay/RelayCentre.qml:30, RelayTag.qml:22, RelayRail.qml:87, RelayWingLeft.qml:25 | Keypad Enter not handled (Return and Space are) | 85 | |
| 20 | P2 | modules/reactor/ReactorMain.qml:110 | Scrub slider has no accessible value | 80 | |
| 21 | P2 | modules/hub/HubEvents.qml:17 | "N unread" badge is the total count and disagrees with the Daybreak inbox read state | 82 | |
| 22 | P2 | modules/hub/ControlHub.qml:16 | The open Hub follows the focused monitor and re-maps mid-use | 62 | |
| 23 | P2 | shell.qml:177-183 | IPC connections/mixer/bento call methods on an undefined bar when no bar instance exists | 60 | |
| 24 | P2 | modules/relay/RelayWingRight.qml:149, RelayWingLine.qml:28,83 | Literal animation durations not routed through Theme.animMs() | 80 | |
| 25 | P2 | presets/monochrome-wireframe.json | workspaceStyle "inverted" is drawn by WorkspacesModule but rejected by StateValidator's enum and missing from the ModuleInspector options (validator: Codex lane; inspector: opencode lane) | 90 | reported |
| 26 | Q | cyber/*, relay/*, reactor/ReactorContent.qml:31, wallpaper/ProceduralWallpaperContent.qml:88, wallpaper/Studio*, WallhavenBar.qml | The themed skins map their two accents onto Theme.signal and Theme.nominal (decoration, CPU load, progress, wallpaper tint, headings). CLAUDE.md reserves signal for focus/selection and nominal for healthy/ON. Needs a decision: per-skin decorative accent tokens, or a documented exception for themed skins | 80 | question |

## Investigation targets

- modules/hub/HubMusic.qml:154: seek drag sends one MPRIS SetPosition per mouse move (65)
- modules/hub/HubQuick.qml:60: airplane off restores Wi-Fi only (65; tracked as chameleon-j92)
- modules/reactor/CornerReactor.qml:30: dial not keyboard-reachable until pinned (65)
- modules/hub/HubToggle.qml:68: the Wi-Fi/BT panel chevron is disabled while the radio is busy (62)
- modules/relay/RelayBar.qml:24: on screens narrower than about 776 px the console overflows its window (70)
- modules/relay/RelayCard.qml:43: the holo card's slider is not keyboard-reachable (65)
- modules/relay/RelayHold.qml:19: refcount leaks if target or key changes while held; unreachable today (60)
- modules/relay/RelayDeskContent.qml:34: the SIGNAL ring may stay "--" without a NetworkService scan holder (60)
- modules/desk/DeskWidgetsContent.qml:96: seconds bar may sweep backwards at :00, depending on binding order (60)
- modules/wallpaper/WallhavenBar.qml:54 and StudioInspector.qml:250: text fields may not resync after a late service write (60-62)
