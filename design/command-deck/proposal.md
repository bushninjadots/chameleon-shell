# Command Deck & Capture Suite: design proposal

Status: **proposal, awaiting review.** No QML has been written. The visual board is [`preview.html`](preview.html); the geo-lidar findings are in [`geo-lidar-rail-audit.md`](geo-lidar-rail-audit.md). Figma: page `10_Command_Deck_&_Capture_Suite` in `Vn3xVuZ1d6G5dm8tIXlInP`.

## 1. Intent

One place to look up and run anything on this machine: every key Hyprland binds, every terminal program installed, your own scripts, aliases and functions, Chameleon's own IPC, and curated command sets with plain-English explanations. It never goes stale (discovery is live, curated text is only the explanation layer), and it can act, not just copy.

- **Goals:** instant typing; one search across keys, tools and commands; run / background / copy / pin / help on every row; most-used first; zero idle cost.
- **Non-goals:** a general app launcher (Super+Space stays that); a terminal emulator; editing keybinds.
- **Anti-goals:** a centred rounded modal with cards; anything that animates while closed; a hand-written list that drifts from what is installed; running anything you didn't explicitly trigger.

## 2. Keys

| Key | Action |
|---|---|
| `Super+H` | open the deck on **KEYS** (replaces `KeysPanel`) |
| `Super+Shift+T` | open the deck on **TOOLS** (rebinds the duplicate wallpaper bind; Super+W keeps wallpapers) |
| `Tab` / `Shift+Tab` (empty query) | cycle KEYS → TOOLS → COMMANDS |
| type | filter immediately (fuzzy over name, group, blurb, aliases, flags) |
| `↑ ↓` / `Ctrl+J K` | move; `PgUp/PgDn` jump a group; `Home/End` |
| `⏎` | **RUN**: TUI → opens in kitty; plain command → runs in kitty with `--hold` so output stays |
| `⇧⏎` | **BG**: run detached, toast on finish with exit code |
| `Y` (with `Alt` while typing) | **COPY** the command (`wl-copy`) |
| `P` | **PIN** / unpin (pins float above frecency) |
| `?` | **HELP**: load cached `tldr` / `--help` into the inspector |
| `Tab` (command has `<placeholders>`) | step through placeholder chips; typed text fills the active chip; `⏎` runs the filled command |
| `Esc` | clear query, then close |

Letter actions need `Alt` while the search field has text, so typing never triggers them.

## 3. Data

### 3.1 Sources (merged by `DeckService`)

| Source | How | Refresh |
|---|---|---|
| Keys | `hyprctl binds -j` (descriptions → `Category: text`, same as KeysPanel today) | each open |
| Installed programs | `tools/deck-scan.py`: `$PATH` dirs + `~/.local/bin`, `~/.cargo/bin`; marks curated ones installed | cache, rescanned when any PATH dir mtime changes |
| Your scripts | executables in `~/.local/bin`, `~/.cargo/bin`, Chameleon `tools/` | same |
| Aliases / functions | fish (`functions -n`, `abbr --show`, run by the script, never by QML), zsh/bash rc files parsed for `alias x=` | same, plus rc mtime |
| Chameleon IPC | `qs ipc -p <shell> show` parsed into `chameleon <fn> <args>` rows | each shell start |
| Presets | `presets/*.json` → `chameleon preset <name>` rows | each shell start |
| Packages | `pacman -Qqe` (explicit only), to flag curated tools as installed / not | cache |
| Curated sets | `services/deck/curated/*.json` (see 3.3) | in repo |

### 3.2 Item schema (cache `~/.cache/chameleon/deck.json`, one array)

```json
{
  "id": "git.log-graph",            // stable: <set>.<slug>
  "kind": "key|tool|cmd|alias|fn|script|ipc",
  "group": "GIT & GH",
  "name": "git log --graph",
  "blurb": "One-line graph of every branch.",
  "run": "git log --graph --oneline --all -n <count>",
  "placeholders": [{ "name": "count", "default": "30" }],
  "tui": false,                      // true → opens in a terminal
  "installed": true,
  "source": "curated|scan|hyprctl|ipc",
  "anatomy": [["git", "the program"], ["log", "show commits"], ["--graph", "draw branch lines"]]
}
```

