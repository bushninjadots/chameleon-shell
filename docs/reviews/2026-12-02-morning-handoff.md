# Morning handoff — 2026-12-02 (02:30–08:10 CET)

Written by t4y, reviewed and merged by t50. Main was at `631512b` when the
handoff arrived; `aac47c1` adds this file. Nothing here is a new code change.

## Merged since 02:30 (feature commits; doc checkpoints omitted)

| Workstream | Commit | What landed |
|---|---|---|
| WS2 performance | `d67fa47` | cava runs only during playback; SYS.CFG lazy-loaded (merges `e9ee1ed`, `af8b983`) |
| WS3 visual | `d423311`, `34a87b2` | glass floor in island / tactical / herdr; Wi-Fi rows edited in place + startup motion settle (`61aa394`, `85e9bc5`) |
| WS4 motion | `2bcb61f` | Bento close reverses mid-flight instead of swallowing the press (`d28075c`) |
| WS5 coverage | `de886a3`, `a01f411`, `7d6a01e`, `3e07b6f`, `ad8547e`, `3c9ba21` | keys return to the real opener; IPC get/set/dnd/bento validation; hotplug wallpaper; PAM multi-prompt; 4x2 memory verdict + skillshare trace; visual audit index (merges `c8dbd3e`, `e38c1b3`, `cd95329`, `3e8f9e3`, `0e0052a`, `d86d413`) |
| Library | `4b28a18` | safe local + public-domain library panel (`4aeccdd`) |
| Drawer retirement | `71008f7` | TacticalIsland and `drawer()` removed; Bento `glassChassis` cleaned (`c5d8351`) |
| Bento perf | `be5361f`, `a86b6f6` | card reload guard + lazy subtrees; a11y walk depth fix (`af2ecb6`) |
| Bar contract | `9c1f6be` | updates/shot/record: BarWell, tab focus, rail forms (`7adf37f`) |
| Rail keys | `65839dc` | F6 / Shift+F6 rotate top → right → bottom → left (`fc63bbd`) |
| Wheel input | `36a260e` | steps per notch / px, not per event (`0facbcf`) |
| Rail forms | `af95ce3` | layout + audio meter rail branches; audio meter was the clipping cause (`a0d66ee`) |

Closed without code: `4x2` (cgroup accounting, not a leak), `7b7` (already in
`b60b620`), plus `mrt`, `9tv`, `kmv`, `mdm`, `if6`, `89x`, `j8t`, `rdx`, and the
`xg3` epic (all six workstreams delivered).

## Open items

| Bead | State |
|---|---|
| `7m7` lock PAM multi-prompt | code merged (`3e07b6f`); needs **one supervised real second-factor check**. Never run the live lock unattended |
| `e9o` item 1 | **user call**: launch apps outside `chameleon.service` (`systemd-run --user --scope` or a launcher wrapper) and/or revisit `KillMode=process`. herdr-app holds ~665–681 MB swap inside the unit, and its skillshare panel re-runs `codex plugin list` (~153 MB) on show/ops **and every 20 s while visible** (`POLL=20000`) |
| `3ds` | environment: AT-SPI registry activation fails ("unit failed"); re-login or start `at-spi2-registryd` on the current a11y bus. No repo change |
| `x0m` | user Hyprland bind for `qs ipc … call chameleon barKeys` |
| `26s` | residual coverage: full settings-mutation + restart matrix, broader UI walk, complete visual joins, palette/perf matrix |

## Residual risk

- `7m7` is preview-verified only; a real OTP/fingerprint stack is untested.
- Wheel thresholds (60 px workspaces, 20 px volume, 400 ms player cooldown) are
  untested on a physical touchpad.
- Not covered: spoken Orca walk, a physical second monitor (only headless 1.5×),
  notch-motion per-frame relayout on a layout that uses it, V2 `textSecondary`
  contrast on near-white wallpapers (design call).
- An enabled bottom bar with no modules still joins the F6 ring.

## Recommended next

1. With the user present: the `7m7` supervised second-factor check, and the
   `e9o` item-1 decision (cheapest win: run herdr-app via
   `systemd-run --user --scope` so its swap and codex polls stop counting
   against the shell).
2. Then `26s` with the settings-mutation + restart matrix, reusing the WS5
   QA-copy harness.
