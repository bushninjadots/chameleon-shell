# Fixes — Claude (t5w)

- C-LENS-1 · tools/lens.sh uploads straight to lens.google.com/v3/upload and opens Google's 303 results URL; on failure copies the crop and opens lens.google.com for a paste. uguu.se removed. · tools/lens.sh · bash -n, live upload of a generated test image → www.google.com/search?vsrid=…
- V-1 · Power menu opens with nothing armed; Enter/Space ignored for 400 ms after opening and until a tile is chosen; any other typed character disarms; SUSPEND now needs confirm too · modules/PowerMenu.qml · qmlformat
- V-2 · One keyboard overlay at a time: opening power/launcher/switcher/setups/updates/privacy/notifications/hub/deck/overview/wallpaper closes the others · services/Ui.qml · qmlformat, grep of all openers
- V-3 · Reactor rises to the Top layer while pinned, Bottom otherwise · modules/reactor/CornerReactor.qml · qmlformat
- V-4 · Launcher keeps typeahead but ignores Enter for 350 ms after opening (no instant launch of typed-ahead text) · modules/Launcher.qml · qmlformat
- C-BAR-1 · DotVisualizer.hostVisible; the bar dots no longer feed their own lift-driven visibility into motion (binding loop) · components/DotVisualizer.qml, modules/bar/BarDotVisualizer.qml · qmlformat
- C-OVERVIEW-1 · Canvas overview selection stored by workspace id, index derived, falls back to active then first · modules/overview/canvas/CanvasOverview.qml · qmlformat, grep no other writers
- V-6 · ChronoService.twelveHour/timeFormat()/locale (en_GB); hub profile clock, hub calendar (month, weekdays, labels), day notes, overview spine now follow the bar clock format and English dates · services/ChronoService.qml, modules/hub/HubProfile.qml, HubCalendar.qml, HubDayNotes.qml, modules/overview/canvas/CanvasSpine.qml · qmlformat
- V-9 · Faultline hub veil 0.62/0.34/0.52 → 0.84/0.72/0.82 · modules/hub/ControlHubContent.qml · qmlformat
- R-1 · Shelf keeps its last height while a page reloads (search no longer jumps to 440) · modules/reactor/ReactorShelf.qml · qmlformat, reactor-check PASS
- R-3 · Reactor cards max 260 px · modules/reactor/ReactorCard.qml · reactor-check PASS
- R-2 · Dial switch and ⚙ sit side by side around 60° on the rim inside one pill (spread computed from rim radius) · modules/reactor/ReactorDialSwitch.qml, ReactorContent.qml · reactor-check PASS, REACTOR_SHOT renders checked (relay-bl, cyber-tr)
- V-13 · Not a shell bug: hyprctl layers shows no Chameleon surface at the left edge; the box in shot 00 was Herdr window UI. No change. (C-BAR-2 went to opencode, see fixes-opencode.md)

## Phase 2
- V-5/V-7 (part) · New components/PanelHeader.qml (mono eyebrow + title + 24 px close, [!] alert) and components/KeyHints.qml (keycap legend, Esc last); power menu uses both (title "Power" / "Press again to confirm") · components/PanelHeader.qml, KeyHints.qml, modules/PowerMenu.qml · qmlformat, offscreen render shots/20-panelheader-power.png. Rollout to privacy/updates/switcher/stash/setups → opencode.
- O-UX-1 (labels) · New components/ChamLabel.qml; BentoLabel, ConnLabel, CustomizerLabel, EditorLabel, LauncherLabel, MixerLabel, NotifLabel are now thin ChamLabel wrappers keeping their own tracking/format (no visual change); PowerMenu and ReactorArtistPage inline Labels use it · offscreen render of all seven, reactor-check PASS. BarLabel/RollingLabel/HerdrLabel/HubText keep their extra behaviour (text-role override, rolling digits, size prop) and stay.
- R-5 · MpdService runs tools/art-prefetch.py (nice 19) a minute after an MPD database change, at most every 10 min, only while active; refreshes queue art after · services/MpdService.qml · qmlformat
- O-LAUNCH-2 · Deleting a clipboard row with × hands focus back to the search field · modules/Launcher.qml · qmlformat
- O-ARCH-1 (Launcher) · Data sources (usage/frecency, emoji, cliphist, file search, translate) moved to modules/launcher/LauncherSources.qml; Launcher keeps aliases + forwarders (488 → 321 lines) · qmlformat, Wayland QA copy with the launcher closed: emojis 1913, 40 app results, frecency ok
- V-14 · Inkform layout kept (spatial threads are the concept); the real problem was contrast: with Hyprland blur off the stage backdrop (0.14–0.42) and results panel (0.42–0.68) let windows read through. Now 0.72 / 0.90 when Hypr.blurEnabled is false · modules/launcher/InkformStage.qml, InkformResultsFx.qml · qmlformat
- C-ARCH-1 (DynamicBar) · isSectionPinned's reveal-mode table moved to BarGeometry.sectionPinned (0 mismatches over all modes × sections); 729 → 719 lines, under the 720 exemption · modules/DynamicBar.qml, modules/bar/BarGeometry.js · dynamic-pill-check, geometry, bar-keys, notch-fit PASS
- Checks · tools/overview-check.mjs: allow Quickshell's newer "Cannot connect to hyprland" offscreen line (no overview file changed). tools/music-check.mjs: expect "Song" for "05 Song.flac" (R-6 drops the track number). inkform-launcher-check back under 325.
- Follow-ups filed in Beads: chameleon-k7j (CanvasOverview split), chameleon-mrv (NetworkService/Bluetooth split), chameleon-es5 (DynamicBar further), chameleon-0sf (one overview, product call), chameleon-ukh (one notification drawer, product call).


