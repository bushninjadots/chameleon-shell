# Bento Control Center — design

Status: approved 2026-11-30 (user answers folded in after the builder check) · builds on Wave 2 (`30eb207`)
Spec source: `design/master-spec.md` §4.1 (Bento), §2.3–2.4 (bevel, glint). Repo rules: `AGENTS.md`, `ARCHITECTURE.md`, `DESIGN.md`, `PRODUCT.md`.

## Intent and why

Nothing is missing today; the problem is fragmentation. Routine system changes are spread over three
click targets, each opening a differently shaped popup with its own header and padding:

- clock chevron → **Tactical Island** (media, spectrum, volume/brightness sliders, Wi-Fi/BT/DND toggles, telemetry)
- `NET` → **Connections drawer** (Wi-Fi list + password prompt, paired Bluetooth, VPN)
- volume → **Mixer drawer** (master, per-app streams, output device)

Bento makes these **one** system panel: one chassis, one header, one padding rhythm, with Wi-Fi, Bluetooth
and per-app audio opening as detail views that slide in place inside the same panel. Success: every routine
change (pause music, switch network, quiet one app, glance at temperature or battery) starts from the same
surface and never stacks a second popup.

## Goals

- One `≤ 430px` glass panel, `modules/BentoControlCenter.qml`, replacing the Connections and Mixer drawers,
  and replacing Tactical Island once the calendar takes over the clock (see Sequencing).
- A placeable `bento` bar module (any section, notch bay or split island; icon / compact / full density).
- Existing clicks keep working but land in Bento: `NET` → Wi-Fi view, volume → audio view.
- In-place sub-views (Wi-Fi, Bluetooth, audio) with `clip: true`, `Translate` + `opacity`,
  `Theme.animMs(140–200)`, `Easing.OutCubic`; never animating width, height or margins.
- Flat tiles at rest; one glint per discrete change (tile toggle, view switch).
- Full keyboard operation.

## Non-goals

- The calendar (clock click). A separate project after Bento; until then the clock keeps opening Tactical Island.
- Power actions inside Bento. `PowerMenu` stays its own confirmation overlay; Bento only links to it.
- The spectrum visualiser in Bento (the visualiser bar module and the media expander already show it).
- Notification history (stays in `NotificationsDrawer`); Bento only carries the DND toggle.
- New services or new system tools. Everything below exists in `services/` today.

## Anti-goals (failure even if it works)

- Card soup: nested boxes inside boxes. Sections divide with 1px `Theme.hairline` rules (DESIGN.md rule 1).
- A second popup opening from Bento, or a panel that jumps in size while a view slides.
- Anything running while Bento is closed: no polls, no cava, no light feed, no timers.
- Colour misuse: `Theme.signal` only for focus/selection/slider fill, `Theme.nominal` only for ON/healthy,
  `Theme.warning` only for faults and always with `[!]`.

## Constraints

- Width `≤ 430px`, padding 10–12, row spacing 4–7 (AGENTS.md compact spec). Bar-anchored `PopupWindow`
  like today's drawers, closed by `HyprlandFocusGrab` on outside click and by `Esc`.
- File ceilings: `modules/*.qml` ≤ 350, `components/*.qml` ≤ 250, `DynamicBar.qml` ≤ 720 (549 now).
- No hex, no literal font sizes (`Theme.sizeXs..sizeXl`), no `sh -c`; durations through `Theme.animMs()`.
- Refcounted demand only while open: `SystemStats.users`, `BrightnessService.users`, `MprisService.users`,
  `NetDemand { scan }` only while the Wi-Fi or Bluetooth view is showing.
- Glass: the panel chassis is an `AdaptiveContainer` with `chassisProfile: "panel"`; rim and bevel follow the
  same rule as bars (on when `prismRim` is on, never on bezel-fused) and hold `Light.users` only while drawing.

## Approaches

| | Approach | Trade-off |
|---|---|---|
| **A (picked)** | New Bento shell (`modules/BentoControlCenter.qml` + small pieces in `modules/bento/`) that reuses the list components already split out of today's drawers (`ConnWifiList`, `ConnBtList`, `MixerStreamList`) as its sub-views; old drawer windows retired. | One consistent panel, no duplicated list logic; needs a short retirement step. |
| B | Bento as a frame around the three drawers' existing contents. | Fastest, but keeps three headers and paddings inside one box: the clutter this exists to remove. |
| C | Grow Tactical Island into Bento. | Keeps its wiring, but it is tied to the clock (moving to the calendar) and would pass the file ceilings. |

