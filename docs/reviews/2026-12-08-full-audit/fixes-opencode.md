# fixes-opencode — Phase 1

Format: id · what changed · files · check run. All checks read-only; no commit, no restart, no state JSON.

- O-STASH-1 · Stash now claims focus (`content.focus`, `forceActiveFocus` on create) and closes on outside click via `HyprlandFocusGrab`; Esc keeps working. · `modules/stash/StashDrawer.qml` · qmlformat.
- O-PRIV-1 · Privacy resets its sample on each open, shows the `[!]` error line even after a good sample, dims stale rows, and surfaces toggle-process failures/stderr. · `modules/PrivacyPanel.qml` · qmlformat, shell smoke (bar-popouts 47/47).
- O-PRIV-2 · Privacy live/ON state ink changed from `Theme.signal` to `Theme.nominal`. · `modules/PrivacyPanel.qml` · qmlformat, shell smoke.
- O-CFG-1 · SYS.CFG card help copy raised from 9px to `Theme.sizeMd` at normal weight. · `modules/customizer/CustomizerCard.qml` · qmlformat.
- O-CFG-2 · 24px hit targets: `CustomizerChoice`/`EditorChip` defaults and all 17–21px chip/control overrides raised to 24; `StudioBtn` 24; `RelayLink` min 24. · `modules/customizer/*.qml`, `modules/editor/*.qml`, `modules/wallpaper/StudioBtn.qml`, `modules/relay/RelayLink.qml` · qmlformat all.
- O-UPD-1 · Upgrade bound to `!checking && !upgradePending`, label becomes "Upgrading…"; Refresh guarded while pending. · `modules/UpdatesPanel.qml` · qmlformat, `updates-upgrade-check`.
- O-CONN-1 · BT connect/disconnect/pair `PanelAction`s named; Forget replaced with a focusable 24px PanelAction. · `modules/connections/ConnBtList.qml` · qmlformat.
- O-WIFI-1 · Removed the inner `Flickable`; the Wi-Fi list grows and the parent panel scrolls it. · `modules/connections/ConnWifiList.qml` · qmlformat.
- O-TELEM-1 · Telemetry fault line now receives `NetworkService.lastError`. · `modules/bento/cards/TelemetryCard.qml` · qmlformat, `bento-check`.
- O-DAY-1 · Live drawer gets a DND toggle and DND-aware empty copy ("No notifications — Focus is on"). · `modules/daybreak/DaybreakInboxContent.qml` · qmlformat, `pen-daybreak-check`.
- O-DAY-3 · All/Unread chips now expose `Accessible.PageTab` + selected state. · `modules/daybreak/DaybreakInboxContent.qml` · qmlformat, `pen-daybreak-check`.
- O-DAY-4 · Daybreak history ListView and NotifHistory Flickable are keyboard-focusable and scroll with arrows/Page keys. · `modules/daybreak/DaybreakInboxContent.qml`, `modules/notif/NotifHistory.qml` · qmlformat, `pen-daybreak-check`.
- O-DECK-1 · Deck blade shows "No matching keys, tools or commands · ESC clears the filter" / scanning / empty state. · `modules/deck/DeckBlade.qml` · qmlformat, `deck-check`.
- O-DECK-2 · Deck tab strip 24px and utility disclosures 24px hit height. · `modules/deck/DeckSearch.qml`, `modules/deck/DeckBlade.qml` · qmlformat, `deck-check`.
- O-LAUNCH-1 · Lens preview shows `[!] PREVIEW UNAVAILABLE` on image error and hides the broken image. · `modules/launcher/LauncherLensPreview.qml` · qmlformat.
- O-WALL-T1 · Remote wallpaper thumbnails get a "NO PREVIEW" failure state (and reset on thumbs revision). · `modules/wallpaper/WallpaperCarouselCard.qml` · qmlformat.
- O-HERDR-1 · Detail-card hover clears when the pointer leaves the row, releasing the tail poll / restoring the workspace top. · `modules/herdr/HerdrDetailCard.qml` · qmlformat.
- O-COPY-1 · "FLOAT FRAME"→"FLOATING", overview "PINS"→"PILLS", "Top visible"→"Top bar". · `modules/editor/NotchToolbar.qml`, `modules/customizer/ModuleOptions.qml`, `modules/customizer/BarDecalsTab.qml` · qmlformat.
- O-BENTO-1 · Bento seam bevel now uses `barSurfaceH` (body height) before `barH`. · `modules/bento/BentoSeam.qml` · qmlformat, `bento-check`.
- V-8 · Edit dock split into two rows so FLOATING/FLUSH EDGE/CENTER NOTCH fit; SYS.CFG change count moved to its own badge; "Drop to Cham" renamed "Feed Cham". · `modules/LiveBarEditor.qml`, `modules/customizer/SettingsPanel.qml`, `modules/stash/StashDrawer.qml` · qmlformat.
- V-10 · Updates show `Repo — AUR —` until `checked`; Window switcher height is row-derived (cap 410, not fixed). · `modules/UpdatesPanel.qml`, `modules/WindowSwitcher.qml` · qmlformat.
- V-12 · Toggle ON state: nominal-tinted track and nominal ON text in settings rows (wiring unchanged). · `components/TacticalToggle.qml` · qmlformat.
- C-MIXER-1 · Per-app mute toggle and volume slider get app-specific accessible names. · `modules/mixer/MixerStreamList.qml` · qmlformat, `bento-check`.
- C-BAR-3 · Activity pill mute uses `Theme.muted`, not fault `Theme.warning`. · `modules/bar/DynamicPillHost.qml` · qmlformat, `bar-popouts-check 47/47`.