## 2026-12-08 follow-up (user round 2)
- Wallpaper "can't change": skwd-walld.service ran skwd-wall-still (layer skwd-paper) over awww, hiding every native apply. User chose Chameleon: `systemctl --user disable --now skwd-walld.service`. Re-enable with `systemctl --user enable --now skwd-walld.service` if Skwd is wanted again.
- Lock: Super+L now runs `tools/lock.sh --fx` (Panic's 380 ms glitch via hypr/scripts/screen-fx.sh, then lock). Super+Escape stays Panic. hyprland.lua backup: hyprland.lua.bak-2026-12-08-superl.
- Daybreak notification rail removed (DaybreakInbox, DaybreakInboxContent, DaybreakEntry deleted); NotifHistory is the one drawer on every skin. Its broken PanelHeader edit (onPageDownPressed) had stopped the live shell from hot-reloading since ~17:01. pen-daybreak-check / pen-mounts-check updated.
- Overviews: `chameleon workspaces` (Super+Tab) opens the bar's compact overview, again grows it to the full canvas, again closes; bars without an overview trigger go straight to full. New IPC `overviewFull`. Compact popout has a FULL VIEW button + key hints.
- Splits: NetworkService 497→336 (services/net/NetBluetooth.qml, NetVpn.qml, NetRates.qml); DynamicBar 719→693 (modules/bar/BarBentoHost.qml). Verified: net-parse/netlist-sync/network-settle, bento/control-center/dynamic-pill/bar-presets/state/bar-popouts/bar-overview checks, offscreen NetworkService probe, QA-copy load + Bento open/close.
- Toasts + NotifHistory sat a whole bar too low: exclusiveZone 0 with ExclusionMode.Normal let Hyprland push them below the bar AND the margin added topBarReservedHeight again. Now ExclusionMode.Ignore.
- Compact overview drag now matches the canvas: GridDrag.qml (new) reuses CanvasDragLayer (proxy card + SPLIT/STACK/FLOAT previews), drop calls Hypr.moveWindowWithLayout with the chosen mode; DragGhost no longer used there. Proxy lifts above the pointer when it would cover the chips.
- Notification drawer/toasts: topClearance now ignores the centre notch's dip (sat 11 px + reserved lower); 6 px under the bar strip.
- Bell second click closed then reopened the drawer (its focus grab cleared on the bar click first): Ui.notificationsGrabClosedAt guard.
- Overview SPLIT/STACK/FLOAT never applied (legacy "layoutmsg preselect" fails under Lua; only touched the active ws). New tools/overview-place.py: move, then togglesplit on the moved window when dwindle chose the wrong side (focus restored in the same eval), float = 60%x65% centred. Tested on throwaway kitty windows on ws 18/19.
- CanvasDragLayer chips redesigned (DROP AS panel, larger previews with tiles, captions, fade/rise in, WS label); proxy parks beside the panel when it would cover it.
