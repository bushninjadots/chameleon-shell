# Chameleon Shell functional and visual audit

Audited commit `1ea576f` on `audit/full-20261129`. Hyprland reported one attached monitor, `eDP-1`, 1920×1080 at scale 1. The audit instance used a copy of the backed-up configuration. The existing bezel setting locks its configuration across presets, so the preset captures include that bezel where enabled.

**Coverage is partial.** The [coverage matrix](inventory.md) records the evidence and untested dimensions per item. A successful IPC reply shows that the method returned. It does not by itself demonstrate that the UI changed or persisted.

| Area | Pass evidence | Fail evidence | Untested scope |
|---|---|---|---|
| Static and runtime startup | Geometry suite, 32 Herdr assertions, file ceilings, main smoke | Lock preview warning, source-rule violations, raw lint import diagnostics | Exhaustive semantic, font, dead-code and duplicate-logic review |
| Presets | 11 apply calls with readback and captures | Clock ink offset in the cockpit cases described below | Full state A→B→A, override semantics, palette sampling |
| Surfaces | Smoke IPC sequences and screenshot evidence for media, edit dock and six SYS.CFG tabs | Smoke misses one warning | Complete pointer/keyboard and exclusivity coverage |
| Settings and IPC | Read attempts, example set/unset, three restarts with spot checks | Invalid base64 JSON and negative radius stored verbatim | Every value, restart per setting, inheritance and two-way UI sync |
| Visual | Preset captures, contact sheets, centre-strip samples and two AE comparisons | See visual findings below | Exhaustive palette, pixel, motion and join checks |
| Restoration | See the final restoration log | Initial shell restoration needed correction | Actual lock and power actions intentionally excluded |

| Area | PASS | FAIL | PARTIAL | UNTESTED |
|---|---:|---:|---:|---:|
| components | 0 | 0 | 0 | 19 |
| lock | 0 | 1 | 0 | 0 |
| modules | 0 | 0 | 4 | 108 |
| presets | 0 | 0 | 11 | 0 |
| services | 0 | 0 | 0 | 26 |
| tools | 2 | 1 | 0 | 15 |
| IPC | 0 | 2 | 16 | 13 |
| setting | 0 | 1 | 269 | 0 |
| frame matrix | 0 | 0 | 0 | 126 |
| arc face | 0 | 0 | 0 | 5 |
| bar shape/mode | 0 | 0 | 0 | 11 |
| frame capture | 0 | 0 | 63 | 0 |

## Findings and fixes

| ID | Severity | Area | Exact repro and evidence | Suggested fix |
|---|---|---|---|---|
| CH-A01 | Major | IPC validation | `qs ipc -p <audit-worktree> call chameleon setb64 geometry global.cornerRadius invalid` replies with exit 0 and logs `SyntaxError: JSON.parse: Parse error`. Expected a handled failure and no uncaught exception. [Fresh shell log](logs/fresh-shell.txt), `shell.qml:153`. | Validate and decode before mutation and return a caller-visible error. |
| CH-A02 | Major | Setting persistence | `qs ipc -p <audit-worktree> call chameleon set geometry global.cornerRadius -999` followed by `get geometry global.cornerRadius` returns `-999`, also written to disk. Expected rejected or canonicalized input. Geometry still clamps the rendered radius in `components/Geometry.js:83`. [IPC evidence](logs/capture-run.txt), `services/ShellState.qml:162`. | Validate on the write path and retain the renderer clamp as a separate bounds check. |
| CH-A03 | Major | Smoke verdict | `bash tools/smoke.sh --lock` reports no warnings despite `WARN scene: QML Image at @shell.qml[162:9]: Cannot open: file:///run/user/1000/chameleon-lock-snap-eDP-1.jpg`. [Runtime log](logs/smoke-lock-runtime.txt), `tools/smoke.sh:63`. | Count runtime warning levels and failed IPC or preview exits. |
| CH-A04 | Minor | Lock preview | `bash tools/smoke.sh --lock` references an image that the preview runner never creates. Expected a clean preview using the intended fallback. [Runtime log](logs/smoke-lock-runtime.txt), `lock/shell.qml:162`. | Bind an empty source in preview when no snapshot is supplied. Keep the lock shell self-contained. |
| CH-A05 | Major | Clock placement | `qs ipc -p <audit-worktree> call chameleon preset cyber-cockpit` shows bright clock text at x=860–918, centre x=889.5, 70.5 px left of screen centre. HUD Max shows the same text bounds. The containing notch is wider and its centre differs from the clock. [Cyber Cockpit](shots/presets/cyber-cockpit.png), `modules/DynamicBar.qml:435` and `:547` are relevant layout paths; exact allocation cause requires item-level geometry tracing. | Measure the clock slot and notch separately and reserve balanced slots when the clock is meant to be the focal centre. |
| CH-A06 | Minor | Token contract | Open any double-bevel container and inspect its three highlight stops. Their sources are fixed white literal RGBA values. [Static scan](logs/static-candidates.txt), `components/AdaptiveContainer.qml:150`. | Put approved bevel highlight tokens in `services/Theme.qml`. |
| CH-A07 | Minor | Lock typography | In `bash tools/smoke.sh --lock`, the clock uses a literal 40 px and the labels use literal 8 and 9 px. The compact font contract requires a token scale. [Static scan](logs/static-candidates.txt), `lock/shell.qml:145`, `:218`, `:221`. | Use named local lock tokens so the preview and lock remain standalone. |
| CH-A08 | Minor | Idle polling | Leave all drawers closed. Source review shows one-second and fifteen-second network timers running continuously, including probes for data a hidden surface may not use. Per-process impact was not measured. `services/NetworkService.qml:120`, `:170`, `:289`. | Keep lightweight live link state event-driven and add demand tracking for rate sampling and list probes. |
| CH-A09 | Minor | HUD rendering | `qs ipc -p <audit-worktree> call chameleon hud optical_gauge on` selects a HUD renderer with Canvas. The scope redraw includes static calibration marks in the same paint pass. The architecture reserves Canvas for visualizers and radial dial rendering. `modules/hud/OpticalGaugeWidget.qml:103`, `:209`. | Move fixed marks and chassis geometry to Shapes or Repeaters and preserve dynamic trace updates. |
| CH-A10 | Minor | Clock settings | The clock binds to `Qt.formatDateTime(clock.date, "hh:mm AP")` and a single `SystemClock`; no setting read controls time format or timezone at that call site. `modules/bar/ClockModule.qml:10`, `:18`. | Bind explicit format and timezone settings with defaults preserving current output. |

