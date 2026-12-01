# Audio spectrum stale-frame fix (bd chameleon-9tv.4)

Date: 2026-12-01 · Branch `fix/audio-spectrum-stale` · Worktree `.worktrees/audio-spectrum-stale` (base `b6679d5`) · Not merged or pushed; no live audio or desktop state changed.

## Root cause
In `services/AudioService.qml`, `root.spectrum` was reset to zeros only when `spectrumActive` transitioned to `false` (`onSpectrumActiveChanged`).
1. **Genuine provider exit while still wanted:** When `cavaProc` exited (crash, missing binary, or EOF) while `spectrumUsers > 0`, `cavaProc.onRunningChanged` scheduled `cavaRetry` (up to `cavaRetries < 5`), leaving the last nonzero `root.spectrum` bins visible across the backoff window and indefinitely once the retry cap was reached.
2. **Intentional stop with trailing stdout:** Setting `cavaProc.running = false` delivers `SIGTERM` asynchronously; any line flushed to stdout before the child finished exiting still hit `SplitParser.onRead` and repopulated `root.spectrum` after `onSpectrumActiveChanged` had cleared it.

## Change
- Added `AudioService._clearSpectrum()` to reset `root.spectrum` to a zeroed `spectrumBins` (32-element) array only when not already all zeros (avoids redundant `onSpectrumChanged` emissions).
- Updated `cavaProc.onRunningChanged` (when `!running`) to call `root._clearSpectrum()` before checking `root.spectrumActive && root.cavaRetries < 5` to start `cavaRetry`.
- Guarded `SplitParser.onRead` with `if (!root.spectrumActive || !cavaProc.running) return` so late stdout after an intentional stop cannot overwrite the cleared baseline.
- Preserved existing `spectrumUsers` demand refcount, `cavaRetry` exponential backoff (`3000 * 2^cavaRetries`, cap 5), and `onSpectrumActiveChanged` reset behavior.
- Reordered `cavaProc` handlers (`command`, `stdout`, then `onRunningChanged`) and placed `_clearSpectrum()` before `PwObjectTracker` to satisfy QML declaration order (`ORD-1`).

## Verification (isolated offscreen fixture, no live audio/desktop changes)
`node tools/audio-spectrum-check.mjs` runs four parallel `quickshell --no-color` scenarios with `QT_QPA_PLATFORM=offscreen`, `WAYLAND_DISPLAY` unset, a temporary `XDG_RUNTIME_DIR` (`AudioService.sink === null`), and a mock `cava` binary on `PATH`:

| Scenario | Before fix (RED) | After fix (GREEN) |
|---|---|---|
| `crash-and-retry` (exit 1 while `spectrumUsers === 1`, then 3s backoff retry) | `FAIL ... after exit stale spectrum max=0.8` | `PASS` (cleared to 0 on exit; retry recovered to `0.4` and reset `cavaRetries` to `0`) |
| `retry-cap-eof` (exit 0 at `cavaRetries === 5`, then `1→0→1` re-demand) | `FAIL ... postEof stale spectrum at retry cap max=0.75` | `PASS` (cleared to 0 at cap, stayed idle, re-demand launched run #2 at `0.55`) |
| `intentional-stop-trailing` (`spectrumUsers = 0` with `SIGTERM`-trapped trailing `99;...` stdout) | `FAIL ... trailing frame accepted after intentional stop max=0.99` | `PASS` (all bins stayed `0`, no spurious retry past 3.4s) |
| `refcount-and-cancel-retry` (`0→1→2→1→0` refcount + stop during pending backoff) | `FAIL ... afterExit stale spectrum with 1 user max=0.6` | `PASS` (kept live at `2→1`, cleared on exit at `1`, cancelled pending retry on `1→0`) |

- `node tools/qml-comment-check.mjs`: passed (`no swallowed assignments`).
- Qt QML Review (`qt_qml_lint.py --summary --qmllint --diff=main`): 0 findings on changed lines (`services/AudioService.qml` is 163 lines, within the 350-line service ceiling); full-file `ORD-1` on `cavaProc` resolved; inline A1–A7 analysis found 0 defects (`>= 60` confidence).
