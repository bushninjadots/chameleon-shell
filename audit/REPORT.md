# Chameleon Shell functional and visual audit

> **History.** This describes commit `1ea576f` (2026-11-29), not the shell today. Its open findings, checked again: [STATUS.md](STATUS.md).
> The tree today: [INVENTORY-CURRENT.md](INVENTORY-CURRENT.md).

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
| frame matrix (crops, after Wave 6) | 126 | 0 | 0 | 0 |
| arc face | 0 | 0 | 0 | 5 |
| bar shape/mode | 0 | 0 | 0 | 11 |
| frame capture (cases, after Wave 6) | 63 | 0 | 0 | 0 |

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
| CH-A08 | Minor | Idle polling | Leave all drawers closed. Source review shows one-second and fifteen-second network timers running continuously, including probes for data a hidden surface may not use. Per-process impact was not measured. `services/NetworkService.qml:120`, `:170`, `:289`. | **Fixed in `433d9fb`.** `rateUsers` gates rate sampling and `scanUsers` gates periodic status and Bluetooth probes. Link updates remain event-driven. |
| CH-A09 | Minor | HUD rendering | `qs ipc -p <audit-worktree> call chameleon hud optical_gauge on` selects a HUD renderer with Canvas. The scope redraw includes static calibration marks in the same paint pass. The architecture reserves Canvas for visualizers and radial dial rendering. `modules/hud/OpticalGaugeWidget.qml:103`, `:209`. | Move fixed marks and chassis geometry to Shapes or Repeaters and preserve dynamic trace updates. |
| CH-A10 | Minor | Clock settings | The clock binds to `Qt.formatDateTime(clock.date, "hh:mm AP")` and a single `SystemClock`; no setting read controls time format or timezone at that call site. `modules/bar/ClockModule.qml:10`, `:18`. | Bind explicit format and timezone settings with defaults preserving current output. |
| CH-A11 | Minor | Frame tabs × corner arc | Bottom bar in `tabs`: the right tab island rises the 29 px tab depth into the bottom-right corner arc. Its barcode draws over the arc caption `[333 \| 49]` and its top outline vanishes under the arc disc. The same modules sit clear below the arc in `fused`. Crops `bottom--tabs--*--bottom.png`, `both--tabs--*--bottom.png` (14). `modules/CornerArcWidget.qml:130`: with the bottom bar in the frame, the arc's bottom margin is `bezelRimBottom` only and ignores the tab reach. | Add the bottom tab reach (`ShellState.frameTabRestDepth("bottom")`) to the margin when the bottom frame mode is `tabs`. |
| CH-A12 | Major | Frame floating insets | In `floating`, every island's border is drawn flush against the bezel rim: rim stroke at x=7 / y=7 (`#404042`), island border at x=8 / y=8 (`#77515C`); right end island border at x=1911, rim at x=1912. Expected a detached island with its own gap inside the frame. The two adjacent strokes read as a double stroke on all seven borders. Crops `top--floating--*--top.png`, `both--floating--*--top.png`, `bottom--floating--*--bottom.png`, `both--floating--*--bottom.png` (28). `modules/DynamicBar.qml:544` (`stripInset` uses the screen-edge `inset` outside `tabs`), `:478-480` (island y falls back to `rawInset`; the rim offset is only applied by `hangsBelowRim` at `:456`, which is `tabs`-only), `:556-560` (single-bar x/y). | In `floating`, offset islands and single bars by the rim (`frameRim`, `ShellState.bezelBarX`) plus the bar inset, mirroring the `hangsBelowRim` path. |
| CH-A13 | Minor | Empty island (regression) | Current `main` only, not in the crops: a cluster whose only module is the visualizer draws an empty ~20 px chassis stub while nothing plays. Repro: islands bottom bar with `center: ["visualizer"]`, playback paused. Introduced by the CH-A05 fold (`159c6ae`): the visualizer folds to zero width but its island keeps `modPad * 2`. `modules/DynamicBar.qml:441` (cluster has no visibility rule), `:483` (width floor). | Hide a cluster whose section shows no module (`clSec.shown === 0`) outside edit mode. |
| CH-A14 | Minor | Double-bevel in compact bars | The double-bevel inner line (inset `borderSize + 3.5`) runs into module content in 22–30 px bars: it touches the cap tops of `SYS.STATUS` (bottom bar) and the workspace pill boxes (top bar). Crops `top--floating--double-bevel--top.png`, `both--floating--double-bevel--top.png`, `bottom--floating--double-bevel--bottom.png`, `both--floating--double-bevel--bottom.png`. `components/AdaptiveContainer.qml:117-123`. | Draw the inner bevel only when the body is tall enough to clear content (about 32 px), or use a 2.5 px inset below that. |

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