## Deferred (owned later phases in WORK.md)

- O-UX-1 (shared ChamLabel/ChamButton/SoloMenu) — Phase 2; O-DAY-2 (Daybreak rail header) was not in the Phase-2 rollout list and is pending a visual decision.
- O-DECK-3 (shared deck label) — follows O-UX-1 in Phase 2.
- O-ARCH-1 (file splits) — Phase 3.
- O-NOTIF-1 (one notification drawer) and O-DASH-1 (mount or delete the dashboard) — Phase 4 product call.

## Verification summary

`qmlformat` on every touched QML; `deck-check`, `bento-check`, `updates-upgrade-check`, `pen-daybreak-check`,
`geometry-check` and `bar-popouts-check` (47/47) all pass. No commits, no `git add`, no `smoke.sh`, no service restart,
no state JSON edited.

## Follow-ups (focus eligibility + V-13)

- C-BAR-2 · Focus handoff before `activeFocusOnTab` changes: pill eligibility stays true while focused, then focus moves to the module root; OverflowBadge stays eligible while focused / visible and hands focus to its row when overflow or edit-mode eligibility drops; Notch lip hands focus to `host` on edit-mode or enabled changes. · `modules/bar/WorkspacesModule.qml`, `modules/bar/OverflowBadge.qml`, `modules/bar/NotchMotionHost.qml` · qmlformat, `bar-keys-check` (15), `overflow-route-check` (2/2), `notch-fit`, `bar-popouts-check` 47/47.
- V-13 · BLOCKED / not in owned files. `modules/FaultlineBorders.qml` is a `QtObject` (logic only; no visual item). `modules/SideRailBar.qml` (and `modules/PerimeterHost.qml`) draw no bracket glyph and are inactive here (`bars.left/right.enabled = false`); `FaultlineBorders` is also off (`barStyle=classic`, `skin=faultline`). The bright `[` at x≈0–2, y≈691–700 in `shots/00-baseline.jpg` sits at the screen edge next to the enabled bottom-left reactor (`layout.reactor = {enabled:true, corner:"bottom-left", size:100}`), so the likely owner looked like the bottom-left reactor. t5w checked `hyprctl layers`: no shell surface exists at that edge (only a 1x1 caffeine layer); the box was Herdr window UI. Closed as not-a-bug, no edit.

## Phase 2 (V-5 / V-7)

- V-5/V-7 · Shared `PanelHeader` (eyebrow + plain title + 24px close) first in the column and `KeyHints` last, HudFrame tag/footer props dropped: Privacy (`SYS.PRIVACY` / Privacy), Updates (`SYS.UPDATES` / Updates), Window switcher (`SYS.SWITCHER` / Window switcher), Stash (`STASH // BOX` / Stash; text Close removed), Setups (`SYS.SETUPS` / Setups). Inline `component Label: Text` in Privacy/Setups became `component Label: ChamLabel {}` per t5w. Window-switcher height includes header/hints. · `modules/PrivacyPanel.qml`, `modules/UpdatesPanel.qml`, `modules/WindowSwitcher.qml`, `modules/SetupsPanel.qml`, `modules/stash/StashDrawer.qml` · qmlformat, `bar-popouts-check` 47/47, offscreen header/hint harness (5 shots).
- V-5/V-7 visual QA · offscreen harness at `/tmp/opencode/qa-hdr2` (QT_QPA_PLATFORM=offscreen, `ShellRoot` + `FloatingWindow`, `stage.grabToImage`), mounted `HudFrame` + the new `PanelHeader`/`KeyHints` for each surface. Shots: `docs/reviews/2026-12-08-full-audit/shots/2x-privacy.png`, `2x-updates.png`, `2x-switcher.png`, `2x-stash.png`, `2x-setups.png`. · visual check only; live desktop untouched.