Usage state, `~/.local/state/chameleon/deck.json`: `{ "pins": ["id"...], "use": { "id": [count, lastEpochSec] } }`. Frecency = `count × 0.5^(daysSinceLast / 7)`; pins first, then frecency, then group order.

### 3.3 Curated sets (explanation layer, ~25 rows each)

`git.json` (git, gh, lazygit), `arch.json` (pacman, yay, paccache; paru / flatpak rows marked not installed), `hypr.json` (hyprctl, grim, slurp, satty, wl-copy, awww, matugen), `chameleon.json` (qs ipc, tools/, presets, smoke), `system.json` (systemctl, journalctl, fd, rg, fzf, eza, bat, yazi, btop, nmcli, bluetoothctl, wpctl, ssh, rsync, docker).

## 4. Architecture (every file under 300 lines)

| File | Role | ~Lines |
|---|---|---|
| `services/DeckService.qml` | singleton: runs scans, merges sources, query → ranked rows, usage writes, actions | 220 |
| `services/deck/DeckRank.js` | pure fuzzy score + frecency (node-tested by `tools/deck-check.mjs`) | 140 |
| `services/deck/curated/*.json` | curated sets | data |
| `modules/deck/CommandDeck.qml` | PanelWindow, focus, keys, concept layout host | 180 |
| `modules/deck/DeckSearch.qml` | `> _` prompt, tab strip, count | 90 |
| `modules/deck/DeckList.qml` | grouped list, status dots, pin marks, frecency order | 160 |
| `modules/deck/DeckInspector.qml` | anatomy line with leader ticks, placeholder chips, help readout, hint rail | 220 |
| `modules/deck/DeckRuler.qml` | Concept 3 only: vernier index ruler + needle | 90 |
| `tools/deck-scan.py` | discovery → cache JSON (argument arrays, `-I`, no shell strings) | 200 |
| `tools/deck-help.sh` | `<cmd>` → cached `tldr --raw` or first 60 lines of `--help` | 40 |
| `tools/deck-run.sh` | `term|bg <id> <cmd...>`: kitty `--hold`, or detached + `notify-send` with exit code | 50 |

`KeysPanel.qml` is removed once KEYS lives in the deck (its parsing moves into `DeckService`). Every process call is an argument array to a `tools/` script; QML never builds a shell string. Commands you run are passed as one argument to `deck-run.sh`, which executes them with `fish -c` inside the script, the same as typing them.

## 5. The three layouts

### Concept 1: Bottom Mechanical Bench (Horizon Bay)
Extrudes flush from the bottom edge, ~32 % of the screen (346 px at 1080), leaving the top 68 % visible. Three borderless zones split by 1 px vertical hairlines: **left** search + pinned/frecency list with 4 px nominal dots for installed; **centre** command anatomy line, each token with a 1 px vertical leader tick down to its explanation, sub-command list below; **right** cached tldr readout, with a docked capture slot at its foot.
- Pro: never covers the code you're reading. Con: shortest list (≈ 9 rows visible).

### Concept 2: Borderless Swiss Blueprint (Zero-Box Matrix)
No box. Desktop dims to 90 % matte carbon; a full-viewport 1 px typographic grid of five columns (`KEYS // HYPR`, `GIT & GH`, `ARCH // UPD`, `CHAMELEON // IPC`, `FISH & BIN`). Everything is visible on open; typing collapses non-matching columns (120 ms OutCubic width + opacity) and the selected item expands in place behind one 1 px vermilion vertical rule with anatomy + tldr.
- Pro: overview at a glance, fastest to scan. Con: covers the whole screen; dense at 1080p.

### Concept 3: Aperture Spine (my pick)
A 260 px full-height blade docked flush to the bezel's left edge, inside `ScreenBezelLayer`'s inner line, with the geo-lidar vernier ruler on its outer edge working as a group index (audit §5). Selecting a row (or `→` / `Tab`) unfolds a 340 px matte-carbon inspector leaf inward: 1 px bone hairline, 6 px 45° inner chamfers matching the bezel. Top cap: `UPD` cartridge; bottom cap: `CAPTURE` cartridge.
- Pro: occupies 600 px at most, reads as part of the frame, and the ruler makes it navigable by eye. Con: narrowest list names (ellipsis past ~28 chars; the leaf shows full text).