The user picked **A**.

## Design

### Entry points

| Trigger | Opens |
|---|---|
| `bento` bar module (new) | Bento, home face |
| `NET` module click | Bento, Wi-Fi view (was Connections drawer) |
| Volume module left click | Bento, audio view (was Mixer drawer); right click still mutes |
| Clock chevron | **unchanged**: Tactical Island until the calendar project replaces it |
| IPC `chameleon bento [home\|wifi\|bt\|audio]` | toggle / open at a view on the focused screen's bar |
| IPC `connections`, `mixer` | kept as aliases: `bento wifi`, `bento audio` |

One open state per bar: `DynamicBar.bentoView` (`""` = closed, else `home | wifi | bt | audio`).
Opening closes the other drawers, as the drawers do with each other today.

### Panel and home face (430px)

```text
┌ SYSTEM // CONTROL ─────────────────────── ⏻  × ┐   header: title · power link · close
│ ▣  TRACK TITLE                     ⏮  ⏯  ⏭     │   media (hidden row when no player)
│    ARTIST                                       │
│ VOL ▮▮▮▮▮▮▮▮▯▯▯▯  72%                  APPS ›   │   master volume · drill to audio view
│ LUM ▮▮▮▮▮▮▯▯▯▯▯▯  60%                           │   brightness (only if available)
├───────────┬───────────┬───────────┬────────────┤
│ NET     › │ BT      › │ DND       │ GLASS      │   4 toggle tiles
│ homewifi  │ 2 PAIRED  │ OFF       │ ON         │
├───────────┴───────────┴───────────┴────────────┤
│ CPU 12%  MEM 41%  TEMP 48°C  BAT 82% DIS        │   telemetry row
│ [!] THERMAL // 91°C — throttling likely         │   fault line, only when a fault exists
└─────────────────────────────────────────────────┘
```

- Media: `MprisService` (title, artist, art, play/pause, previous, next). The whole row hides when no player.
- Sliders: `ParametricSlider` (existing) for `AudioService.setVolume` and `BrightnessService.set`.
- Toggle tiles (`modules/bento/BentoTile.qml`): tile body toggles, `›` drills in.
  NET = `NetworkService.setWifi` (sub-label SSID or `OFFLINE`), BT = `setBt` (paired count),
  DND = `NotificationService.setDnd`, GLASS = the `prismRim` geometry switch (rim + droplet bevel + glint),
  written the way SYS.CFG's "Prism glass" toggle writes it (global, or bar scope when the bar overrides it).
  Presets stay in SYS.CFG: a preset replaces the whole layout and nothing records a "current" one, so it is
  not a quick setting (user decision).
  ON tiles use `Theme.nominal` text; the focused tile gets a `Theme.signal` bracket.
- Telemetry: `SystemStats.cpu`, `mem`, `cpuTemp`; battery from `UPower.displayDevice` (`AC` when none).
  Fault line, first fault wins: `[!] NET // OFFLINE` (no active link, or `NetworkService.lastError`), thermal
  > 85°C, battery < 15% and not charging. Amber with `[!]` and a `HazardBar` edge.

### Sub-views (slide in place)

```text
┌ ‹ WI-FI ──────────────────────── [ON] ⏻  × ┐   header swaps: back · view title · its radio toggle
│ ▂▄▆ homewifi                     CONNECTED  │   ConnWifiList (scan + password prompt as today)
│ ▂▄  neighbour                         WPA2  │
│ ── VPN ─────────────────────────────────── │   VPN rows (only if profiles exist), moved from
│ WG  office                              OFF │   ConnectionsDrawer into modules/bento/BentoVpnList.qml
└─────────────────────────────────────────────┘
```

- **Wi-Fi**: `ConnWifiList` + VPN rows; the header keeps the drawer's `SCAN` button next to the radio toggle.
- **Bluetooth**: `ConnBtList`.
- **Audio**: the master slider with its mute toggle at the top, then `MixerStreamList`, then output device rows
  (moved from `MixerDrawer` into `modules/bento/BentoSinkList.qml`).