The historical user journal contains a `hudPerimeter` binding loop and a `rulerBar is not defined` warning. They were not reproduced in the main smoke run and are historical observations. The lint invocation covered all 145 tracked QML files. It produced extensive unresolved `qs.services` diagnostics and dependent unqualified-access findings, so those diagnostics cannot be treated as 1:1 runtime defects.

## Visual measurements

The table samples a fixed top-centre strip. Bright-pixel bounds locate clock ink when the clock is the only qualifying mark. In dense layouts they can include other marks. These bounds do not measure the full module or certify baseline alignment. Centre-strip contrast compares nominal white to the most frequent pixel in the strip. On transparent presets the sample can be wallpaper, so these are screening figures rather than label-specific WCAG verdicts. The drawer bbox shows pixels changing by at least 30 RGB levels in a Central 850×550 crop starting at y=55. Its top can be clipped by the crop.

| Preset | Centre high-contrast marks bbox | Offset from x=960 | Most common centre-strip pixel | Centre-strip white contrast | Telemetry changed-region bbox |
|---|---|---:|---|---:|---|
| brutalist | 923,7 59×9 | -7.5 px | #111214 | 16.72:1 | 745,55 430×187 |
| concept-clean | 923,12 59×9 | -7.5 px | #191417 | 16.24:1 | 745,55 430×197 |
| concept-telemetry | 884,12 152×22 | +0.0 px | #191417 | 16.24:1 | 745,55 430×197 |
| cyber-cockpit | 860,18 59×9 | -70.5 px | #1e1619 | 15.82:1 | 745,55 430×217 |
| glass-pills | 923,15 59×9 | -7.5 px | #eb5963 | 3.05:1 | 745,55 430×197 |
| hud-max | 860,18 59×9 | -70.5 px | #1c1618 | 15.91:1 | 745,55 430×217 |
| minimal-islands | 923,15 59×9 | -7.5 px | #231819 | 15.40:1 | 745,55 430×197 |
| monochrome-wireframe | 923,18 59×9 | -7.5 px | #ef5a60 | 2.97:1 | 745,55 430×217 |
| rounded-islands | 923,15 59×9 | -7.5 px | #eb5963 | 3.05:1 | 745,55 430×197 |
| tactical-cockpit | 850,12 220×38 | +0.0 px | #1c1618 | 15.91:1 | 745,55 430×217 |
| whisper-minimal | 931,24 58×9 | +0.0 px | #321d1f | 14.07:1 | 745,55 430×213 |

