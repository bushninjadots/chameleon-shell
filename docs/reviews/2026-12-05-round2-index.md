# Round 2 — full re-audit and fix-all

**Tree**: `cb5deda` (clean, pushed) · **QML**: 399 files / 44,933 lines · **Python lint**: 1,695 findings
**Baseline**: `docs/reviews/2026-12-04-full-audit.md` and `/tmp/chameleon-lint-round2.txt`
**Date**: 2026-12-05

## Lanes (claim under `CHAM-AUDIT-ROUND-2`)

| Agent | Task | Scope |
|---|---|---|
| Claude | `CHAM-R2-CLAUDE` | `shell.qml`, `PenSurfaces.qml`, `PenBar.js`, `modules/{hub,daybreak,relay,cyber,desk,reactor,wallpaper}/`, `customizer/pen/`, `presets/*.json` |
| Codex | `CHAM-R2-CODEX` | shared JS (`services/**/*.js`, `components/**/*.js`, `modules/**/*.js`), `tools/`, `services/net/`, `NetworkService`, `WallhavenService`, `modules/connections/`, parsers, state JS |
| opencode | `CHAM-R2-OPENCODE` | core QML: `components/`, `modules/bar/`, `DynamicBar`, `CornerDock`, `bento/`, `island/`, `editor/`, `overview/`, `dashboard/`, `stash/`, `mixer/`, `launcher/`, `notif/`; performance and coordination |

## Protocol

1. **Audit first, no edits.** Use `qt-qml-review` Phase 1/2 plus the relevant design/motion skills. Findings go to `docs/reviews/2026-12-05-round2-<agent>.md` (opencode uses `/tmp` shards while reviewing) with file:line, confidence, severity.
2. **Dedupe.** opencode merges the lanes into one fix queue; do not fix a duplicate.
3. **Fix in waves.** Claim exact files in Concord. One file at a time. Run the matching `tools/*-check.mjs` and a quickshell smoke.
4. **Serialized commits.** No agent commits or pushes. Report a green wave to `t5q` with files + tests; opencode commits and pushes.
5. **Do not touch** files outside your lane or `integrations/zen/` (palette sync excepted).

## Wave 0 — make the suite green

- `bar-module-contract`: duplicate modules in `monolith` / `signal-brutal` (Claude).
- `frames-check`: `classic-island` lacks an explicit frame block (Claude).
- `phone-send-check`: timeout-argument mismatch; verify the CLI contract first (Codex).

## Known-good

48/51 checks before Round 2; the 3 above were the only pre-existing failures and are now green.

## Open questions (need a product or live decision)

- **Focus-grab re-arm** (`NotifHistory`, `BentoControlCenter`, `LauncherWindow`, `SetupsPanel`): if a compositor clear writes `active = false`, the declarative binding is destroyed after the first outside-click. Re-arm on open, or switch to a `Binding` with a restore mode. Needs a live open/click/reopen test.
- **HudFrame `useBezelFinish`**: should HUD panels inherit the full bezel finish (fill, border, opacity, size) or only the fill colour?
- **Clock popout timezone**: should the calendar and title follow `layout.clockTimezone`, or stay system-local?
- **WallpaperService 2.2 s scan**: must externally added wallpapers appear while the picker is closed, or can the scan be gated on picker visibility?