- The list components keep their `drawer` contract: Bento provides `cockpit` and `pwTargetSsid`.
- Transition: home and the active sub-view sit in one `clip: true` content area; the incoming view translates
  in from the right (back: from the left) with opacity, `Theme.animMs(170)`, `Easing.OutCubic`.
  Reduced motion snaps. The panel height is the max of the two during the slide, then settles to the new
  view's height in one step (no animated height).
- Sub-view height caps at the panel max (520) and scrolls inside, as the drawers do today.

### Motion and glint

- One `GlintPulse` on the panel: fires on a tile toggle, a view switch, a mode swap. Never on hover, never on a timer.
- Opening Bento also counts as "panel open" for the bar's own glint (`DynamicBar.anyPanelOpen` includes it).

### Keyboard

`Esc` = back from a sub-view, else close. `1`–`4` toggle NET/BT/DND/GLASS. `W`/`B`/`A` open the Wi-Fi,
Bluetooth, audio views. `Space` = play/pause. `←`/`→` on a focused slider = ±5%. `Tab` walks the tiles; the
focused tile shows the `Theme.signal` bracket.

### The `bento` bar module

`modules/bar/BentoModule.qml`, registered in `DynamicBar.registry` and `ModuleCatalog.names` as `BENTO`.
Icon: a 2×2 tile glyph (`LineIcon`, new `"bento"` shape if needed). Density: icon = glyph; compact = glyph +
`SYS`; full = glyph + `SYS // CTRL`. Shows `Theme.signal` while Bento is open, like the clock chevron.

### Files

| File | Change |
|---|---|
| `modules/BentoControlCenter.qml` | new: popup window, header, view switching (≤ 350) |
| `modules/bento/BentoHome.qml` | new: media, sliders, tiles, telemetry (≤ 350) |
| `modules/bento/BentoTile.qml`, `BentoVpnList.qml`, `BentoSinkList.qml`, `BentoLabel.qml` | new, small |
| `modules/bar/BentoModule.qml` | new bar module |
| `modules/DynamicBar.qml` | `bentoView`, loader, registry entry, anyPanelOpen |
| `modules/bar/NetModule.qml`, `VolumeModule.qml` | clicks open Bento views |
| `modules/bar/NotificationsModule.qml`, `modules/bar/ConceptTopDetails.qml` | stop opening/closing the retired drawers; close Bento instead |
| `modules/bar/ModuleCatalog.js` | `bento: "BENTO"` |
| `shell.qml` | IPC `bento`; `connections`/`mixer` become aliases |
| `services/state/LayoutState.qml`, `presets/*.json` | `bento` appended to the default right section |
| `modules/ConnectionsDrawer.qml`, `modules/MixerDrawer.qml` | deleted in the retirement step |

### Sequencing (beads)

1. `bento` module + `bentoView` state + empty panel shell + IPC (opens, closes, focus grab, no content).
2. Home face: media, sliders, tiles, telemetry, faults; refcounts.
3. Sub-views + slide transition; VPN and sink lists moved; `NET`/volume rerouted.
4. Glint, keyboard, reduced motion; retire Connections and Mixer drawers; IPC aliases.
5. Verification (static checks, QA copy renders, idle/refcount checks); ask before `smoke.sh`.
6. Figma: add the Bento screen and the `bento` module to the Figma file (AGENTS.md mirror rule).

Tactical Island's retirement belongs to the calendar project, not this epic.

## Left to the builder

- Exact tile and row sizes within the compact spec; icon glyph details.
- Whether `BentoHome` splits further to stay under its ceiling.
- Anchor x for the popup: under the `bento` (or `NET`/volume) module that opened it, clamped to the screen.
  From a bottom bar the panel opens upwards (decided).

## Calls made (reviewed and accepted by the user)

- Fourth tile is GLASS, not a preset/mode swap (user decision after the builder check).
- Nothing the retired drawers do is lost: Wi-Fi `SCAN`, the NET OFFLINE fault, master mute; the audio view repeats the master slider.
- Figma sync stays the last step; approving this doc is the sign-off for building UI that is not in Figma yet.

- Tile body toggles, `›` drills in (two targets per tile).
- Power is a header link to `PowerMenu`, not a tile.
- `bento` is appended to default layouts and presets in the right section; the user's live layout is untouched
  (they place it with the Live Bar Editor).
- `connections` / `mixer` IPC kept as aliases so existing Hyprland binds keep working.
- No new Hyprland bind is added (`hyprland.lua` is the user's); suggested: `Super+A` → `qs ipc call chameleon bento`.