## Final round (O-DAY-2, O-DECK-3, ceiling trims)

- O-DAY-2 · Daybreak rail header now uses `PanelHeader` (`DAYBREAK // INBOX` / Notifications / 24px close → `DaybreakState.closeInbox()`); the rail's own All/Unread, DND, Mark all read, list and footer are unchanged. `onOpenChanged` focuses the header instead of the removed close id. · `modules/daybreak/DaybreakInboxContent.qml` · qmlformat, `pen-daybreak-check`, offscreen `shots/2x-daybreak.png`.
- O-DECK-3 · all three deck inline `component Mono: Text` became `component Mono: ChamLabel {}` keeping their 0.4 / 0.6 tracking; `DeckList` now imports `qs.components`. · `modules/deck/DeckList.qml`, `modules/deck/DeckSearch.qml`, `modules/deck/DeckInspector.qml` · qmlformat, `deck-check`.
- O-ARCH-1 trim (behaviour unchanged, extraction contract): `BentoControlCenter.qml` 354→348 (`BentoMouthGap.qml`, host = pop + `boxItem`); `BarPopoutStage.qml` 368→350 (`BarPopoutPages.qml`, host = stage, pages stay in the panel focus scope); `LauncherWindow.qml` 354→326 (`LauncherModeChips.qml`, host = window). · `modules/BentoControlCenter.qml` + `modules/bento/BentoMouthGap.qml`, `modules/island/BarPopoutStage.qml` + `modules/island/BarPopoutPages.qml`, `modules/launcher/LauncherWindow.qml` + `modules/launcher/LauncherModeChips.qml` · qmlformat, `bar-popouts-check` 47/47, `bento-check`, `deck-check`, `inkform-launcher-check` 34/34, `launcher-commands-check` 54.
  - Left for follow-ups: `modules/DynamicBar.qml`, `services/NetworkService.qml` (CanvasOverview done in chameleon-k7j).
- Check adaptation: `tools/flip-check.mjs` now finds the Sectors/Glitch options in their new home `ModuleOptions.qml` (the options were moved, not removed): `inspector offers Sectors and Glitch` passes. · `tools/flip-check.mjs` · `flip-check`.
- Visual QA · offscreen `/tmp/opencode/qa-daybreak2` (QT_QPA_PLATFORM=offscreen, HudFrame + PanelHeader + rail body) saved `docs/reviews/2026-12-08-full-audit/shots/2x-daybreak.png`; live desktop untouched.

## chameleon-k7j — CanvasOverview split

- O-ARCH-1 · `modules/overview/canvas/CanvasOverview.qml` 908 → 350 lines (no new ceiling breaches; all new files ≤350). Extracted, each root taking one `required property var ov`: `CanvasGeometry.qml` 95 (targetCardInfo, cardAtScreen, cardScreenRect, spine/drop/new rects, windowCount), `CanvasActions.qml` 155 (mode toggles, search actions, drag/drop), `CanvasKeys.qml` 74 (handleKey), `CanvasMotion.qml` 199 (open/close/mode animations, onOpenChanged, camera FrameAnimation, zoomBy), `CanvasChrome.qml` 136 (search bar, now-playing plate, edit rail, telemetry strip). Host keeps the public properties/signals/functions with one-line forwarders (`windowCount`, `cardScreenRect`, `spineNodePos`, `spineSpanScreenRect`, `dropSlotScreenRect`, `newCardScreenRect`, `cardAtScreen`, `toggleEdit/Hud/Fold`, `setSearchTab`, `runCommand`, `activateCard/Match`, `grabWindow`, `dragTo`, `releaseDrag`, `cancelDrag`, `handleKey`, `focusSearch`, `blurSearch`). Behaviour unchanged.
- Checks · `qmlformat` on all 6 files; `overview-check` (math + smoke), `bar-overview-check` (math + smoke), `canvas-overview-check` 32/32; real load test: rsync copy under `/tmp/.../qa-k7j/shell`, `XDG_STATE_HOME=... timeout 14 quickshell -n -p ...` → `Configuration Loaded`, 0 ERROR / TypeError / overview warnings.
