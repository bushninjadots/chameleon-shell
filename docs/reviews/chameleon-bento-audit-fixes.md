# Bento Control Centre audit fixes

2026-12-01 · Follow-up to the [visual and interaction audit](chameleon-bento-control-centre-audit.md)

| Audit items | Implemented |
|---|---|
| BC-01, BC-02 | The 600 px panel gives the schedule its measured content height. Panels under 540 px use a controls-first single column with a visible scroll indicator. The width helper respects the bar width, and popup height accounts for screen height and attachment. |
| BC-03, BC-04, BC-05 | The Wi-Fi and Bluetooth tiles have distinct toggle and OPEN targets. Each action has one focus stop, with checked state on the toggle. Wi-Fi reports radio state separately from link state. Radio, Bluetooth device, and VPN errors have contextual messages. Pending requests reject duplicates. |
| BC-06, BC-13 | Detail views focus Back on entry, return focus to the initiating control when available, and start at the top. Outgoing panels stop accepting input during their exit. Bluetooth distinguishes adapter unavailable from an adapter that is off. |
| BC-07, BC-08 | The header has larger actions and a visible DONE state. Reset offers Undo while the panel stays open. Edit mode shows keyboard instructions, restores focus by card ID, wraps hidden-card chips, and scrolls the viewport or a bay when a drag approaches its edge. |
| BC-09, BC-10 | The idle media card gives up its blank spectrum band. Playback capability controls which transport buttons are enabled. The faster-read controls and Notes input use the 11 px drawer text role. |
| BC-11, BC-12 | Open uses a shared fade for the morphed outline and content, with short travel for detached panels. The extra reveal and navigation glint were removed. Joined glass gets an opacity floor, and frameless detached panels get a local text backing. |
| BC-14 | CPU and memory show an unavailable mark before valid readings. Profile picker failures get a separate wrapping message below the banner. |

## Validation

- [600 px Home](chameleon-bento-fix-evidence/narrow-home.png) shows all six rows of the calendar. The schedule bay measures 299 px against 299 px of content. Before the fix it measured 150 px.
- [476 px Home](chameleon-bento-fix-evidence/compact-home.png) shows the controls first and has a visible scroll indicator. [820 px Edit](chameleon-bento-fix-evidence/wide-edit.png) shows the new action and keyboard instruction. Local profile text is masked in Home screenshots.
- Nested Hyprland opened Home, Wi-Fi, Bluetooth, and Audio through a test IPC route directed to the bottom bar. The popup reported a negative Y anchor and fully settled progress for all four with reduced motion enabled. The nested compositor capture timed out for the bottom pass, so this check confirms runtime geometry and state.
- An isolated Quickshell fixture with mocked `nmcli` and `bluetoothctl` confirmed pending radio state, adapter-off detection, and the four contextual Wi-Fi radio, Bluetooth radio, VPN, and Bluetooth device failure messages.
- `node tools/net-parse-check.mjs`, `node tools/bento-check.mjs`, `node tools/control-center-check.mjs`, `node tools/qml-comment-check.mjs`, and `git diff --check` passed. QML review lint ran with Quickshell import-resolution and style findings. The live configuration loaded and accepted Home → Wi-Fi → close IPC smoke checks.

Still unverified on a multi-head physical rig: live Orca screen-reader navigation, compositor fractional scaling (`1.25x–1.75x`) pixels, and FBO captures over photo wallpapers (`offscreen` QPA skips `grabToImage`).

Follow-up sweep (`node tools/audit-sweep-verify.mjs`, see [chameleon-audit-sweep-report.md](chameleon-audit-sweep-report.md)):
- Verified `0` remaining interactive QML files missing `Accessible.*`, `24px` hit areas on `ParametricSlider` & `TrayModule`, `25` `Accessible` nodes mounted in `BentoSlab`, and active `at-spi` on host.
- Executed offscreen E2E Bento keyboard (`w`, `a`, `back()`, `e`, typing guard), physical `beginDrag`/`updateDrag`/`endDrag` (`notes` → bay 0), and `Reset`/`Undo` action cycling.
- Verified V-12 grow-from-tab morph in `tabs` mode (`BentoControlCenter.qml` + `Module.hostInfo`), multi-monitor / fractional scaling math (`1.0x–1.75x` + `screenProfiles`), all 9 preset contrast floors over `#111214` / `#F5F2EB` / `#888C92` (`8.79:1 – 16.72:1`), 40-frame delta timing (`p50=16ms`, `max=17ms`), and mocked `nmcli`/`bluetoothctl` error propagation.
