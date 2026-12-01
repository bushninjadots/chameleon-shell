# Matugen status ink (bd chameleon-9tv.2)

Date: 2026-12-01 · Branch `fix/matugen-status-ink` · Not merged; live colours not regenerated or changed.

## Change
`matugen/chameleon.json`: `accentNominal` / `accentWarning` now use the dark-scheme **foreground** roles
(`colors.nominal.dark`, `colors.warning.dark`) instead of the container roles. `Theme.nominal` / `Theme.warning` are
drawn as ink (labels, meters, strokes) on the chassis, which is what foreground roles are for; containers are fills.

## Test (hook-free, isolated)
`node tools/matugen-ink-check.mjs` renders only this template with a temporary Matugen config (same custom colours as
`~/.config/matugen/config.toml`, no post hooks, no other templates, temp HOME/XDG dirs, output in a temp dir), for 5 seeds,
and checks WCAG contrast against `chassisElevated` and `chassisBase` (minimum 4.5:1). The live outputs' mtimes were checked
before and after (unchanged, 10:18:47).

| | before (container) | after (foreground) |
|---|---|---|
| on chassisElevated | 1.57–1.65:1 (20 failures) | ≥ 4.5:1 for all seeds |
| on chassisBase | 2.00–2.09:1 | ≥ 4.5:1 |

After, per seed (nominal / warning / chassisElevated):
`#4a6cff` a3d397 / fbba73 / 242529 · `#ff5a36` c8cc78 / fbba73 / 2c2321 · `#2fbf71` a5d396 / ddc56e / 242925 ·
`#b05cff` c8cc78 / fbba73 / 272428 · `#d8c8a8` c8cc78 / e9c16c / 2d2820.

## Lint / follow-ups (not changed here)
1. **Nominal and warning hues can converge.** With `blend = true` both custom colours are pulled toward the seed hue. On warm
   seeds nominal lands on olive-yellow (`c8cc78`) next to an amber warning (`e9c16c`), so "healthy" and "fault" differ mostly
   by lightness. This predates the fix (containers were `474a01` vs `5c4300`). Options: `blend = false` for warning (Theme.qml
   already says warnings are never hue-shifted), or a hue-distance guard in this check.
2. **Kitty** (`matugen/kitty.conf` color2/3/10/11, ANSI green/yellow) had the same container roles: 2.03–2.09:1 on the kitty
   background. Fixed in a second commit with the same foreground roles; the check now also renders kitty.conf (RED 20 → GREEN).
3. Takes effect at the next Matugen run (wallpaper change); merge decides when.
