# Chameleon Shell — Product Brief & Surface Contract

<!-- impeccable:product-schema 1 -->

## Platform

desktop — Linux, Qt6/QML via Quickshell 0.3 on Wayland (Hyprland). Not web, iOS or Android: no browser, DOM or touch assumptions apply. Surfaces are layer-shell panels and popups; input is keyboard first, then pointer.

## Users

- **Primary:** the author — a keyboard-driven Linux / Hyprland power user who lives in this shell every day, values sharp hardware aesthetics, low idle resource use and instant runtime customization, and runs several coding agents at once.
- **Later:** other Hyprland users installing it from the public GitHub repo (`bushninjadots/chameleon-shell`). Their needs (install, safe defaults, docs) matter, but the author's daily setup comes first.

## Product Vision
Chameleon Shell is a parametric Wayland desktop shell for Hyprland built in Qt6/QML (`Quickshell`) with live `Matugen` wallpaper theming. It solves the split between clean daily-driver minimalism and high-density hardware telemetry by morphing one unified codebase live between **Minimal Islands** and **Cyber Cockpit** without restarting.

## Positioning
One parametric geometry engine renders every look from the same modules: the same bar becomes islands, pill, notch, dock, frameless or part of a unibody screen bezel, and density moves from bare minimal to full cockpit HUD, live, with a 10-second auto-revert safety net. Other shells ship a fixed layout with themes on top; here the shape itself is the setting.

## Operating Context
- **Primary surface mode is `Operate`:** scanability, semantic state clarity, keyboard accessibility and zero idle CPU/GPU burn take precedence over decorative chrome.
- Daily driver on Hyprland 0.57 (Lua config supported), Quickshell 0.3.2, Arch-based (CachyOS), Matugen colours from the current wallpaper (`awww`).
- **Supervising coding agents is a core use.** The author runs several agents at once (Claude Code, Antigravity, Codex, opencode) in Herdr (`herdr-app`, `hc`), coordinated through Concord. The shell should make it obvious which agent needs an answer and get you there in one action (the Herdr monitor module).
- The repo itself is built by several agents working in parallel; `AGENTS.md` and `ARCHITECTURE.md` are binding for all of them, and work is claimed in Concord before editing.
- Development loop: `qs -p ~/.config/quickshell/chameleon` (`CHAMELEON_DEV=1` for reload on save), `tools/smoke.sh` opens every surface over IPC and reports QML warnings.

