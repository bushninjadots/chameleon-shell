# System Control Center (3-Bay Cockpit Slab) — Design

Status: approved 2026-12-01 · Date: 2026-12-01
Spec lineage: upgrades [Bento Control Center](2026-11-30-bento-control-center-design.md) · Impeccable surface brief `.impeccable/surfaces/modules-bentocontrolcenter-qml.md` (`seed:c443c1f4f5e74a57`) · Inspiration brief [chameleon-inspiration-brief.md](../../reviews/chameleon-inspiration-brief.md) (#9 island-to-card morph, R4/R7) · Repo rules `AGENTS.md`, `ARCHITECTURE.md`, `DESIGN.md`, `PRODUCT.md`.

## Intent and why

The existing `430px` Bento Control Center consolidated Wi-Fi, Bluetooth, and per-app audio into one panel, but it still feels like a bare utility popup disconnected from the center of the bar and lacks personal identity, schedule context, scratchpad notes, live audio visualization, and layout customization.

The user wants the Control Center to feel like a flagship, customizable desktop command surface:
- A crisp icon module sitting in a center bar notch (with the bar continuing on both sides and remaining editable in `LiveBarEditor`).
- Clicking that center-notch module smoothly morphs the System Control Center downward as one continuous surface.
- Rich, functional cards inside: editable profile picture & banner image, clock & calendar, scratchpad notes, music controls + 32-band spectrum visualizer, and essential quick system settings (volume, brightness, Wi-Fi/BT/DND/Glass, telemetry).
- Full drag-and-drop card customization across the panel (plus hide/show and reset).

## Goals

1. **Center-notch trigger with intact surrounding bar:** Place `bento` in the top bar's center notch (`SYS // CTRL` / 2×2 glyph) while left (`workspaces`) and right (`net`, `volume`, etc.) bar sections continue on either side and stay reorderable via `LiveBarEditor`. Clicking `NET` or `VOL` in the bar continues opening directly into Bay 03's `wifi` or `audio` drill-down view. `clock` / `TacticalIsland` stay untouched until the user swaps them out in `LiveBarEditor`.
2. **Seamless bar-to-panel morphing animation:** Replace the disconnected 1px gap + sudden popup appearance with a flush-anchored, continuous `AdaptiveContainer` (`chassisProfile: "panel"`, `PrismRim`, `DropletBevel`, `GlintPulse` on discrete interactions) that reveals from the center notch via GPU-composited `scale` (from notch ratio toward `1.0`, `transformOrigin: Item.Top`), `Translate.y` (`-10 → 0`), and short staggered bay opacity (`Theme.animMs(190)` open / `140` close, `Easing.OutCubic`, instant under `Theme.reducedMotion`, zero `width`/`height`/margin animations).
3. **3-Bay Cockpit Slab layout (`820×392` default):** Keep identity, schedule, media, notes, and system hardware controls scannable at once without swallowing desktop height, collapsing cleanly to 2 columns (`twoCol = pop.bar.width < 920`) and clamping to screen edges.
4. **In-place drill-down:** Clicking `NET ›`, `BT ›`, or `APPS ›` (or opening via `NET`/`VOL` bar clicks or IPC) slides the host bay (`ControlCenterLayout.findCardBay(bays, "controls")`, defaulting to Bay 03 and falling back to Bay 03 when `controls` is hidden) (`clip: true`, `Translate.x` + opacity, `Theme.animMs(170)`, `Easing.OutCubic`) into `ConnWifiList`/`BentoVpnList`, `ConnBtList`, or `MixerStreamList`/`BentoSinkList`, while the remaining two bays stay visible and live.
5. **Drag-and-drop card customization + persistence:** Every card can be dragged across the 3 bays (or reordered by keyboard in edit mode), hidden/restored, and persisted in `~/.local/state/chameleon/control-center.json`.

## Non-goals

- Replacing `PowerMenu` (header `⏻` still links to `Ui.powerOpen = true`) or `NotificationsDrawer` (Bento keeps the `DND` toggle).
- Deleting `TacticalIsland.qml` or removing `clock` from the default layout (stays until the user swaps it in `LiveBarEditor`).
- Syncing notes with external services (Obsidian vault sync, CalDAV, Nextcloud) or adding remote calendar event feeds.
- Continuous idle animations or background polling while the Control Center is closed.

## Anti-goals (failure even if it works)

- **Card soup:** Wrapping every row inside nested bordered boxes. Bays divide with `1px` `Theme.hairline` rules inside one continuous `AdaptiveContainer` chassis; individual cards sit cleanly inside bay slots with `1px` hairline dividers (only edit-mode drag slots and active focus/toggles show borders).
- **Animating layout geometry:** Animating `width`, `height`, `x`, `y`, or `margins` during the morph or drill-down slide.
- **Idle CPU/GPU burn:** Any `SystemStats`, `BrightnessService`, `MprisService`, `AudioService.spectrumUsers`, `NetDemand`, `Light.users`, or clock tick timer running when `BentoControlCenter` is closed.
- **Focus-grab race breaking image picking:** Opening `zenity` for avatar/banner selection causing `HyprlandFocusGrab` to drop the result or fail to update `control-center.json`.
- **Colour misuse:** `Theme.signal` (`#FF4D29`) only for focus/selection/slider fill/active notch; `Theme.nominal` (`#B8FF2C`) only for ON/healthy; `Theme.warning` (`#FFB800` + `HazardBar` + `[!]`) only for faults.

## Constraints

- **File ceilings (`ARCHITECTURE.md`):** `services/*.qml ≤ 350`, `modules/*.qml ≤ 350`, `components/*.qml ≤ 250`, `DynamicBar.qml ≤ 720` (currently `605`). New state/notes persistence lives in `services/ControlCenterService.qml` (`ShellState.qml` is at `349/350` lines).
- **Width exception (`AGENTS.md` compact spec):** The prior `430px` single-column panel cap is explicitly expanded to `820×392` (`Math.min(820, bar.width - 24)`) for the approved 3-Bay Cockpit Slab, with `10–12px` padding and `4–7px` spacing preserved.
- **Strict QML rules:** Zero `sh -c` (argument arrays via `tools/pick-image.sh` only), zero hardcoded hex outside `Theme.qml`, zero literal font sizes (`Theme.sizeXs..sizeXl` & `Theme.sizeRead`), all durations via `Theme.animMs()`.
- **Refcounted services:** Acquire `SystemStats.users`, `BrightnessService.users`, `MprisService.users`, and `AudioService.spectrumUsers` strictly while the relevant card/panel is open and visible; `NetDemand { scan: true }` only while Bay 03 is showing `wifi` or `bt`.
- **QA compatibility:** Preserve `BentoControlCenter.glassChassis`, `pageItem(n)`, `BentoLogic.js` exports, and keep `tools/bento-check.mjs` passing alongside a new `tools/control-center-check.mjs`.

## Approaches

Selected on the Impeccable decision page (`seed:c443c1f4f5e74a57`) from three dealt layouts:

| Option | Structure | Trade-off | Status |
|---|---|---|---|
| **A (picked)** | **3-Bay Cockpit Slab (`820×392`)** — Bay 01 Identity + Clock/Calendar · Bay 02 Media/32-bin Spectrum + Notes · Bay 03 VOL/LUM + 2×2 Toggles + Telemetry & in-place Bay 03 drill-down | Keeps every requested surface visible simultaneously with low vertical height (`392px`); collapses to 2 bays on displays `< 920px` wide | **Picked** |
| **B** | **Dual-Hero Bento Masonry (`720×476`)** — Top 2-up hero (Profile \| Clock/Calendar), full-width middle Media + Spectrum ribbon, 3-tile lower row | Strongest showcase for the spectrum ribbon, but taller (`476px`) footprint covers more active desktop windows | Passed over |
| **C** | **Split-Wing Command Deck (`760×452`)** — Full-bleed top banner crown over 60% left personal wing and 40% right hardware spine | Strongest banner header, but banner height pushes controls down and leaves less grid symmetry for drag-and-drop | Passed over |

## Design

### 1. Bar Module & Center Notch Morph

- **Module (`modules/bar/BentoModule.qml`):**
  - Keeps `LineIcon { name: "bento" }` (`2×2` grid glyph) + density-aware label (`icon` = glyph; `compact` = glyph + `SYS`; `full` = glyph + `SYS // CTRL`), turning `Theme.signal` when `bar.bentoView !== ""` (or showing subtle active underline/bracket when seated inside a notch tab).
  - **Default placement (`LayoutState.qml` & `presets/*.json`):**
    - Move `"bento"` from `bars.top.right` into `bars.top.center` (`["bento", "clock"]`) across `LayoutState.qml` and `presets/*.json` so it sits in the center while `left` (`workspaces`, etc.) and `right` (`net`, `volume`, etc.) continue on either side.
    - Keep `"bento"` out of `notches[0].modules` (because `BarModuleSlot.qml` disables `LiveBarEditor` drag handles on `notch*` sections, and cockpit presets already pack `["cpumeter", "memmeter"]` inside `notches[0]`). Instead, `bars.top.center` keeps full `LiveBarEditor` drag/reordering, seats in the center notch via `BarGeometry.centerSeat(...)` on `notch` bars, and carries `moduleOverrides["top.center.bento"] = { split: true, attach: "notch", chamferSize: 10 }` so `bento` renders as its own chamfered notch-docked center module beside `clock` without breaking `ClockModule.balanced` or `LiveBarEditor` editability.
    - Live user state (`~/.config/quickshell/chameleon/state/*.json`) is never overwritten; users can also move `bento` anywhere via `LiveBarEditor`.
- **Flush Anchor & Morph (`modules/BentoControlCenter.qml`):**
  - When opened from a center-positioned trigger (`Math.abs(bar.bentoAnchorX - bar.width / 2) < 120` or center notch) on a top bar, the panel centers under the notch (`anchor.rect.x = clamp((bar.width - panelW) / 2)`) and seats **flush** (`gap: 0` or `2px` seam bridge matching the notch shoulder, `corners.tl/tr` squared at the notch throat when `cockpit` is active) instead of floating below a thin dangling line.
  - When opened from a side module (`NET` / `VOL` on the right) or bottom bar, it clamps horizontally near `bar.bentoAnchorX` (respecting `opensUp` on bottom bars) and draws a subtle `Theme.signal` anchor tick bridging the module to the panel.
  - **Reveal animation:** `AdaptiveContainer` mounts at full target size (`panelW × panelH`) and animates an inner reveal wrapper using `scale` (`0.94 → 1.0`, `transformOrigin: opensUp ? Item.Bottom : Item.Top`), `Translate.y` (`opensUp ? 8 : -8 → 0`), and `opacity` (`0 → 1`) over `Theme.animMs(190)` (`Easing.OutCubic`). Closing reverses over `Theme.animMs(140)` before `bar.bentoView = ""` tears down `bentoLoader` (or snaps immediately when `Theme.reducedMotion` is true).

### 2. 3-Bay Cockpit Slab Architecture (`820×392` default)

```text
┌────────────────────────────── [  ⊞ SYS // CTRL  ] ──────────────────────────────┐
│ SYSTEM // CONTROL   [:: EDIT LAYOUT]   [RESET]                        ⏻   ×    │
├─────────────────────────┬──────────────────────────────┬────────────────────────┤
│ 01 // IDENTITY          │ 02 // MEDIA                  │ 03 // CONTROLS         │
│ ┌──────┐                │ [ART] MIDNIGHT TELEMETRY ⏮⏯⏭ │ VOL  ▮▮▮▮▮▮▮▯▯ 72% ›   │
│ │  BN  │ bender@cachy   │       Kairo · 02:14 / 04:08  │ LUM  ▮▮▮▮▮▮▯▯▯ 60%     │
│ └──────┘ [EDIT BANNER]  │ ▁▃▆█▅▃▇█▆▄▂▅▇▄▃▁▄▆█▅▃▅▄▂▁▃▅▄ │ ┌─────────┬─────────┐  │
│          [SYNC WALL]    │                              │ │ NET   › │ BT    › │  │
├─────────────────────────┼──────────────────────────────┤ │ homewifi│ 2 CONN  │  │
│ 01 // CLOCK & CALENDAR  │ 02 // NOTES           [+ NEW]│ ├─────────┼─────────┤  │
│ 11:48        TUE 01 DEC │ ┃ Finish notch morph & drag  │ │ DND     │ GLASS   │  │
│ M  T  W  T  F  S  S     │ │ Test Surge Zen download    │ │ OFF     │ PRISM   │  │
│ 30 [1] 2  3  4  5  6    │ │ Swap wallpaper banner      │ └─────────┴─────────┘  │
│ 7  8  9 10 11 12 13 ... │                              │ CPU 12% MEM 41% 48°C   │
└─────────────────────────┴──────────────────────────────┴────────────────────────┘
```

- **Responsive collapse & bay overflow:** `twoCol = pop.bar.width < 920` and `panelW = Math.min(twoCol ? 600 : 820, Math.max(430, pop.bar.width - 24))`. In 3-column mode (`250 | flex | 276`), default 2-cards-per-bay height is `~392px` (capped at `maxH = 520`). In 2-column mode (`twoCol`), Bay 03 stays pinned on the right (`276px`) while Bays 01 and 02 stack in the left column. Every `BentoBay` wraps its card column in a `Flickable` (`boundsBehavior: Flickable.StopAtBounds`, `clip: true`) so dragging 3+ cards into one bay scrolls smoothly inside the bay without inflating the slab past `maxH`, and drag hit-testing translates pointer `y` through each bay's `contentY`.
- **6 Modular Cards (`modules/bento/cards/`):**
  1. **`profile` (`ProfileCard.qml`):**
     - Banner background (`76px` tall): renders custom banner image (`Image` with `asynchronous: true`, `fillMode: Image.PreserveAspectCrop`, `sourceSize` bounded), or current `WallpaperService.current` when `syncBannerWithWallpaper` is true, with a dark gradient scrim (`Theme.base` `@0.72` at bottom) so text always meets `>= 4.5:1` contrast, falling back cleanly to a subtle `Theme.surface` / `Theme.signal` geometric gradient when no image is set.
     - Avatar (`38×38`): renders custom avatar image (`~/.face` auto-fallback if no custom path set) or crisp `2`-letter uppercase initials badge (`user` from `Quickshell.env("USER")`).
     - Inline action chips on hover/focus (and always visible in `EDIT LAYOUT`): `AVATAR`, `BANNER`, and `SYNC WALL` toggle. Clicking `AVATAR` or `BANNER` invokes `ControlCenterService.pickImage("avatar" | "banner")`.
  2. **`calendar` (`CalendarCard.qml`):**
     - Live tabular clock (`ChronoService.zoned(new Date())`, formatted via `ShellState.layout.clockFormat || "hh:mm AP"`) driven by a `Timer` (`interval: 1000` only when seconds are in format or `15000` otherwise, strictly `running: visible && pop.visible`) plus formatted date (`TUE 01 DEC 2026`).
     - Interactive 7-column month grid computed in `ControlCenterLayout.js` (Monday-start ISO week, `‹` / `›` month navigation, click month header to snap back to today, `Theme.signal` solid pill on today, muted fill on adjacent-month padding days).
  3. **`media` (`MediaCard.qml`):**
     - `MprisService` track title, artist, album art (`sourceSize: Qt.size(38, 38)`), and `⏮` / `⏯` / `⏭` transport controls (no hidden row jump when idle: renders a compact calm `NOTHING PLAYING` state with the flat baseline visualizer so bay geometry stays rock-steady).
     - Live 32-band `SpectrumVis` (`height: 46`) inside Bay 02, setting `wanted: pop.visible && card.visible` so `AudioService.spectrumUsers` is held strictly while visible (benefiting from the stale-frame reset fix in `AudioService.qml`).
  4. **`notes` (`NotesCard.qml`):**
     - Persistent scratchpad backed by `ControlCenterService.notes` (`~/.local/state/chameleon/notes.json`).
     - Compact inline input bar (`+ NEW NOTE` / `Enter` to add), scrollable note list where each item supports: click-to-edit inline, pin/unpin (`Theme.signal` left bar + sorts pinned first), done check-off (strikethrough + muted), and delete (`×`).
     - While typing in a note field, `BentoControlCenter` skips global single-key shortcuts (`1`–`4`, `W`/`B`/`A`, `Space`) so typing notes never toggles Wi-Fi or pauses music! (`Esc` blurs the field first, second `Esc` closes.)
  5. **`controls` (`ControlsCard.qml`):**
     - `VOL` `ParametricSlider` (`AudioService.setVolume`) + `APPS ›` drill-down button; `LUM` `ParametricSlider` (`BrightnessService.set`, visible when `BrightnessService.available`).
     - `2×2` `BentoTile` grid: `NET ›` (`wifi`), `BT ›` (`bt`), `DND`, `GLASS` (`prismRim`).
  6. **`telemetry` (`TelemetryCard.qml`):**
     - Tabular readouts (`CPU`, `MEM`, `TEMP`, `BAT`/AC matching Bento's `UPowerDeviceState.FullyCharged` / `Charging` / `AC` logic) in fixed-width lanes so `9% → 10% → 100%` never jitters neighbors.
     - Single amber `[!]` fault banner with `HazardBar` driven by `BentoLogic.faultLine(...)`.

### 3. In-Place Sub-View Drill-Downs

- Each `BentoBay` hosts a `clip: true` sub-view stack (`home` vs `wifi` | `bt` | `audio`), preserving the exact `ConnWifiList`, `BentoVpnList`, `ConnBtList`, `MixerStreamList`, `BentoSinkList`, `NetDemand`, and `BentoViews` contracts.
- The active drill-down target bay is `ControlCenterLayout.findCardBay(bays, "controls")` (Bay 03 by default; if `controls` is hidden, falls back to Bay 03 / index `2` so `NET`/`VOL` bar clicks and IPC always have a target).
- Drilling into `wifi` / `bt` / `audio` slides only that target bay (`Translate.x` + `opacity`, `Theme.animMs(170)`, `Easing.OutCubic`) and shows a compact bay sub-header (`‹ WI-FI` + `SCAN` + radio toggle, `‹ BLUETOOTH` + toggle, or `‹ AUDIO`). Entering `EDIT LAYOUT` automatically returns to `"home"`, and opening a drill-down exits `editLayout` if active.
- The other two bays stay visible and live so you can adjust per-app audio or switch Wi-Fi without losing your calendar, notes, or spectrum view.

### 4. Drag-and-Drop Customization & Persistence (`services/ControlCenterService.qml` + `ControlCenterLayout.js`)

- **State schemas (both saved atomically via `FileView` with 200ms debounce, zero `sh -c`):**
  1. **`~/.local/state/chameleon/control-center.json`:**
     ```json
     {
       "version": 1,
       "bays": [["profile", "calendar"], ["media", "notes"], ["controls", "telemetry"]],
       "hidden": [],
       "avatarPath": "",
       "bannerPath": "",
       "syncBannerWithWallpaper": true
     }
     ```
  2. **`~/.local/state/chameleon/notes.json`:**
     ```json
     {
       "version": 1,
       "notes": [
         { "id": "n1", "text": "...", "pinned": false, "done": false, "updatedAt": 1796120000 }
       ]
     }
     ```
- **Image picker (`tools/pick-image.sh`):**
  - Executable script (`chmod +x`) trying `zenity --file-selection --title="Select image" --file-filter="Images | *.png *.jpg *.jpeg *.webp *.avif"` (or `kdialog --getopenfilename` fallback).
  - `ControlCenterService.pickingImage` turns `true` while the picker `Process` runs: `BentoControlCenter`'s `HyprlandFocusGrab` binds `active: pop.visible && !ControlCenterService.pickingImage` (or re-opens/keeps state cleanly) so clicking inside `zenity` does not inadvertently lose the picked path; on picker exit `0`, `ControlCenterService` saves the chosen path to `control-center.json` (`syncBannerWithWallpaper: false` when picking a custom banner).
- **Drag-and-Drop in `EDIT LAYOUT` mode:**
  - Clicking `:: EDIT LAYOUT` in the panel header activates edit mode (`editLayout = true`):
    - Each card displays a `::` drag handle on the left of its mini-header and a `−` hide chip on the right.
    - Dragging a card's `::` handle (using a clean `DragHandler` / pointer drag proxy inside `AdaptiveContainer`) tracks pointer position over the 3 bays and highlights the exact target insertion slot (`bayIndex`, `slotIndex`) with a dashed `Theme.signal` drop indicator bar.
    - Releasing calls `ControlCenterLayout.moveCard(bays, cardId, targetBay, targetIndex)` (pure JS, deduplicated; allows moving any card into any bay, with empty bays rendering a full-height drop zone and populated bays scrolling inside their `Flickable` if 3+ cards are stacked).
    - Any hidden cards appear in a bottom `+ ADD CARD` strip (`+ PROFILE`, `+ NOTES`, etc.) + a `RESET LAYOUT` chip in the header.
  - **Keyboard layout editing:** When focused on a card in edit mode, `Alt+Up`/`Alt+Down` moves within the bay, `Alt+Left`/`Alt+Right` moves to the adjacent bay, and `Delete` hides the card.

### 5. Keyboard Map (updated)

- `Esc`: if typing in Notes, unfocus input; else if `editLayout`, exit edit mode; else if a bay is in a sub-view, return to `home`; else close Control Center.
- Global shortcuts (only when no `TextInput` / `TextField` has active focus):
  - `1`–`4`: toggle `NET` / `BT` / `DND` / `GLASS`
  - `W` / `B` / `A`: open `wifi` / `bt` / `audio` sub-view in the drill-down bay
  - `Space`: play/pause MPRIS
  - `E`: toggle `EDIT LAYOUT`
  - `Tab` / `Shift+Tab`: walk interactive controls and tiles cleanly.

## Architecture & File Map

| File | Responsibility | Target size |
|---|---|---|
| `services/ControlCenterService.qml` | Singleton owning `control-center.json`, `notes.json`, 200ms debounced `FileView` saves, CRUD note helpers, `pickImage` `Process`, `pickingImage` guard | ≤ 240 lines |
| `tools/pick-image.sh` | Executable `zenity` / `kdialog` image picker helper (no `sh -c` in QML) | ~25 lines |
| `modules/bento/ControlCenterLayout.js` | `.pragma library` pure helpers: `normalizeLayout`, `moveCard`, `hideCard`, `showCard`, `findCardBay`, `monthGrid` (calendar cells), `clampSlabWidth` | ≤ 160 lines |
| `modules/BentoControlCenter.qml` | Flush/anchored `PopupWindow`, notch morph reveal, header (`EDIT LAYOUT`, `RESET`, `⏻`, `×`), 3-bay / 2-bay container, drag-drop overlay proxy, keyboard routing | ≤ 300 lines |
| `modules/bento/BentoBay.qml` | Scrollable (`Flickable`) bay column from `ControlCenterService.bays[idx]`, drop-slot indicators, empty-bay drop zone, and in-place slide stack for `wifi`/`bt`/`audio` when active drill-down bay | ≤ 220 lines |
| `modules/bento/cards/ProfileCard.qml` | Avatar + editable/wallpaper-synced banner + hover/edit chips | ≤ 140 lines |
| `modules/bento/cards/CalendarCard.qml` | Tabular clock + interactive `ControlCenterLayout.monthGrid` calendar | ≤ 140 lines |
| `modules/bento/cards/MediaCard.qml` | MPRIS track/art/transport + 32-bin `SpectrumVis` (holding `wanted` only when visible) | ≤ 120 lines |
| `modules/bento/cards/NotesCard.qml` | Persistent scratchpad notes (add, inline edit, pin, check-off, delete) | ≤ 180 lines |
| `modules/bento/cards/ControlsCard.qml` | `VOL`/`LUM` `ParametricSlider`s + `2×2` `BentoTile` grid | ≤ 110 lines |
| `modules/bento/cards/TelemetryCard.qml` | `CPU`/`MEM`/`TEMP`/`BAT` tabular strip + `[!]` `HazardBar` fault line | ≤ 90 lines |
| `modules/bento/BentoHome.qml` | Kept thin or retired cleanly once `BentoBay` + cards host the 6 cards (preserve `mediaRow`/`lumRow`/`glassTile` QA aliases if needed or update `BentoControlCenter.home`) | ≤ 100 lines |
| `modules/bar/BentoModule.qml` | Center-notch friendly icon + density states + `notchAnchor` alignment | ≤ 60 lines |
| `modules/DynamicBar.qml` | Smooth close-then-clear lifecycle for morph-out + notch centering when opened from center `bento` | minimal diff (~10L) |
| `services/state/LayoutState.qml` & `presets/*.json` | Move `"bento"` from `right` to `center` (`["bento", "clock"]`) with `moduleOverrides["top.center.bento"]` notch-attach defaults so `left` and `right` continue on either side | config data only |
| `tools/control-center-check.mjs` | Pure JS checks (`ControlCenterLayout.js` drag/drop, calendar math, layout normalization) + isolated offscreen Quickshell test (open/close morph, refcounts `0→1→0` for `SystemStats`/`MprisService`/`BrightnessService`/`AudioService.spectrumUsers`, notes persistence in temp `HOME`, no QML warnings) | test script |

## Verification Plan

1. **Pure logic tests:** `node tools/bento-check.mjs` + `node tools/control-center-check.mjs` (covers `BentoLogic.js`, `ControlCenterLayout.js` card moves/reorders/hides/resets/calendar grids, and isolated offscreen Quickshell service refcounts + notes persistence + mock image picker).
2. **Static & QML review:** `node tools/qml-comment-check.mjs`, `qt_qml_lint.py --summary --qmllint --diff=main`, inline A1–A7 review, line-count check against `ARCHITECTURE.md` ceilings.
3. **Isolated visual capture (nested Hyprland / offscreen):** Verify the 3-Bay Cockpit Slab morphed from the center notch on dark & bright wallpapers, Bay 03 `wifi`/`bt`/`audio` slide-in, `EDIT LAYOUT` drag handles, and `Theme.reducedMotion`.

## Left to the builder

- Exact pixel proportions inside cards within `Theme.sizeXs..sizeXl` / `Theme.sizeRead` and `10–12px` padding.
- Whether `BentoHome.qml` stays as a small card wrapper or delegates directly to `BentoBay` while preserving any QA properties (`home.mediaRow`, `home.lumRow`, `home.glassTile`).
- Exact drag ghost visual styling (translucent card outline with `Theme.signal` border at cursor `x,y`).

## Calls made (for user review)

- **Scope boundary (`ShellState.qml` vs `ControlCenterService.qml`):** Kept all new state (`control-center.json`, `notes.json`, image picker) in a dedicated `services/ControlCenterService.qml` rather than expanding `ShellState.qml` (already `349/350` lines).
- **Center placement via `bars.top.center` + notch override:** Placed `"bento"` in `bars.top.center` (`["bento", "clock"]`, removed from `right`) with `moduleOverrides["top.center.bento"]` (`split: true, attach: "notch"`) rather than `notches[0].modules`, because `notches[0].modules` disables `LiveBarEditor` drag handles and is already full on cockpit presets.
- **Scrollable bays & `< 920px` collapse:** Standardized the 2-column breakpoint to `bar.width < 920`, kept `maxH = 520`, and made each `BentoBay` a `Flickable` so dragging 3+ cards into one bay never overflows or rejects drops.
- **Drill-down follows `controls` card:** Opening `wifi` / `bt` / `audio` slides whichever bay hosts `controls` (falling back to Bay 03 when `controls` is hidden); entering `EDIT LAYOUT` returns to `"home"`.
- **Note typing vs keyboard shortcuts:** While a note input has focus, `1`–`4`, `W`/`B`/`A`, `E`, and `Space` type normally into the note instead of triggering panel toggles; `Esc` exits the input first.
- **Width exception:** Expanded `BentoControlCenter` from `430px` to `820×392` (`≤ bar.width - 24`, collapsing to 2 bays `< 920px`) to match Option A (`3-Bay Cockpit Slab`).