## 6. Motion (all through `Theme.animMs()`, so reduced motion makes them instant)

| Event | Property | Duration / curve |
|---|---|---|
| Bench open / close | `Translate.y` (346 → 0) + opacity | 180 ms ease-out-expo (`Easing.OutExpo`) / 120 ms OutCubic |
| Blueprint open | scrim opacity 0 → 0.9, grid opacity | 140 ms OutCubic |
| Blueprint filter | column width + opacity | 120 ms OutCubic |
| Spine open | `Translate.x` (−260 → 0) | 160 ms OutExpo |
| Spine leaf unfold | `Translate.x` (−340 → 0) + opacity, clipped by the blade | 140 ms OutCubic |
| Selection needle | `y` | 120 ms OutCubic |
| Row highlight | colour | 80 ms |

GPU-only: translations and opacity. No `width` animation on Text, no Canvas, nothing running while closed (Loader-gated, like the drawers).

## 7. Companion modules

### 7.1 Updates (`services/UpdatesService.qml`, `modules/bar/UpdatesModule.qml`)
`tools/check-updates.sh` prints JSON from `checkupdates` (repo) and `yay -Qua` (AUR); refcounted like `NetworkService` (runs only while a bar module, the deck's UPDATES group or the spine cartridge is visible; at most every 30 min, plus on demand). Bar: `UPD 14` (nominal at 0 hidden, text otherwise; `[!]` amber only if the check fails). Click → the deck's UPDATES group with **UPGRADE** (kitty `--hold yay -Syu`). Registered in `DynamicBar.registry`, the module catalogue, and `LiveBarEditor`.

### 7.2 Capture pipeline
- **Screenshot (verified present):** `grim`, `slurp`, `satty`, `wl-copy` all installed; `tools/screenshot.sh` + `CaptureToast.qml` already do region/window/screen + a preview toast (OPEN, COPY PATH, EDIT, 6 s, hover-pause). Refit: 300 px razor `HudFrame` toast with thumbnail, `W×H`, `[ ANNOTATE ] [ COPY ] [ FOLDER ] [ LENS ] [ × ]`.
- **Recording: blocked.** No recorder is installed (`wf-recorder`, `gpu-screen-recorder`, `wl-screenrec` all missing). `RecordModule` pulses `Theme.signal` with `REC MM:SS` while recording; click stops and toasts. Needs your pick of recorder (§9).
- **Bar modules:** `ScreenshotModule` (click = region, right-click = screen), `RecordModule`.

### 7.3 Launcher smart actions (Super+Space)
Three 1 px icon triggers right-aligned in the search bar: `Alt+1` screenshot → toast; `Alt+2` LENS region shot; `Alt+3` SONG ID (listening pulse, result toast). Both 2 and 3 have open decisions (§9).

## 8. Missing local binaries

Missing: `wf-recorder`, `gpu-screen-recorder`, `wl-screenrec` (any one needed for recording), `songrec` (song ID), `swappy` (not needed; satty is present), `paru`, `flatpak`, `lazygit`, `docker`, `tealdeer` (not needed; `tldr` is present). Present and useful: `grim`, `slurp`, `satty`, `wl-copy`, `checkupdates`, `yay`, `paccache`, `tldr`, `pw-record`, `ffmpeg`, `tesseract` (OCR), `zbarimg` (QR), `fish`, `kitty`.

## 9. Decisions for you

1. **Layout:** Concept 1, 2 or 3 (my pick: 3, the spine).
2. **Recorder:** `wf-recorder` (simple, CPU) or `gpu-screen-recorder` (hardware encode, better for long captures). My pick: `gpu-screen-recorder`.
3. **Lens:** Google Lens has no local CLI; `tools/lens-search.sh` would upload the region to Google (a public URL or the Lens web upload). Alternative that stays on the machine: `[ TEXT ]` (OCR with `tesseract`, copied) + `[ QR ]` (`zbarimg`). My pick: local OCR/QR by default, Lens as an explicit second button that says it uploads.
4. **Song ID:** needs `songrec` installed; it sends an audio fingerprint to Shazam. OK?
5. **Run in terminal:** kitty with `--hold` (output stays until you close it) or the deck's own output strip (captures stdout, no terminal)? My pick: kitty `--hold`.
