# Chameleon Shell

A desktop shell for [Hyprland](https://hyprland.org/) that takes its colours from your wallpaper: the bar, launcher, control centre, notifications, lock screen, wallpapers and settings, in one piece. Made with [Quickshell](https://quickshell.org/).

![The launcher open over the desktop](docs/images/launcher.jpg)

| | |
|---|---|
| ![Control centre](docs/images/control-centre.jpg) | ![Wallpapers](docs/images/wallpapers.jpg) |
| **Control centre** (`Super+N`): Wi-Fi, Bluetooth, sound, music, calendar and how the computer is doing. | **Wallpapers** (`Super+W`): browse your pictures by name, date or colour, edit them, or search Wallhaven. |

## What it does

- **Colours from your wallpaper.** Change the picture and everything follows, through Matugen.
- **A bar you shape yourself.** Twelve looks to start from. Then drag parts around, and change corners, borders and glass while you watch; a risky change undoes itself unless you keep it.
- **Skins** (`Super+Shift+S`): save how the whole desktop looks, wallpaper and all, try your other skins on in a picture of it, and switch in one go. You can always go back.
- **One launcher** for programs, files, sums, units, emoji, translation and the clipboard.
- **Capture:** screenshots, recording, text and picture search on the screen, and the Stash, a shelf for files and pictures you want at hand.
- **Notes and reminders** that you write as you say them: "gym every monday 07:00".
- **Games** from Steam, Heroic, Lutris and your own folders in one place.
- **Live backdrops:** a koi pond, moving text, and ash that gathers into a figure when you disturb it.
- **A lock screen** in the same ink as the rest.
- **Calm when you want it.** Reduced motion, a lighter ink setting, and effects that stop while you play or run on battery.

Everything in detail, with all the commands: [docs/GUIDE.md](docs/GUIDE.md).

![The same desktop with two other wallpapers](docs/images/colours.jpg)

![Six of the twelve looks](docs/images/bars.jpg)

## Install

On Arch Linux and its relatives, as your own user:

```bash
curl -fsSL https://raw.githubusercontent.com/bushninjadots/chameleon-shell/main/install.sh | bash
```

It installs the programs the shell needs, sets up the bars (search, workspaces and your own apps on the left, the date at the top, music at the bottom, the state of the computer on the right) and a wallpaper to start with, tells you the three keys to know, asks which extras you want (Wi-Fi and Bluetooth controls, capture tools, clipboard history, picture viewer, subject finder, Pirate radio with its voices), starts the shell with Hyprland and gives it keys. The screen dims, locks and turns off when you leave (change the times in Settings › System; an idle setup of your own is left alone). A key you already use stays yours, and a file it adds a line to is copied to `….before-chameleon` first.

- **Update:** `~/.config/quickshell/chameleon/install.sh`. It pulls the newest shell and restarts it, without asking again. Your settings stay, and so do your own edits: when an update would touch one, the update is left out and it says so.
- **Change the extras:** `install.sh --ask`. **See first what it would do:** `install.sh --dry-run`. **No questions:** `--yes`, or `--all` for every extra.
- **Take it out:** `install.sh remove` stops the shell and undoes the lines in Hyprland and Matugen. Your settings and files stay.
- The keys are in `~/.config/hypr/chameleon.lua`, written once and then yours to change. If you wired the shell into Hyprland yourself, the installer leaves that alone, and also a `chameleon.service` of your own.

On other systems, install [Quickshell](https://quickshell.outfoxxed.me/) 0.3 or later on Qt 6.11 or later, Hyprland 0.55 or later with a `hyprland.lua`, git, jq, Python 3.11 or later, ImageMagick 7, JetBrains Mono, `matugen` and `awww` yourself; the same command then does the rest. The lists at the top of `install.sh` name every program, with its Arch package.

## First steps

| Keys | |
|---|---|
| `Super+Space` | Launcher |
| `Super+N` | Control centre |
| `Super+W` | Wallpapers |
| `Super+Shift+S` | Skins |
| `Super+Tab` | Workspaces |
| `Super+,` | Settings |
| `Super+Shift+E` | Edit the bar |
| `Super+O` | Privacy: who uses the microphone, camera or screen |
| `Super+U` | Workspace setups |
| ``Super+` `` | Dropdown terminal |
| `Super+H` | All keys |

Settings takes your desktop apart into seven layers. Pick one and change it by hand (pull the bar thicker, carry a module or a widget, turn a panel over, move the lamp that throws the shadows) or with its settings beside it. Type to find a setting, and pull the thread at the bottom back to undo. The twelve looks are in the list on the left. **Common settings**, under the search line, lists what people look for by plain names. If you prefer a window: System, About, **Settings opens as**.

![Settings](docs/images/settings.jpg)

If the shell does not start, run `chameleon-rescue safe` from a terminal or a text console: it starts once with its own defaults and leaves your settings alone.

## Working on it

[ARCHITECTURE.md](ARCHITECTURE.md) says how the code is laid out, [DESIGN.md](DESIGN.md) and [PRODUCT.md](PRODUCT.md) how it should look and behave. `CHAMELEON_DEV=1 qs -p ~/.config/quickshell/chameleon` reloads when you save a file, and `tools/smoke.sh --static` runs the checks that do not touch your desktop.

## Licence and thanks

Chameleon Shell is under the [MIT licence](LICENSE). It stands on other people's work, listed with its licences in [CREDITS.md](CREDITS.md); those parts keep their own terms.
