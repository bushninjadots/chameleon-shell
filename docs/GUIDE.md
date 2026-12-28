# Chameleon Shell guide

Every feature in detail, the commands, and what to do when something breaks. For what the shell is and how to install it, see the [README](../README.md).

## Features

- **Live parametric bar** (`islands`, `frameless`, `pill`, `notch`, `full`) with configurable corner radii, chamfer cuts, multi-notch tabs, and per-module style overrides.
- **Bento control centre** (`BentoControlCenter`, Super+N): draggable card bay with home, Wi-Fi, Bluetooth, audio/sink, VPN, agenda, media (MPRIS transport, seek, lyrics), power and mic meters; keyboard-navigable, layout editable in place, with a 140ms open/close that reverses mid-flight.
- **Live Customizer** (`SYS.CFG`) & **Live Bar Editor**: real-time theme/HSL shifts, geometry morphing, Hyprland gaps/rounding, and drag/module inspection with 10s safety auto-revert.
- **Looks**: fills `solid · glass · gradient · tinted · none`, borders `hairline · double-bevel · stepped · accent · glow · dashed · none`, corners `square · soft · pill · chamfer · filleted`, optional real Hyprland blur.
- **Window framing** (`WindowFocusOverlay`): heavy clamps + nameplate on the focused window, optional hairline frames with corner ticks on every other window.
- **No desktop HUD** (removed 2026-12-01): the desktop decals, the five HUD widget cards and the MAX-HUD edge rails are gone; panels keep their framed look.
- **Drawers**: connections (Wi-Fi scan/connect, Bluetooth, VPN — click NET) and audio mixer (per-app streams, output device — click VOL; right-click mutes).
- **Wallpaper switcher** (`WallpaperSwitcher` + `WallpaperService`, Super+W): bottom slanted filmstrip over `~/Pictures/Wallpapers` — mouse wheel / touchpad or `h`/`l`, `⏎` apply, sort **NAME · NEWEST · COLOR** (`1`/`2`/`3`; colour = dominant hue from a cached background index, `tools/wall-index.sh`), **RANDOM** (`r` jump, `Shift+R` apply), 5-colour swatch ticks, vernier scrub ruler; applies with `awww` and a preset-aware `matugen` scheme.
- **Hyprland persistence**: SYS.CFG → Hyprland writes `~/.config/hypr/chameleon-runtime.lua` (load it last from `hyprland.lua` with `pcall(dofile, …)`).
- **geo-lidar bridge** (`services/GeoBridge.qml`): optional path hops / place from `geo-lidar`'s `geo_daemon.py` when it runs; its vernier telemetry scale informs the bar ruler. `tools/shell-switch.sh chameleon|geo-odradek|status` swaps shells cleanly.
- **Notes** (`NOTES` bar module + `NotesService`, one store in `~/.local/state/chameleon/notes.json`): to-dos, notes and a scratch page. Click the module for the **quick note**: a round mark and one slim line beside the focused window. Enter keeps the line and its words run into the bar's pen as ink; Tab makes it a to-do; Up brings back the last one; Shift+Enter takes it to the notes. A day or a time at the end of the line needs no symbols ("gym every monday 07:00"; `@fri 14:30` still works) and sets a reminder. Super+T opens the **notes**: one page of black smoke beside the window with a line to write in and All, To do, Notes, Days and Scratch (saved as you type to `notes-pad.txt`). Down goes into the list, Space ticks, Enter opens, Delete deletes, Ctrl+Z undoes, Ctrl+F searches, Ctrl+E makes the page wide with the note beside the list, Esc goes back one step. The ink is off with Reduced motion. On the bar module: right-click = notes, middle-click = notes, wide. Over IPC: `qs ipc -p ~/.config/quickshell/chameleon call chameleon notes` and `… call chameleon noteCapture`.
- **Inkhold** (screenshots and the Stash): a screenshot breaks into grains and streams from where it was taken into its preview, bottom right; from there drag it into a window, or press Stash or Pin (a pin returns to where it was taken). The Stash (`stash` bar module) shows its files, links and notes as pictures, takes drops anywhere on it and on its bar button (rest there while dragging and it opens), and a removed item can be brought back with Undo. Grains need a graphics card and are off with Reduced motion; everything else stays the same.
- **Pirate radio** (`radio` bar module + `RadioService`, panel in `modules/radio`): the remote control for Systemma FM, a radio station that broadcasts from inside the computer. The station is part of this repository (`integrations/radio`) and the shell sets it up the first time you open the panel; that fetches the hosts' voices once (600 MB, it asks first, and also if you want the AI model for the phone, 2.5 GB more) and a pull updates it. It is its own program, so it plays on when the panel closes or the shell restarts. The button is beside the clock (Settings › Panels › Radio takes it off, or switches the whole radio off so that nothing of it runs); click it for the panel on the right edge: the host on the air (eight creatures of cracked stone, `modules/radio/hosts`, that crumble to ash when you tune away), a dial to tune, a phone to ring in on, your own music on 101.3 and the log. Right-click turns the radio on or off and the wheel changes station. From a keybind: `qs ipc … call radio toggle` (the panel), `power`, `next`, `prev`. The station runs only while someone listens and leaves three minutes later; Settings can download or remove the AI model and the speech recogniser one by one, or remove all its files. No polling here: one local socket, open only while the button or the panel shows.
- **Spoken news** (`NewsService`, Settings › Panels › News): follow news sites, YouTube channels and podcasts, and when something new comes you get a notification and a voice tells you what it is, in a sentence or two. Each source can be spoken or silent, and Listen on a notification reads it (again). System updates are in it too, once a day at most: how many wait, the ones that matter (kernel, graphics driver, Hyprland, browser) and whether you need to restart, with an Update button. It is off until you switch it on. The voice is one of the radio's and speaks on this computer (the voices are fetched once, 400 MB, or shared with the radio). Music pauses for it. By itself it says nothing in a call, while you share your screen, in a full-screen game, at night, with Do not disturb on or while the radio plays; the notifications wait in their list. "Read me the latest" reads the five newest. "Catch me up" (here, and at the top of the notification list) tells everything you did not hear in two minutes at most; when three things or more came in while it had to be quiet, it offers that by itself. From a shortcut: `qs ipc call news read`, `news catchup`, `news stop`, `news check`, `news add <site, @channel or podcast>`. People on Mastodon (`@name@server`) and Bluesky and projects on GitHub (their address) can be followed the same way, and the 12 Steam games you played last tell you what changed when they get an update. When a new band starts it tells you one thing from the band's Wikipedia article (once a day for each band), and when the desktop starts it says hello, once a day. A topic is followed with a # in front (`#electric cars`, headlines from Google News), and every four hours at most there is a fact from Wikipedia's front page. "The story of the website you're on" is off at first, because it reads your browser's history on this computer; only the site's name goes to Wikipedia. Reddit cannot be followed: it closed its feeds in November 2026.
- **The Sleeper** (desktop and lock screen): move the pointer along the bottom of the desktop and ash gathers into a horned figure in the wallpaper's colours (or pale, a switch); where the pointer passes, his grains drift off, and left alone he sinks back and nothing is drawn. With `tools/lock.sh --pour` he draws the desktop in when you lock (the session is locked from the first frame), comes closer as you type, lunges at a wrong password and lets the desktop out again. His grains come from somebody else's picture, so they are not in this repository: run `tools/sleeper-install.sh path/to/sleeper-figure.png` once. Or use any picture of your own: open Wallpaper Studio › Ash figure and drop one in. A plain or see-through background is taken away; for busy photos the page offers a subject finder (`tools/subject-helper.sh`: the small U-2-Net model, run on your computer). Choose how it is drawn (natural, bright or only its outlines), and click its two eyes to make them glow. It stays on your computer, in `~/.local/share/chameleon/figures`; it needs ImageMagick. Without a figure, without a graphics card or with Reduced motion the lock screen works as before. Switches: Settings › Desktop › Backdrops › Ash figure.
- **The cybergirl** (desktop): Settings › Desktop › Ash figure lets you choose who rises from the ash, the demon or a girl who smokes. Move the pointer along the bottom of the desktop and she gathers, pulls on her cigarette, holds it and blows the smoke up at the screen; the pointer tears her and her smoke, and left alone she finishes the cigarette and sinks back. She keeps her own colours unless you give her the wallpaper's, and a switch lets her stay. Like the Sleeper she comes from somebody else's picture, so her grains are not in this repository: run `tools/cybergirl-install.sh path/to/cybergirl-figure.png` once. The lock screen keeps the demon. With Reduced motion she stands still, without smoke.
- **Album art in ink** (desktop): Settings › Desktop › Dock, pet & ash › Album art in ink shows the cover of the song that plays, drawn in grains of ink behind your windows. It is off until you switch it on. Choose how long it stays (until the next song, for a while, wearing away with the song, or only when the pointer touches the bottom edge), how it changes, whether it comes out of the music player, the ash or smoke, and its shape: cover, record or torn. The pointer loosens it; press and drag to move it. It works with any player the shell can see, and stands still behind tiled windows.
- **Wallpaper Studio** (also an image viewer): double-click a picture, or press Enter, and it fills the screen. Wheel or `+` `-` zooms at the pointer, drag moves, double-click or `1` shows real size and `0` the whole picture; arrows browse, `R` rotates, `H` mirrors and `X` crops (saved as a new picture, the original stays), `B` compares an upscale with its original, `I` shows details, `?` lists all keys, `S` runs a slideshow, `C` copies, `W` sets it as wallpaper, `Delete` moves it to the trash (both ask first), `F` leaves full screen, `Escape` closes. `tools/register-image-viewer.sh` makes it the default for images, so a file opened anywhere shows here directly. AVIF, HEIC and JPEG XL need `kimageformats`, WebP and TIFF `qt6-imageformats`. The Collage page joins 2 to 6 pictures in one of 11 layouts: add them with `+` or drop them on the window, drag a picture in the preview to choose which part shows, scroll to enlarge it, and press Large to work on it at full width. The part with the subject is chosen by itself, better with the subject finder installed.
- **Audio visualiser**: evil-disco's 8 styles (waves · bars · mirror · strands · led · spikes · dots · scope) × 3 colour modes, ported unchanged (`components/vis/*.mjs`, `components/SpectrumVis.qml`); one setting (SYS.CFG → LOOK → Visualiser) drives the bar module and the clock island popup. The bar module holds the 32-band cava stream only while a player is playing; click steps to the next style, right-click to the previous one.
- **AppImage registration**: optional in SYS.CFG → PANELS → LAUNCHER; off by default. Only already-executable images in application folders are registered. Downloads and Desktop are excluded.
- **8 presets**: Minimal Islands, Classic Island, Rounded Islands, Glass Pills, Whisper Minimal, Prism Wings, Cutout Prism, Neon Noir.