The raw ImageMagick absolute-error comparison found 454,639 differing pixels for Minimal Islands and 439,416 for Cyber Cockpit. The reference shows a terminal, dark wallpaper and larger Figma geometry. The test desktop is blank with its existing wallpaper and uses the compact geometry spec. The result is a full-render difference count rather than a shell-error count. The remaining four primary renders and secondary renders are absent from the checkout. [AE log](logs/design-ae.txt) · [Preset contact sheet](shots/contact-idle.png) · [Telemetry contact sheet](shots/contact-telemetry.png)

The frame sweep captured 126 edge crops across 63 cases (three bar configurations × three modes × seven borders) using the islands shape and existing module overrides. Appearance and seam compliance remain ungraded. The first crop attempt failed because this grim build rejects combining `-o` and `-g`. The retry supplied geometry only. [Top-bar contacts](shots/contact-frames-top.png) · [Bottom-bar contacts](shots/contact-frames-bottom.png) · [Retry log](logs/frame-retry.txt)

## Runtime and restoration

After three fresh audit-instance starts, all three returned top height 30, floating frame mode for both bars, and reduced motion false. These match the sampled pre-restart configuration. The first crop attempt independently forced fused mode, which also survived its three starts. Restart coverage was spot-checked on these three keys. Complete state equivalence per restart remains unverified. The successful frame run ended with workspace 2 restored, service active, IPC reachable, `general:gaps_out` restored to `0 15 15 15`, and `diff -r` against the preflight backup exiting 0. Launcher history advanced while the audit ran. The later version was retained alongside the backup before restoring the requested original bytes. [Restoration evidence](logs/frame-retry.txt)

## Coverage still due

- **Settings and persistence.** For each inventory leaf, vary valid and invalid inputs with IPC, check the corresponding UI control against IPC readback, confirm the 200 ms write, restart with that value, and restore it. For inheritable keys, remove module and bar overrides in sequence and verify the inspector parent value and reset action. Exercise the SYS.CFG Keep, Revert and timer expiry paths from a geometry control. The current inventory provides candidate control locations and still needs verified range and reader classifications.
- **Pointer, keyboard and drawers.** Click NET and VOL, use Super+E to drag a module and open its inspector, and test every click button, scroll direction, hover and tooltip. Check Esc, launcher filtering, outside-click dispatch and exclusive surface handoff. Traverse all corner arc faces. Inject representative notifications and test action callbacks with a disposable sender. The input tools were not present.
- **Presets and frame geometry.** Compare full domain snapshots across A→B→A. Drive explicit per-island `frameAttach` values and each bar shape, test each paired top and bottom mode, and open each drawer before pixel-checking joins. Measure actual element bounds, insets, spacing, 1 px strokes, vertical centres and text baselines. Compare primitives side by side and record at least 5 seconds of clock and meters.
- **Palettes and hardware.** In a controlled session, vary dark, bright and desaturated wallpapers and restore the original wallpaper and Matugen outputs. Repeat measurement near actual labels, with pressed, hover, active and disabled controls. Toggle real Wi-Fi, Bluetooth and sink availability, use disposable MPRIS players, and simulate dependency failures with an isolated service environment. No active network or power action is needed for the initial smoke check.
- **Performance and compositor.** Sample CPU, RSS and child processes with drawers closed and open, repeat over a 10-minute focus/workspace loop, and test reduced motion and actual exclusive-zone behavior. Attach a second display for runtime coverage. Static composition uses `Variants` over `Quickshell.screens` and finds the focused monitor in the drawer handler, which leaves independent focus, differing scales, and hotplug unverified.
- **IPC with side effects.** Verify safe reset and test capture modes without retaining personal screen content. Use the lock preview only. Open and close the Power menu without selecting actions.

## Independent fix waves

1. IPC validation and mutation semantics in `shell.qml`, `services/ShellState.qml` and state schemas. Replay invalid payloads, persistence and inheritance checks.
2. Smoke verdict and lock fallback in `tools/smoke.sh` and `lock/shell.qml`. Re-run both smoke modes and confirm the lock preview exits with no warning.
3. Clock geometry and configurability in `modules/DynamicBar.qml`, `modules/bar/ClockModule.qml` and state/UI settings. Recheck pixel placement and time controls across presets.
4. Token and rendering cleanup in `services/Theme.qml`, `components/AdaptiveContainer.qml`, `modules/hud/OpticalGaugeWidget.qml` and `lock/shell.qml`. Repeat targeted crops.
5. Refcounted network sampling in `services/NetworkService.qml` and its visible consumers. Compare process telemetry and verify live fallback states.

No application changes were made during this audit.