## Core User Journeys
1. **Ambient Monitoring & Workspace Flow (`DynamicBar` + `BarRulerOverlay`):** Switch workspaces, inspect active status (`NET // OK`, audio, clock, notifications), and toggle density tiers live.
2. **Quick Hardware & Media Control (`BentoControlCenter`, `ConnectionsDrawer`, `MixerDrawer`):** Control MPRIS playback, 32-band `cava` spectrum, PipeWire per-app streams, Wi-Fi/BT/VPN, and display brightness from compact anchored panels (`≤ 430px`).
3. **Live Parametric Styling (`RuntimeCustomizer` + `LiveBarEditor`):** Drag/reorder bar modules, override per-module geometry/fill/border, tune Hyprland gaps/blur/rounding, and preview safely with a 10-second automatic rollback guard.
4. **Fail-Safe Session Lock & Capture (`lock/shell.qml` + `CaptureToast`):** Lock Wayland sessions with an isolated, zero-dependency lockscreen (`hyprlock` watchdog fallback) and annotate/copy screenshots via `grim` + `slurp` + `satty`.
5. **Launch & Search (`Launcher`):** the full-screen Inkform launcher is the default (living-ink ring, icons that form from particles, GPU-drawn); the compact Classic list (460 px) is the alternative in STYLE (`layout.launcherStyle`). Apps, clipboard, commands, Lens and web actions work in both.
6. **Notes (`NotesModule` + `NotesCapture` + `NotesPage`):** the quick note is a round mark and one slim line beside the window you are in: write, press Enter, and the words run into the pen on the bar as ink. A day or a time at the end is understood as written ("ring the dentist friday 14:30"); Tab makes a to-do. Super+T opens the notes, one page of black smoke with no boxes, beside the window: All, To do, Notes, Days and Scratch, one line to write in, and any note a click away. Ctrl+E (or the module's middle click) makes it wide, the list and a note side by side. Ink moves only when it opens or closes, when a note opens, and when a line is kept, ticked or deleted. One store (`notes.json`) also feeds the Bento notes and calendar cards.
7. **Agent Supervision (`HerdrModule` + `HerdrDrawer`):** See at a glance how many agents are working and which one is waiting on you and for how long; open the drawer to read its latest output and jump straight to its pane in Herdr.

## Non-Negotiable Product Constraints
- **Zero Idle Burn:** Background services (`SystemStats`, `AudioService`, `BrightnessService`, `HerdrService`) poll only while `users > 0` or `spectrumActive`.
- **Fail-Safe Recovery:** Layout/theme mutations never strand the user; `resetSafe` IPC and 10s customizer auto-revert restore a known-good state immediately.
- **Strict Semantic Separation:** `Theme.signal` (`#FF4D29`) indicates focus/selection; `Theme.nominal` (`#B8FF2C`) indicates healthy/active state; `Theme.warning` (`#FFB800` + stripes + `[!]`) is reserved exclusively for faults.

## Capabilities and Constraints
- Bar shapes: `islands`, `pill`, `notch`, `full` (dock), `frameless`, plus the unibody bezel; bottom bar modes include the 22px ruler. Nine bundled presets: Minimal Islands, Classic Island, Rounded Islands, Glass Pills, Prism Wings, Cutout Prism, Neon Noir, Straight and Notch.
- Frame modes inside the bezel: each bar sits `fused`, as `tabs` or `floating`, and each island can attach to the frame on its own (CHAM-27).
- Code rules live in `ARCHITECTURE.md`: file size ceilings, no `sh -c` (argument arrays only), all colour and type from `services/Theme.qml`, GPU-first static geometry (`QtQuick.Shapes`), `Canvas` only for live visualisers and the radial dial.
- External tools are optional and must degrade gracefully when missing (`nmcli`, `bluetoothctl`, `cava`, `brightnessctl`, `matugen`, `herdr-app`, `hc`). Quickshell may start without `~/.local/bin` on `PATH`; launch user-installed tools PATH-safely.
## Brand Commitments
- Name: **Chameleon Shell**. Voice in the UI: plain words in sentence case in every panel ("Power", "Shut down", "Nothing saved yet"). The bar speaks the same way, in few words; `[!]` marks a fault. Only the cockpit looks keep terse hardware-telemetry labels (`NET // OK`, `SYS.CFG`) and uppercase tabular readouts (Settings › Bar › Style › Words on the bar).
- Binding visual rules already recorded in `DESIGN.md` and `AGENTS.md` (JetBrains Mono, semantic accents, compact spec). This file does not restate them.

## Evidence on Hand
- Figma source of truth: `https://www.figma.com/design/Vn3xVuZ1d6G5dm8tIXlInP` (pages 01–04 original design, 05 tokens, 06 live components, 07 live screens, 08 Herdr monitor, 09 frame modes, now built); local copy `design/chameleon.fig`, layer tree `design/figma-layer-tree.txt`.
- Rendered references: `design/screens/` (6-step flow slices, module renders).
- Presets: `presets/*.json` (8). Real usage only — there are no users, testimonials, metrics or benchmarks yet; do not invent any.

## Product Principles
1. **The shape is the setting.** Every look comes from one parametric engine; new features must work across every bar shape and density, not just the one they were designed in.
2. **Quiet until it matters.** At rest the shell recedes; colour and motion are spent only on state that needs the user (focus, a fault, an agent waiting).
3. **Never strand the user.** Any change can be previewed and reverted; a broken module shows a warning tag instead of vanishing.
4. **Costs nothing when unseen.** Nothing polls, animates or spawns processes for a surface that isn't visible.
5. **One action to the thing that needs you.** Status surfaces lead somewhere: a click or keypress jumps to the window, pane or setting in question.

## Accessibility & Inclusion
- Full keyboard operation for drawers and editors (`j`/`k`, `Enter`, `Esc`, number keys for tabs); `Theme.reducedMotion` must disable non-essential animation.
- State is never signalled by colour alone: faults carry `[!]` and stripes, selection carries a solid fill or bracket.
