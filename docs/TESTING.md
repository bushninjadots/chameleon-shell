# What is tested, and what is not

## By itself, on every push

`tools/ci-checks.sh` runs every `tools/*-check.mjs` and `*-check.py`, `lint-contract.mjs` and `audit-sweep-verify.mjs`, here and
on the base, and compares them. The run's summary page lists what passed, what was skipped and why, and which part of a passing
check was skipped. `tools/check-all.sh` does the same on your own machine, plus a parse of every QML file.

A check that needs something the machine lacks prints `SKIP <reason>` and exits 77. A wrong result is never a skip.
Expected on GitHub's machines: `keybinds` (no Hyprland) and `pen-wall` (no graphics card) skip. `perf-active-check.py` and
`reload-check.sh` read the running shell, so they are not started there at all; the summary says so.

Accessibility is measured in three separate places. None stands in for another:

| Level | Where | What it proves |
|---|---|---|
| Source | `a11y-check.mjs` | every click area has a role and a name, or repeats a control that has one; none written smaller than 24 px |
| Offscreen | `a11y-check.mjs` (Settings), `audit-sweep-verify.mjs` (Control Center) | the names are there and filled in once the page is built |
| Screen reader | by hand, below | that Orca reads it, in a sensible order |

## Only on a real desktop

Nothing here runs by itself. Each line says how to do it.

| What | How | Good when |
|---|---|---|
| The live shell took an edit | `tools/reload-check.sh` | "configuration loaded" |
| Every surface opens without a warning | `tools/smoke.sh --lock` (it restarts the shell) | `[OK]` |
| Processor, memory, graphics card | `python3 -I tools/perf-active-check.py --seconds 20 --audit`, at rest and with the surface open | compare the two |
| The overview's ink on a real graphics card | the line above with Super+Tab held open and music playing | the card's `avgBusyPct` stays near the resting value and moving is smooth |
| The visualiser screen on a real graphics card | the processor line above with the screen open and music playing, once for each look; then close it | every look is smooth, and nothing is used once it is closed |
| The music player on a real graphics card | the processor line above with Super+M open and music playing, once for each look; then pause | Record turns and Water moves smoothly, and paused it uses nothing |
| The equaliser on real speakers | Super+M, `E`, pull the left end of the line up while music plays; then change the output, close the player, and lock the screen | the bass grows at once and without clicks, each output has its own curve, and the sound stays that way with the player closed |
| Slow leaks | the line above after an hour, and after a day | memory and `fds` do not keep growing |
| Screen reader | start Orca, then Tab through the launcher, Settings and the Control Center | each stop is read out with a name |
| Several monitors, one unplugged, mixed scale | by hand | bars, frame and overview land on the right screen |
| Real lock and unlock (PAM) | lock, wrong password, right password | wrong is refused, right opens |
| Layout per workspace, window moves, live previews | real Hyprland | the layout changes on that workspace only |
| Lens and Song ID end to end | pick a region; play a song | results open, and no `chameleon-lens*` file is left in `/tmp` |
| Wi-Fi, Bluetooth, battery, suspend | by hand | the panels follow |