## Usage

```bash
qs -p ~/.config/quickshell/chameleon
CHAMELEON_DEV=1 qs -p ~/.config/quickshell/chameleon   # auto-reload on file save while developing
~/.config/quickshell/chameleon/tools/smoke.sh [--lock]  # open every surface over IPC, report QML warnings
~/.config/quickshell/chameleon/tools/smoke.sh --static  # contract gate + pure checks; never touches the running shell
git config core.hooksPath .githooks                     # opt in: run the contract gate on every commit
node ~/.config/quickshell/chameleon/tools/chameleon-doctor.mjs [--fix|--restore|--list]   # settings check / recovery, shell stopped
qs ipc -p ~/.config/quickshell/chameleon call chameleon restoreGood   # back to the last good settings snapshot
```

The installer runs it as a systemd user service (`chameleon.service`, `ExecStart=/usr/bin/quickshell -n -p %h/.config/quickshell/chameleon`).
Keybind suggestion: `Super+Shift+E` → `qs ipc -p ~/.config/quickshell/chameleon call chameleon edit`.

### IPC Commands

```bash
# Switch presets
qs ipc -p ~/.config/quickshell/chameleon call chameleon preset minimal-islands
qs ipc -p ~/.config/quickshell/chameleon call chameleon preset neon-noir
qs ipc -p ~/.config/quickshell/chameleon call chameleon preset neon-noir

# Short preset names, wallpaper switcher, persistent Hyprland option
qs ipc -p ~/.config/quickshell/chameleon call chameleon preset classic-island
# preset arms a 10 s auto-revert (press KEEP CHANGES on the toast); presetKeep applies for good (scripts)
qs ipc -p ~/.config/quickshell/chameleon call chameleon presetKeep minimal-islands
qs ipc -p ~/.config/quickshell/chameleon call chameleon wallpaper
qs ipc -p ~/.config/quickshell/chameleon call chameleon hypr general:gaps_in 4

# Toggle customizer, edit mode, or the Bento control centre
qs ipc -p ~/.config/quickshell/chameleon call cfg toggle
qs ipc -p ~/.config/quickshell/chameleon call chameleon edit
qs ipc -p ~/.config/quickshell/chameleon call chameleon bento home

# Keyboard path: the focused screen's top bar takes the keys — Tab / Shift+Tab walk the modules, Space / Enter open,
# F6 / Shift+F6 rotate through the screen's bars (rails too), Escape leaves (or closes a popup and returns to the module that opened it)
qs ipc -p ~/.config/quickshell/chameleon call chameleon barKeys

# Live state overrides & safe reset
qs ipc -p ~/.config/quickshell/chameleon call chameleon set geometry global.cornerRadius 18
qs ipc -p ~/.config/quickshell/chameleon call chameleon resetSafe
```

