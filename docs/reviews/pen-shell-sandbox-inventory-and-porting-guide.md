# Pen.dev Shell Sandbox: Inventory, Review, and Safe Porting Guide

**Status:** read-only inventory complete; no prototype files copied and no Chameleon implementation files changed for this review.

## What this project is

The Pen document at `/home/bender/.pencil/documents/f5c153b0-a172-482f-aa01-396e33750ce6/untitled.pen` is a 461-byte Pen 2.26 document. It contains one page with a browser frame named `Shell Sandbox · Live`, sized 2042×1187, pointing to `http://localhost:4780/?v=5`. The actual application source is the neighboring `sandbox/` directory, not the `.pen` document.

The sandbox README describes a static, no-build ES-module prototype served with `python3 -m http.server 4780`. It is a browser simulation of a Hyprland/Quickshell desktop. Its DOM, CSS, Canvas, local browser state, and simulated services make it useful as an interactive visual and behavior reference. It is not a Quickshell application and cannot be dropped into the live shell as-is.

The sandbox contains 51 files and about 4,976 lines across 34 JavaScript modules and five CSS files; it occupies about 6.6 MB. There is no `package.json`, native QML, application service layer, or automated test suite in the sandbox. `dev/shot.html` is a development capture harness.

## Complete source inventory

### Composition and prototype-only inspector

- `sandbox/index.html` — browser document and stylesheet/module entry point.
- `sandbox/src/main.js` — composition root; mounts the prototype's wallpaper, frame, widgets, windows, docks, bars, island, overlays, editor, stash, switchers, reactor, and inspector. It also opens example windows and a notification on startup.
- `sandbox/src/components/shell.js` — browser DOM helpers, time formatting, shared viewport measurements.
- `sandbox/src/inspector.js` — sandbox-only schema inspector for editing tokens, geometry, motion, and demo events; it is not intended as a shell module.
- `sandbox/dev/shot.html` — development capture page.

### Configuration and shared core

- `sandbox/src/config/defaults.js` — layout, shape, material, typography, motion, visibility, and wallpaper defaults.
- `sandbox/src/config/presets.js` — Shard, Monolith, Soft Drift, Signal Brutal, Neon Noir, and Overcast Relay presets.
- `sandbox/src/config/livebar.js` — demo bar modules, window/frame defaults, and widget defaults.
- `sandbox/src/config/wallpapers.js` — 17 image and procedural wallpaper entries.
- `sandbox/src/core/store.js` — reactive in-browser state store with debounced `localStorage` persistence.
- `sandbox/src/core/tokens.js` — translates store values into CSS custom properties.
- `sandbox/src/core/geometry.js` — SVG helpers for shape paths, rings, sparklines, and arcs.
- `sandbox/src/core/motion.js` — requestAnimationFrame loop, spring integrator, global mouse position.
- `sandbox/src/core/palette.js` — local palette extraction and HSL conversion.
- `sandbox/src/core/surface.js` — CSS/DOM surface treatment.
- `sandbox/src/core/dotmatrix.js` — dot-matrix text and barcode SVG generation.
- `sandbox/src/core/icons.js` — inline SVG icon paths and helper.

### Simulated system services

- `sandbox/src/system/sim.js` — in-memory demo apps, windows, workspaces, battery, volume, brightness, Wi-Fi, Bluetooth, media, notifications, and randomly changing telemetry. Its source explicitly says it has no real OS access and names real integrations as future port targets.
- `sandbox/src/system/music.js` — demo tracks, playback clock, lyrics, and optional WebAudio step-sequencer/analyser. This is synthetic browser audio, not MPRIS playback or system capture.

### UI modules

