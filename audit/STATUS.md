# The first audit's findings, checked again

[REPORT.md](REPORT.md) listed fourteen findings for commit `1ea576f` (2026-11-29). Checked against the code of `f339fbd` on
2026-12-28 by reading it and running the checks named here. "Closed in code" means nobody measured it again on a screen.

| ID | Was | Now | Evidence |
|---|---|---|---|
| CH-A01 | invalid base64 crashed `setb64` | closed | `IpcParse.parseB64Arg` answers `ERR: invalid base64 payload` |
| CH-A02 | radius -999 was stored | closed | `ShellState.set` asks `StateValidator` first: "out of range 0..999" |
| CH-A03 | the smoke test missed warnings | closed | `tools/smoke.sh` fails on any `WARN`, `CRITICAL` or `Cannot open:` line |
| CH-A04 | the lock preview opened a missing picture | closed | `lock/SealFace.qml` has no snapshot in a preview |
| CH-A05 | clock off centre in two presets | gone | both presets (`cyber-cockpit`, `hud-max`) were removed |
| CH-A06 | fixed white in the double bevel | closed in code | `AdaptiveContainer.qml` takes the inner line from the border's own colour |
| CH-A07 | literal font sizes on the lock screen | closed in code | named sizes in `lock/SealFace.qml` |
| CH-A08 | network timers ran for nobody | closed | `rateUsers` / `scanUsers` in `NetworkService.qml` |
| CH-A09 | the gauge drew everything on a canvas | gone | the HUD gauge was removed |
| CH-A10 | no choice of clock format or time zone | closed | `layout.clockFormat`, `layout.clockTimezone` |
| CH-A11 | the corner arc overlapped the tabs | gone | the corner arc was removed |
| CH-A12 | floating islands touched the frame | closed in code | `BarGeometry.floatOffset`; regraded in REPORT.md at the time |
| CH-A13 | an empty island stayed visible | closed in code | `SectionStrip.qml` shows a group only when it has a module |
| CH-A14 | the inner bevel ran into the text | closed in code | `bevelInset` is smaller under 32 px |

What that report called "coverage still due" now stands in [docs/TESTING.md](../docs/TESTING.md): what runs by itself, and what
needs a real desktop. Still open from it: a second monitor, a screen reader, the graphics card, and a long run.