To navigate the bar from the keyboard, run or bind `qs ipc -p ~/.config/quickshell/chameleon call chameleon barKeys`. Use Tab and Shift+Tab to move, Enter or Space to activate, and F6 / Shift+F6 to move clockwise through this screen's bars (top, right rail, bottom, left rail — the bottom bar when it is shown, a rail when it holds modules). Escape closes an open notch or expander and returns to its opener. Escape again leaves the bar.

## Structure

- `shell.qml` — Entry point and IPC handlers
- `components/` — Parametric container (`AdaptiveContainer`, `Geometry.js`), `HudFrame`, `ParametricSlider`, and tactical primitives (`HazardBar`, `SegmentedMeter`, `TacticalToggle`, `CornerBrackets`)
- `modules/` — `DynamicBar`, `BentoControlCenter` (with `bento/` cards and views), `ConnectionsDrawer`, `MixerDrawer`, `RuntimeCustomizer`, `LiveBarEditor`, `WindowFocusOverlay`, `Launcher`, `NotificationsDrawer`
  - sub-folders hold each host's parts: `bar/`, `bento/`, `customizer/`, `editor/`, `notif/`, `launcher/`, `connections/`, `mixer/`, `notes/`
- `services/` — `ShellState` (theme / geometry / layout / hud JSON, 3-tier inheritance; slices in `services/state/`), `Theme`, `Hypr`, `SystemStats`, `NetworkService` (parsers in `services/net/`), `AudioService`, `BrightnessService`, `Ui`
- `tools/` — every shell pipeline the QML calls (argument arrays only), plus `smoke.sh` (see Usage)
- `ARCHITECTURE.md` / `DESIGN.md` / `PRODUCT.md` — folder boundaries, size ceilings, token and design contracts
- `presets/` — 8 turnkey presets (see Features)
- `AGENTS.md` — design spec + decisions shared by the agents that built this
- `design/` — Figma source (`chameleon.fig`), rendered screens, and concept art