- `sandbox/src/components/bar.js` — classic bar and module popovers.
- `sandbox/src/components/cyberbar.js` — denser cyber/HUD bar.
- `sandbox/src/components/relaybar.js` — Overcast Relay bar skin and route-style telemetry.
- `sandbox/src/components/bareditor.js` — in-browser bar module arrangement/configuration.
- `sandbox/src/components/island.js` — idle/media/expanded/lyrics/notification/volume/charging island states.
- `sandbox/src/components/dock.js` — application dock.
- `sandbox/src/components/frame.js` — desktop edge/frame treatment.
- `sandbox/src/components/windows.js` — draggable/resizable/minimizable/maximizable mock windows and demo app content.
- `sandbox/src/components/switcher.js` — workspace/window overview and navigation over mock window data.
- `sandbox/src/components/wallswitch.js` — orbiting wallpaper cards, hand motion, wheel/drag momentum, keyboard navigation, selection and preview.
- `sandbox/src/components/wallpaper.js` — procedural/image wallpaper rendering, thumbnails, and browser-side transition effects.
- `sandbox/src/components/stash.js` — browser file picker/drop, type filters, previews, delete, and prototype wallpaper/play actions.
- `sandbox/src/components/overlays.js` — toast notifications, control center, and app launcher.
- `sandbox/src/components/apps.js` — mock terminal/files/music/editor/monitor/browser/settings windows.
- `sandbox/src/components/widgets.js` — desktop widgets and visual effects.
- `sandbox/src/components/hudwidgets.js` — HUD-style widgets.
- `sandbox/src/components/reactor.js` — animated circular media reactor.

### Styling and images

- CSS: `styles/shell.css`, `styles/inspector.css`, `styles/cyber.css`, `styles/reactor.css`, `styles/relay.css`.
- Sandbox images: `assets/hand.png`; wallpapers `assets/walls/{basalt,bloom,dune,forest,glacier,neon,plateau,ridge}.png`.
- The parent Pen document directory also contains 13 additional image references and `shaders/{glass-lens,smoke,tube}.glsl`. The sandbox source references its own hand and eight wallpaper images; the extra images and shaders were not found in the sandbox code path during this inventory.

### Browser interactions

The demo wires these shortcuts: backtick toggles the inspector; Alt+Space opens the launcher; Alt+C the control center; Alt+W/Tab the overview; Alt+P the wallpaper switcher; Alt+M the reactor; Alt+B the bar editor; Alt+S the stash; Alt+Enter opens a mock terminal; Alt+Q closes a mock window; Alt+1–9 and Alt+arrow keys switch mock workspaces; Escape closes overlays.

## Prototype behavior and real integration scope

**Product direction:** every simulated behavior listed here is intended to become real Chameleon functionality and be integrated with the existing shell. The browser prototype is the visual and interaction reference; its mock services and browser-only state are not the implementation. Port each behavior into its native Chameleon owner and connect it to the real service or compositor action. Keep the existing feature where it already works, and close the concrete gaps found in comparison.

| Area | Prototype behavior | Required real Chameleon integration |
|---|---|---|
| Visual shell | DOM/CSS rendering, interactive layout, animation, hover/click/drag/wheel behavior, token/preset preview | Recreate or align the behavior in native Quickshell surfaces, with real Wayland geometry, input and compositor ownership |
| Design state | Token edits and presets, saved to browser `localStorage` | Persist through Chameleon's `ShellState` and existing configuration model, including supported per-monitor behavior and safe migrations |
| Windows/workspaces | Drag, resize, focus, minimize/maximize, workspace move/switch, overview on demo records | Drive real Hyprland clients and workspaces, and make each window action operate on the selected client |
| System status | Interactive toggles and changing sample CPU/memory/temperature/battery/media values | Read live values and send actions through the owning NetworkManager, PipeWire, UPower, Hyprland, brightness, and telemetry services |
| Music | Synthetic sequencer/audio analyser, sample tracks and lyrics | Use real MPRIS transport/metadata and system audio data while preserving the prototype's intended presentation and interactions |
| Wallpaper | 17 browser-side image/procedural choices and visual transition previews | Select/apply actual desktop wallpapers and synchronize wallpaper transitions, Matugen, and `Theme` with shell-wide appearance |
| Stash | File picker and HTML drag/drop, filters, previews, deletion, prototype-local wallpaper/play actions | Handle real dropped files/links and durable storage, with working previews, cross-app handoff, and actions routed to the owning services |
| Launcher/control/power | Keyboard navigation and controls update the simulation; the power action explicitly reports that it is simulated | Launch real applications, change real system controls, and invoke supported session actions through Chameleon services |

The stash's persistence is specifically limited: small images under 450 KB may be stored as data URLs, and small text is read with a 2 KB preview cap. Other entries use browser object URLs, which are excluded from its stored list and expire with the session. Dropped links/URLs are not ingested by the current drop handler, which reads files. The prototype is therefore a useful stash interaction demo, not durable stash storage.

## Existing Chameleon owners and overlap

Chameleon already has native implementations for most prototype areas. The inventory found 181 existing modified/deleted/untracked paths in the working tree at review time, including many of these owners. Treat that state as user/agent work and preserve it.

