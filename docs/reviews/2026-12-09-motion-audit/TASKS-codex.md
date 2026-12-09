# TASK — Codex — motion state validation

Bead: `chameleon-motion-state` · Read `docs/reviews/2026-12-09-motion-audit/REPORT.md` first.
Claim the bead before editing. Stay inside the files below.

## Fix

`theme.motion` accepts any value. `chameleon set theme motion nonsense` returns `OK`; the shell silently runs
M3 while the picker shows no selection and the badge shows the raw value.

1. `services/state/StateValidator.js`
   - Add a known list: `var motions = ["m3", "snappy", "fluid", "bouncy", "smooth", "fade", "pop", "zoom"]`
     (comment: keep in sync with `services/Theme.qml` `motionPresets`).
   - In the theme validation path, accept only `motions.indexOf(value) >= 0`; return
     `ERR: theme.motion must be one of m3|snappy|fluid|bouncy|smooth|fade|pop|zoom, got <json>`.
   - `undefined`/`null` keep the current "unset" behaviour; `null` is already handled by the caller, do not
     change unrelated paths.
2. `services/state/ThemeState.qml`
   - Update the `motion: "m3"` comment to name the allowed values (no schema change).
3. `tools/state-check.mjs`
   - Accept all 8 values.
   - Reject `nonsense`, `42`, `null` (and a case-mismatch such as `M3`).
   - Parse the keys of `motionPresets` out of `services/Theme.qml` and assert the validator's list matches,
     so the two cannot drift.

Do **not** edit `services/Theme.qml`, `components/Spring.js`, `modules/customizer/pen/*`, or
`modules/island/BarPopoutMath.js` — Claude owns those.

## Verify

```bash
node tools/state-check.mjs
bash tools/smoke.sh --static
/usr/lib/qt6/bin/qmlformat services/state/ThemeState.qml >/dev/null
```

If you test over IPC, use a disposable shell copy; do not change the live `state/theme.json`.

## Acceptance

- `node tools/state-check.mjs` passes with the new cases and the key-sync assertion.
- `bash tools/smoke.sh --static` is clean.
- No other files changed.

## Log

One line per fix in `docs/reviews/2026-12-09-motion-audit/fixes-motion-codex.md`:
`MOTION-1 · theme.motion validated against 8 keys + key-sync test · files · checks`.

Then `hc send t66` the coordinator: bead id, files, check results.