## Safety and privacy

- **Session lock:** Chameleon's primary locker must confirm Wayland security and authenticated unlock. A failing locker is not a successful unlock. Install the supported fallback `hyprlock` and confirm your PAM setup in an isolated session before relying on it. If lock acquisition fails, use a trusted TTY to recover. Optional background screenshots are disabled by default; enable `lock.capture_background` in the Hyprland settings JSON only if desired. Screenshots are session-private and temporary.
- **Ink lock screen:** letters fall into the ring in uneven amounts, so it never shows how many you typed. A wrong password throws it apart in amber with `[!]`, the right one closes it in green and the ink drains off the desktop. The power menu and the launcher lock with `tools/lock.sh --pour`, which pours the ink in first (about half a second); use the same flag in your own key binding. Without the flag, as for sleep and idle, it locks at once. Reduced motion, or no graphics card, gives a still version. Try it without locking: `LOCK_PREVIEW=20 qs -p ~/.config/quickshell/chameleon/lock/shell.qml` (any password works).
- **State recovery:** `restoreGood` validates all five snapshot domains through the running state owner. Save or resolve pending edits first. For offline restoration, stop the shell before running `tools/state-snapshot.sh restore <state-dir> [snapshot-number]`. File writes are individually atomic, not a five-file transaction.
- **Activity privacy:** SYS.CFG → SYSTEM → LOCK & PRIVACY → Activity privacy controls estimated active minutes, optional application-class attribution and confirmed erasure. Data remains local and is retained for up to 140 days when the service saves. Coding-profile minutes are not verified coding time; historical boot-log estimates and separate Git counts are not measured active minutes.
- **Games:** the gamepad beside the clock opens your games: Steam (with what you added to it), Heroic, Lutris, Faugus, Anker Launcher, installed games, and folders in which every folder is a game. Type to find, Enter to play; while a game runs the gamepad shows its cover and your time. Folders: SETTINGS → Panels → Games. Windows games from folders need `umu-launcher` or Wine. `tools/games.py` reads local files only.
- **Existing context profiles:** normal/off and Coding/Music use 1× optional polling intervals; Focus/Presentation use 1.5×; Gaming 2×; Battery 3×. Auto selects an existing context. Gaming/Battery suspend optional effects, and so does a full-screen game under any profile (HOME → Context profile → Your games). These multipliers are policy, not measured performance gains.
- **AppImages:** registration is opt-in. It inspects already executable user-owned AppImages, does not execute them or grant permissions, and uses a generic icon if a safe PNG cannot be decoded. A partial scan is not a complete inventory.
- **What is tested, and what needs a real desktop:** [TESTING.md](TESTING.md). **What goes online, and how to stop it:** [DATA-FLOWS.md](DATA-FLOWS.md).
- **Verification:** the required portable checks must pass independently of historical failures. See [audit verification and workload matrix](reviews/post-implementation-verification.md). A green portable test does not certify lock behavior, compositor integration or GPU performance.