The frame sweep captured 126 edge crops across 63 cases (three bar configurations × three modes × seven borders) using the islands shape and existing module overrides. They are graded in [Frame matrix grading](#frame-matrix-grading). The first crop attempt failed because this grim build rejects combining `-o` and `-g`. The retry supplied geometry only. [Top-bar contacts](shots/contact-frames-top.png) · [Bottom-bar contacts](shots/contact-frames-bottom.png) · [Retry log](logs/frame-retry.txt)

## Frame matrix grading

Graded 2026-11-29 from the 126 archived crops (captured on `1ea576f`, archived outside the repo at `~/chameleon-audit-20261129/shots/frames/`) against attachment joins, mode fidelity and border rendering. Causes cite current `main`. Method: every border variant was AE-compared (3% fuzz) with `hairline` for the same configuration, mode and edge; identical clusters got one 2–8× inspection, and every differing crop was inspected at 2× with 8× zooms and pixel probes on joins. Configurations: `top` = top bar only, `bottom` = bottom bar only, `both` = both bars; the frame mode applies to both edges. A case (configuration × mode × border) fails if either of its two crops fails.

| Frame mode | Crops PASS | Crops FAIL | Cases PASS | Cases FAIL | Result |
|---|---:|---:|---:|---:|---|
| fused | 42 | 0 | 21 | 0 | Bar chassis suppressed; the bezel band takes the bar with one continuous inner edge and matched inner corners on both edges. |
| tabs | 28 | 14 | 7 | 14 | Islands extrude from the rim in one continuous outline (inverted on the bottom bar); shoulders join cleanly at 8×. Bottom-bar crops fail CH-A11. |
| floating | 14 | 28 | 0 | 21 | Islands keep their own chassis and borders, but every bar edge fails CH-A12 (no gap to the rim, double stroke). Edges without a bar pass. |
| **Total** | **84** | **42** | **28** | **35** | |

| Border mode | Crops PASS | Crops FAIL | Cases PASS | Cases FAIL | Notes |
|---|---:|---:|---:|---:|---|
| hairline | 12 | 6 | 4 | 5 | Crisp 1 px strokes. |
| double-bevel | 12 | 6 | 4 | 5 | Also CH-A14 on floating bar edges. |
| brackets | 12 | 6 | 4 | 5 | Corner clamps consistent. |
| accent | 12 | 6 | 4 | 5 | |
| glow | 12 | 6 | 4 | 5 | Halo stays inside the island gap. |
| dashed | 12 | 6 | 4 | 5 | |
| none | 12 | 6 | 4 | 5 | |

In `fused` and `tabs` all seven borders render identically (0–14 differing pixels, all in live meters): the bezel finish draws the bar there, as SYS.CFG states, so border modes are graded once per configuration in those modes. Every failure is geometric (CH-A11, CH-A12), which is why the border rows are uniform. CH-A13 is a current-`main` regression found while checking the empty bottom-centre island the crops show; it is not counted in the crop totals.

### Re-grade after fixes

- CH-A08: the audit-instance verification recorded in `433d9fb` reported `chameleon netDemand` as `rate=0 scan=0` at idle, with no `nmcli`, `bluetoothctl`, or `net-probe` spawns over 20 seconds. Opening Connections raised `scan` to 1 and populated the lists. Opening Tactical Island yielded `rate=1 scan=1` with live rate samples. Closing the drawers returned both counts to zero with no probe spawns over the next 18 seconds.

The 63-case sweep was replayed against Wave 6 with the original configuration payloads (504 IPC calls, 0 rejected, 126 crops) on a different wallpaper and with the live module overrides, so crops are graded on their own rather than diffed against the originals. Result: **126 / 126 crops, 63 / 63 cases pass.**

- CH-A12: floating islands now show a band of wallpaper between the rim stroke and their own border on all four sides, top and bottom bars, every border mode.
- CH-A11: in `tabs` the bottom-right island sits fully below the corner arc; the arc caption is clear.
- CH-A14: the double-bevel inner line clears `SYS.STATUS` by about 6 px in the 22 px bottom bar.
- CH-A13: the visualizer-only bottom-centre island is hidden while nothing plays (the original crops show the stub).
- `fused` and `tabs` look unchanged by the `SectionStrip` / `BarSection` extraction; border variants differ only by live content (clock, meters, a window under the bar).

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
5. **Refcounted network sampling (CH-A08), done in `433d9fb`.** See the re-grade above for idle and active-consumer evidence.
6. **Frame geometry (CH-A11..A14), done.** First extract `SectionStrip` from `modules/DynamicBar.qml` into `modules/bar/SectionStrip.qml` (the file sits at 719 of its 720-line ceiling). Then: CH-A12 floating insets (`DynamicBar.qml` / `SectionStrip.qml`), CH-A13 empty-cluster visibility, CH-A11 corner-arc tab clearance (`modules/CornerArcWidget.qml:130`), CH-A14 inner-bevel clearance (`components/AdaptiveContainer.qml:117-123`). Verify by re-running the 63-case frame sweep and re-grading with the same pixel probes (gap between rim stroke and island border ≥ the bar inset; no arc/island overlap in `tabs`), the CH-A13 repro, and both smoke modes.

Waves 1–5 were applied after this audit and merged in `2db7aef` (main, pushed at `5ecb622`).

No application changes were made during this audit.

## Audit sweep update (2026-12-02, CHAM-AUDIT-SWEEP)

Automated verification in [tools/audit-sweep-verify.mjs](../tools/audit-sweep-verify.mjs) (`17/17` pass) and [tools/overflow-route-check.mjs](../tools/overflow-route-check.mjs) (`2/2` pass; full details in [chameleon-audit-sweep-report.md](../docs/reviews/chameleon-audit-sweep-report.md)) closed the remaining **Palettes/Contrast**, **Hardware Faults**, **`LazyLoader`/RSS**, **Accessibility/Hit-Target/`+N` Overflow**, **Multi-Monitor `screenProfiles`**, **Performance Timing**, **V-12 Tabs Morph**, and **Lock R10** gaps:

- **Palettes, `contrastFloor` & bright-wallpaper screening (`chameleon-4ss` item 3):** `Theme.qml` + `Contrast.js` runtime verification passes `>= 4.5:1` across `base`, `surface`, and `elevated` (defaults: `muted = 4.69:1`, `textSecondary = 6.44:1`, `text = 13.18:1`; adversarial dark-on-dark `#282A30` on `#25282E` floored identically; `Theme.warning` stays exempt amber). Blended preset checks over `#111214`, `#F5F2EB`, and `#888C92` clear `>= 8.79:1` (`glass-pills`) and `13.87:1 – 16.08:1` on opaque/gradient presets.
- **Hardware & fault coverage:** Host probe (`nmcli radio = enabled`, `bluetoothctl Powered: no`, `wpctl = 0.00`) plus isolated failing `nmcli`/`bluetoothctl` mocks confirmed error propagation into `NetworkService.lastError` without blocking UI.
- **`LazyLoader` gating, performance & RSS (`chameleon-4ss` item 2):** [shell.qml](../shell.qml) (`194/200` lines) `LazyLoader`-gates `WindowFocusOverlay` and `ScreenBezelLayer`; offscreen toggle test verified `active=false`/`item=null` when off and `hyprctl layers` confirmed `chameleon-bezel` unmounted while disabled. Post-restart live `/proc` (`pid 3364576`) measured `VmRSS = 462 MB`, **`Anon = 332 MB`** (`-99 MB` anonymous RAM vs the Nov 29 `431 MB` baseline), `51` threads, `2` children (`nmcli monitor` + active `cava`); 40-frame offscreen timing measured `p50=16ms`, `p95=17ms`, `max=17ms`.
- **Accessibility, `+N` overflow & `screenProfiles` (`chameleon-4ss` 4–5, `chameleon-g6x`):** All interactive modules expose `Accessible.*`; `ParametricSlider` (`24px` height) and `TrayModule` (`24×24px`) meet 24px targets (`DESIGN.md` documents the compact bar exemption); `OverflowBadge.qml` routes `+N` to a scrollable `Flickable` view with focus return; `BarGeometry.effectiveProfile` handles narrow displays (`<= 1366px`), explicit `screenProfiles`, and fractional scales (`1.25x–1.75x`). Remaining physical-hardware limits (multi-head hotplug, live Orca speech, PAM session-lock transition) are recorded in [chameleon-audit-sweep-report.md](../docs/reviews/chameleon-audit-sweep-report.md).

## 2026-12-02 verification

The [frame, notch, and state follow-up](2026-12-02-frame-notch-state.md) records resting fused maximize clearance, mixed-scale output coverage, the nine paired frame modes, settings and preset round trips, and isolated IPC side-effect checks. It also links the remaining keyboard, overflow, and missing-preset IPC findings.