| Prototype area | Existing native Chameleon owners | Porting note |
|---|---|---|
| Tokens/presets/state | `services/Theme.qml`, `services/ShellState.qml`, `services/state/*`, `presets/*` | Use existing Theme tokens and state inheritance; CSS variables are a reference, not a second live theme system. |
| Bar, modules, editor | `modules/DynamicBar.qml`, `modules/bar/*`, `modules/LiveBarEditor.qml`, `modules/customizer/*` | Compare interaction details against the current bar/editor before proposing changes; do not replace these files with browser modules. |
| Island and media | `modules/island/*`, `services/MprisService.qml`, `services/AudioService.qml` | Replace demo values and transport with existing real services. |
| Wallpaper switcher and transitions | `modules/WallpaperSwitcher.qml`, `modules/WallpaperCarouselSwitcher.qml`, `modules/wallpaper/*`, `services/WallpaperService.qml`, `modules/WallpaperTransition.qml` | The hand/orbit interaction already has native counterparts; use the browser version for visual comparison and identify concrete deltas first. |
| Stash | `modules/stash/*`, `services/StashService.qml`, `tools/stash-box.py` | Keep the filesystem-backed service and real file handling; browser object-URL behavior is not a persistence model. |
| Windows, workspaces, frame | `modules/WindowSwitcher.qml`, `modules/WorkspaceOverview.qml`, `modules/WindowFocusOverlay.qml`, `modules/ScreenBezelLayer.qml` | Use real Hyprland-backed clients and geometry. |
| Dock, launcher, control center, widgets | `modules/CornerDock.qml`, `modules/Launcher.qml`, `modules/BentoControlCenter.qml`, `modules/bento/*`, `modules/dashboard/*` | Compare one user flow at a time; replace simulated callbacks with the service that owns the real action. |
| External services | `services/Hypr.qml`, `NetworkService.qml`, `AudioService.qml`, `SystemStats.qml`, `BrightnessService.qml`, `WallpaperService.qml`, `NotificationService.qml`, and others | Existing services are the only route from a ported UI to system state/actions. |

## Safe collaboration and porting guide for Claude, Antigravity, and opencode

1. **Start from the source inventory.** Read this document, then inspect the specific Pen source file and the matching Chameleon owner. The Pen sandbox is a read-only reference until a feature delta is agreed.
2. **Preserve the current tree.** Before editing, inspect `git status` and the target-file diff. The 181-path worktree was already dirty during this review. Coordinate file ownership with the other agents; do not reset, restore, bulk-copy, rename over, or reformat existing work.
3. **Choose one vertical slice.** Write down the user-visible difference, the current native behavior, the Pen reference behavior, and the exact native files that need changing. Avoid a whole-project conversion wave.
4. **Keep the native boundaries.** Port behavior into existing QML modules and services. Reuse `Theme.*` tokens, `ShellState`, and existing services. Use actual Hyprland, audio, network, wallpaper, notification, and filesystem services for real actions; do not carry over `sim.js`, fake telemetry, fake clients, mock app windows, or prototype-only inspector state.
5. **Keep ownership and limits.** Follow `AGENTS.md`, `ARCHITECTURE.md`, and `DESIGN.md`: Theme tokens rather than literal colors, existing file ceilings, service/module boundaries, and no edits to unrelated subsystems. Never edit `state/*.json` as part of a port unless a task explicitly requires a migration and it is reviewed.
6. **Review before integration.** Have a second agent review the specific diff for both visual/spec parity and architecture/state safety. Run only the verification required by the task and project guidance; report any visual or live-system behavior that could not be checked.

### Slice completion criteria

A slice is ready to integrate when its target behavior is stated, native ownership is clear, the exact Pen reference and current native implementation have been compared, its changes are limited to agreed files, all values/actions flow through the correct Chameleon state/service, and the focused review/verification has been reported. If the behavior already exists natively, record that and port no duplicate component.

## Access and provenance notes

The current Codex conversation did not expose a `pencil` MCP server. The local `pen` CLI is installed but its startup fails in this restricted execution environment while querying network interfaces (`uv_interface_addresses`). The local source tree was read directly; no Pen document was changed, no source files were copied, and no live Chameleon files were overwritten. Pen.dev's documented external-client setup requires opening a `.pen` document, enabling the client in Settings → MCP, then restarting/reloading the client; a newly started session should confirm `pencil` is present before relying on MCP tools.