## Recovery and moving your setup

- **Rescue command:** `tools/rescue.sh status|restart|safe|unlock` also works from a text console (Ctrl+Alt+F3, then log in). `restart` restarts `chameleon.service`, `safe` starts it once in the safe mode below, and `unlock` ends a lock screen that no longer reacts; it asks first and needs a terminal. `install` adds the short name `chameleon-rescue`.
- **Temporary safe mode:** stop the normal shell, then launch the same checkout with `CHAMELEON_SAFE_MODE=1 qs -p /path/to/chameleon-shell`. It starts the existing default appearance, with reduced motion, ignores the five saved settings domains and suppresses their writes and Chameleon's compositor configuration updates. Restart without the environment variable to return to the saved setup. This is not a system-wide read-only sandbox.
- **Edit history:** SYS.CFG → SYSTEM → UNDO & RESET → Edit history provides undo and redo of individual domain edits, alongside the existing session revert and recovery snapshots. History stays in `state/edit-history.json` (bounded to 500 records per stack and 256 KB per stack). Conflicting newer values are not overwritten. A failed or abrupt disk write may lose recent history.
- **Setup transfer:** while the normal shell is running from this checkout, use `python3 tools/setup-transfer.py export my-setup.json` and `python3 tools/setup-transfer.py import my-setup.json --apply`. The latter replaces the five validated settings domains, not application data, history, credentials or binaries. Review personal paths, weather/location settings, monitor names and application IDs before sharing. Transfer limit: 90,000 UTF-8 bytes for the compact JSON.
- **Monitor changes:** existing desktop widgets refit to attached output bounds without rewriting their saved arrangements just because a monitor disconnects or changes scale. Settings panel falls back to an attached output and fits the available area. Existing per-output identifiers remain in use; connector renames are not automatically inferred.
- **Visual regression:** dispatch the existing GitHub Actions `checks` workflow with `visual_regression` enabled. It captures the existing Inkform and canvas fixtures for the comparison base and candidate, uploads images/diffs/reports, and flags missing images, changed dimensions or more than 8% pixels changed by over 32 RGB levels. These are review signals, not a complete visual certification. The portable geometry checks are part of normal CI.
