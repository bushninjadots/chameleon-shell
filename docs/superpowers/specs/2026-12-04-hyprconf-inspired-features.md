# Hyprconf-inspired features for Chameleon

Date: 2026-12-04
Status: implementation spec for Claude + Codex

## Goal

Add the highest-fit capabilities from the Hyprconf shell to Chameleon without importing
Hyprconf's architecture, its full-system installer, or its 6k-line files.

## Non-goals

- No multi-process split. Chameleon stays one Quickshell instance.
- No `setup.sh`-style system changes, package installs or symlink takeovers.
- No new hardcoded hex colours, `sh -c`, literal font sizes, or `JSON.parse(JSON.stringify(...))`.
- Do not commit, push, reset, checkout, stash, or restart `chameleon.service`.
- Do not modify `state/*.json` or the live layout.

## Global constraints

- Read `ARCHITECTURE.md` and `AGENTS.md` first.
- File ceilings: `services/` ≤350L (Hypr.qml ≤420), `components/` ≤250L,
  `modules/` ≤350L (hosts ≤720L), `shell.qml` ≤200L.
- All colours through `Theme.*`; all sizes through `Theme.sizeXs..sizeXl`.
- All shell commands as argument arrays, never string concatenation.
- Reuse `ShellState`, `Hypr`, `AppCatalog`, `AppIcon`, `HudFrame`, `Theme`.
- Run only read-only checks; do not start apps or change system settings.

## File ownership (do not cross)

| Owner | Files |
|---|---|
| **Claude** | `modules/Launcher.qml`, `modules/launcher/*`, new `modules/launcher/LauncherCommands.js`, new `modules/launcher/emojis.json`, `modules/customizer/ThemeTab.qml`, `services/WallpaperService.qml`, `matugen/*`, new `tools/launcher-commands-check.mjs` |
| **Codex** | new `modules/WindowSwitcher.qml`, new `modules/UpdatesPanel.qml`, `services/Ui.qml`, `shell.qml`, `services/UpdatesService.qml`, new `tools/overlay-check.mjs` |
| **Shared** | none. If a shared file is needed, stop and report instead of editing. |

## A. Launcher commands + emoji (Claude)

Add local, deterministic commands to the existing launcher result model. No new windows.

1. `= <expression>` — arithmetic with `+ - * / % ( )` and decimals. Small parser or safe
   shunting-yard; never `eval`.
2. `# <value> <unit> in <unit>` — length (mm/cm/m/km/in/ft/mi), mass (mg/g/kg/oz/lb),
   temperature (c/f/k). Show the converted value.
3. `: <query>` — search a local emoji list; Enter copies the emoji to the clipboard through
   `wl-copy` as an argument array.
4. Command rows are `{ smart: true, command: true, kind: "CALC" | "UNIT" | "EMOJI",
   name, sub, value }`; they must render in the existing launcher row style and work with
   Up/Down/Enter/click.
5. `launchIndex`/`useSmart` must copy `value` via `wl-copy` and close the launcher. Do not
   add network currency conversion in this pass.
6. Copy `config/quickshell/emoji/emojis.json` from `/tmp/opencode/hyprconf` (1913 entries,
   MIT) to `modules/launcher/emojis.json`. Keep it under 250 KB.
7. Keep `modules/Launcher.qml` ≤350L and `LauncherWindow.qml` ≤350L; put parsing in
   `LauncherCommands.js` and a small `tools/launcher-commands-check.mjs` Node test.

Acceptance: `= 2+2*3` → 8, `# 10 cm in in` → 3.937, `: wave` lists 👋; Enter copies and
closes; apps/clipboard modes still work; check script passes.

## B. Window switcher (Codex)

New `modules/WindowSwitcher.qml`, mounted from `shell.qml`, toggled by `Ui.windowSwitcherOpen`
and IPC `switcher()`.

1. Full-screen overlay on the focused monitor; dim backdrop; `HudFrame` panel.
2. List `Hypr.clients` (hold `Hypr.windowUsers` while visible), sorted by workspace and title.
3. Each row: `AppIcon` for `client.class`, window title, workspace number, active marker.
4. Keyboard: Up/Down/Tab/Shift+Tab select, Enter focuses, Escape closes; click a row focuses.
5. Focus via `Hyprland.dispatch("hl.dsp.focus({ window = \"address:<addr>\" })")` or a new
   `Hypr.focusWindow(address)` helper; do not close/exit the shell.
6. Empty state: "NO WINDOWS".
7. `shell.qml` must remain ≤200L; `Ui.qml` gains one flag.

Acceptance: overlay opens/closes, rows match `hyprctl clients`, Enter focuses the selected
window; offscreen mount compiles with no `is not a type` errors.

## C. Updates panel (Codex)

New `modules/UpdatesPanel.qml`, mounted from `shell.qml`, toggled by `Ui.updatesPanelOpen`
and IPC `updates()`.

1. Reuse `UpdatesService` (`total`, `repo`, `aur`, `list`, `checking`, `ok`, `error`).
2. Show repo/AUR counts and a scrollable list of `UpdatesService.list` entries
   (`name`, `from`/`to` or whatever the script returns; inspect first).
3. Buttons: Refresh (`UpdatesService.refresh()`), Upgrade (`UpdatesService.upgrade()`).
   No root logic in QML; the existing service opens the terminal updater.
4. Hold `UsersDemand` while visible; empty state "UP TO DATE"; error state amber `[!]`.
5. `shell.qml` ≤200L; `Ui.qml` gains one flag.

Acceptance: panel lists the live update count, refresh works, upgrade launches the existing
terminal path, offscreen mount compiles.

## D. Palette / KDE sync (Claude, stretch)

Chameleon already has `auto/fidelity/tonal/expressive/monochrome` in `ThemeTab`. Add:

1. Extra matugen schemes already supported by the CLI: `scheme-vibrant`, `scheme-content`,
   `scheme-neutral`, `scheme-rainbow` (only if `matugen` accepts them; verify with
   `matugen --help`).
2. A `KDE/Dolphin colour sync` toggle in `ThemeTab` that writes a KDE `.colors` file from
   `Theme.*` tokens and reloads KDE apps. Keep it opt-in and reversible.
3. Do not touch Hyprconf's files at runtime; use it only as a reference.

If this grows beyond the time box, stop and report the partial state; A is the priority.

## Verification (both)

Run at least:
```
node tools/bar-presets-check.mjs
node tools/bar-keys-check.mjs
node tools/bar-popouts-check.mjs
node tools/state-check.mjs
node tools/dashboard-proto-check.mjs
```
Claude also runs `node tools/launcher-commands-check.mjs`.
Codex also runs `node tools/overlay-check.mjs`.

## Report format

Return: files changed, features completed, commands run with exact results, blockers or
deviations, and anything the reviewer must check. No commit.
