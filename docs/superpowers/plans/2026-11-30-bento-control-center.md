# Bento Control Center Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** One ≤ 430px glass system panel (Bento) replacing the Connections and Mixer drawers, opened from a new `bento` bar module, `NET`, volume and IPC.

**Architecture:** A bar-anchored `PopupWindow` (`modules/BentoControlCenter.qml`) per bar, driven by `DynamicBar.bentoView`; a home face and three sub-views (reusing `ConnWifiList`, `ConnBtList`, `MixerStreamList`) slide inside one clipped area. Pure decisions (view routing, fault line, key map) live in `modules/bento/BentoLogic.js` and are tested with node.

**Tech Stack:** Quickshell 0.3.2 (Qt 6.12 QML), existing services (`NetworkService`, `AudioService`, `MprisService`, `BrightnessService`, `SystemStats`, `NotificationService`, `Light`), `GlintPulse`, `AdaptiveContainer`.

**Spec:** `docs/superpowers/specs/2026-11-30-bento-control-center-design.md`

## Global Constraints

- Panel width ≤ 430px; padding 10–12; row spacing 4–7; max height 520 with inner scrolling.
- File ceilings: `modules/*.qml` ≤ 350 (DynamicBar ≤ 720, now 549), `components/*.qml` ≤ 250, pure `.js` ≤ 480.
- No hex outside `Theme.qml` / `ThemeState.qml` / `presets/`; font sizes only `Theme.sizeXs..sizeXl`; no `sh -c`.
- Durations through `Theme.animMs()`; slide 170ms `Easing.OutCubic`; reduced motion snaps; nothing animates width/height/margins.
- `Theme.signal` = focus/selection/slider fill only; `Theme.nominal` = ON only; `Theme.warning` = faults only, with `[!]`.
- Demand only while open: `SystemStats.users`, `BrightnessService.users`, `MprisService.users`; `NetDemand { scan: true }` only in the Wi-Fi/BT views.
- Clock click stays on Tactical Island. `PowerMenu` stays separate (header link sets `Ui.powerOpen`).
- Never edit `state/*.json`; never run `tools/smoke.sh` without asking; leave `integrations/zen/matugen-colors.css` alone.
- Commit per task on a feature branch; merge to `main` only when the user says so.

## Review Focus

- No MPRIS player: the media row disappears, the panel does not leave a gap → Task 3 QA asserts `mediaRow.visible === false` with no player.
- No backlight / no battery (desktop, external monitor): LUM row hidden, BAT cell reads `AC`, no fault → `faultLine` cases in Task 1 + Task 3 QA.
- Opening the Wi-Fi view with the radio off: list area shows the drawer's "radio off" state, `SCAN` disabled, no scan spawned → Task 4 QA.
- `bento` placed on the bottom bar or on the second screen: panel opens upward on bottom bars, on the bar that was clicked → Task 2 QA (bottom-bar instance).
- Rapid open/close or switching views mid-slide: ends on the last requested view, refcounts back to 0 when closed → Task 4/5 QA.

---

### Task 1: Pure Bento logic (TDD)

**Files:**
- Create: `modules/bento/BentoLogic.js` (`.pragma library`)
- Create: `tools/bento-check.mjs` (same loader pattern as `tools/deck-check.mjs`)

**Interfaces:**
- Produces:
  - `normalizeView(v: string) -> "" | "home" | "wifi" | "bt" | "audio"` (unknown → `"home"`, empty/null → `""`)
  - `toggleView(current: string, requested: string) -> string` (requested defaults to `"home"`; same as current → `""`; else requested)
  - `faultLine(s: {connected: bool, lastError: string, cpuTemp: number, battPct: number, charging: bool}) -> string`
  - `keyAction(key: string) -> "" | "toggle-net" | "toggle-bt" | "toggle-dnd" | "toggle-glass" | "view-wifi" | "view-bt" | "view-audio" | "play-pause"`

- [ ] **Step 1: Write `tools/bento-check.mjs` with these cases**

```js
eq(normalizeView(""), ""); eq(normalizeView("wifi"), "wifi"); eq(normalizeView("nope"), "home")
eq(toggleView("", undefined), "home"); eq(toggleView("home", "home"), ""); eq(toggleView("home", "audio"), "audio")
eq(faultLine({ connected: true, lastError: "", cpuTemp: 50, battPct: 0.8, charging: false }), "")
eq(faultLine({ connected: false, lastError: "", cpuTemp: 50, battPct: -1, charging: false }), "[!] NET // OFFLINE — no active link")
eq(faultLine({ connected: true, lastError: "auth failed", cpuTemp: 50, battPct: -1, charging: false }), "[!] auth failed")
eq(faultLine({ connected: true, lastError: "", cpuTemp: 91, battPct: 0.1, charging: false }), "[!] THERMAL // 91°C — throttling likely")
eq(faultLine({ connected: true, lastError: "", cpuTemp: 50, battPct: 0.1, charging: false }), "[!] BAT // 10% — plug in")
eq(faultLine({ connected: true, lastError: "", cpuTemp: 50, battPct: 0.1, charging: true }), "")
eq(faultLine({ connected: true, lastError: "", cpuTemp: 50, battPct: -1, charging: false }), "")   // no battery
eq(keyAction("1"), "toggle-net"); eq(keyAction("4"), "toggle-glass"); eq(keyAction("w"), "view-wifi")
eq(keyAction("A"), "view-audio"); eq(keyAction(" "), "play-pause"); eq(keyAction("x"), "")
```

- [ ] **Step 2:** `node tools/bento-check.mjs` → FAIL (file missing).
- [ ] **Step 3:** Implement the four functions. Fault order: NET (lastError first, then offline) → thermal (> 85, rounded °C) → battery (< 0.15, not charging, rounded %). Strings exactly as in the tests.
- [ ] **Step 4:** `node tools/bento-check.mjs` → `all cases pass`.
- [ ] **Step 5:** Commit `feat(bento): pure view/fault/key logic with node check`.

### Task 2: `bento` module, bar state, IPC and the empty panel

**Files:**
- Create: `modules/BentoControlCenter.qml`, `modules/bento/BentoLabel.qml`, `modules/bar/BentoModule.qml`
- Modify: `modules/DynamicBar.qml` (state, loader, registry), `modules/bar/ModuleCatalog.js` (`bento: "BENTO"`), `shell.qml` (IPC), `services/state/LayoutState.qml:20` (append `"bento"` to top `right`), the top bar's `right` array in each `presets/*.json` (`hud-max.json` has two bars: top only)

**Interfaces:**
- Consumes: `BentoLogic.toggleView`, `normalizeView`
- Produces:
  - `DynamicBar.bentoView: string` (`""` closed); `DynamicBar.openBento(view: string)` (sets `normalizeView(view) || "home"`, closes `drawerOpen`/`connOpen`/`mixerOpen`); `DynamicBar.toggleBento(view: string)` (via `toggleView`)
  - `DynamicBar.bentoAnchorX: real` (set by the opener to the clicked module's centre x in bar coords)
  - `BentoControlCenter { required property var bar }` with `view: string` (= `bar.bentoView`), `cockpit: bool`, `pwTargetSsid: string`, `content: Item` (where Task 3/4 put views)
  - IPC `chameleon bento(view: string): string` → `"OK"` (toggles on the focused bar)

- [ ] **Step 1:** QA harness (scratchpad copy, like earlier waves): `DynamicBar` top + bottom; call `top.toggleBento("")`, assert `top.bentoView === "home"` and a `BentoControlCenter` instance exists; `toggleBento("")` again → `""`; `bottom.openBento("wifi")` → panel y is above the bottom bar. Run → FAIL.
- [ ] **Step 2:** Implement. Panel: `PopupWindow` anchored to `bar` (top bar: below; bottom bar: `anchor.rect.y` so the panel sits above), x = `clamp(bar.bentoAnchorX - width/2, 12, bar.width - width - 12)`, width 430; `HyprlandFocusGrab` clears `bar.bentoView`; `Esc` closes; chassis `AdaptiveContainer { chassisProfile: "panel" }` with `prismRim`/`prismBevel` = `bar.prismRimOn`; header `SYSTEM // CONTROL` + power link (`Ui.powerOpen = true; bar.bentoView = ""`) + close. `DynamicBar.anyPanelOpen` includes `bentoView !== ""`. Module: 2×2 glyph (`LineIcon` name `"bento"`, add the shape if missing), compact `SYS`, full `SYS // CTRL`, `Theme.signal` while open.
- [ ] **Step 3:** QA harness → PASS; `qmlformat` on touched files; `node tools/geometry-check.mjs`.
- [ ] **Step 4:** Commit `feat(bento): bar module, per-bar open state, IPC and panel shell`.

### Task 3: Home face

**Files:**
- Create: `modules/bento/BentoHome.qml`, `modules/bento/BentoTile.qml`
- Modify: `modules/BentoControlCenter.qml` (show `BentoHome` when `view === "home"`)

**Interfaces:**
- Consumes: `BentoLogic.faultLine`; `BentoControlCenter.view`, `bar`
- Produces: `BentoTile { label: string; sub: string; on: bool; drill: bool; signal toggled(); signal drilled() }`; `BentoHome { required property var panel; signal changed() }` (`changed` fires on any tile toggle, for the glint in Task 5)

- [ ] **Step 1:** QA harness: open home; assert `SystemStats.users`, `BrightnessService.users`, `MprisService.users` each +1 while open and back when closed; with no player `mediaRow.visible === false`; GLASS tile `on === (ShellState.barValue(barId, "prismRim") === true)`; toggling GLASS flips `prismRim` the way `DecalsFxCard` does (global, or bar scope when overridden). Run → FAIL.
- [ ] **Step 2:** Implement per the spec's home sketch: media row (`MprisService`), VOL/LUM `ParametricSlider`s (LUM only if `BrightnessService.available`), `APPS ›` → `bar.openBento("audio")`; tiles NET (`setWifi`, sub = SSID or `OFFLINE`, `›` → wifi), BT (`setBt`, sub = `btDevices.filter(d => d.connected).length + " CONNECTED"`, `›` → bt), DND (`setDnd`), GLASS; telemetry `CPU MEM TEMP BAT` (`UPower.displayDevice`, `AC` when absent); fault line from `faultLine` with `HazardBar`. Sections split by 1px `Theme.hairline` rules, no nested boxes.
- [ ] **Step 3:** QA → PASS; screenshot the panel on a glass bar and on a solid bar; `qmlformat`; line counts.
- [ ] **Step 4:** Commit `feat(bento): home face with media, sliders, tiles and telemetry`.

### Task 4: Sub-views, slide, rerouted clicks

**Files:**
- Create: `modules/bento/BentoVpnList.qml` (VPN rows moved from `ConnectionsDrawer.qml:155-225`), `modules/bento/BentoSinkList.qml` (sink rows moved from `MixerDrawer.qml:114-205`)
- Modify: `modules/BentoControlCenter.qml` (views + slide), `modules/bar/NetModule.qml:53` → `bar.toggleBento("wifi")`, `modules/bar/VolumeModule.qml:17` left click → `bar.toggleBento("audio")`, `modules/bar/NotificationsModule.qml:82-84` (close `bentoView` instead of the retired drawers), `modules/bar/ConceptTopDetails.qml:69` (network detail → `bar.toggleBento("wifi")`)

**Interfaces:**
- Consumes: `ConnWifiList { drawer }`, `ConnBtList { drawer }`, `MixerStreamList { drawer }` (drawer = the panel: `cockpit`, `pwTargetSsid`)
- Produces: header swaps to `‹` back + view title + radio toggle (+ `SCAN` on Wi-Fi); audio view = master slider + mute, `MixerStreamList`, `BentoSinkList`

- [ ] **Step 1:** QA harness: `openBento("wifi")` → `NetworkService.scanUsers` +1 (NetDemand), back to home → −1; `NET` click path opens wifi; volume left click opens audio, right click still mutes; switch home→wifi→home within 100ms ends on home; closed → all users back to the pre-open values. Run → FAIL.
- [ ] **Step 2:** Implement. Slide: one `clip: true` area holding the outgoing and incoming view; incoming `Translate.x` from ±24 → 0 and `opacity` 0 → 1 (`Theme.animMs(170)`, `OutCubic`; forward from the right, back from the left); panel height = max of both during the slide, then the new view's height in one step.
- [ ] **Step 3:** QA → PASS; Wi-Fi with radio off (SCAN disabled, no scan); `qmlformat`.
- [ ] **Step 4:** Commit `feat(bento): wifi, bluetooth and audio views sliding in place`.

### Task 5: Glint, keyboard, retirement

**Files:**
- Modify: `modules/BentoControlCenter.qml` (`GlintPulse`, `Keys`), `modules/DynamicBar.qml` (remove `connOpen`/`mixerOpen` and their loaders), `shell.qml` (`connections()` → `bento("wifi")`, `mixer()` → `bento("audio")`)
- Delete: `modules/ConnectionsDrawer.qml`, `modules/MixerDrawer.qml`

**Interfaces:**
- Consumes: `BentoLogic.keyAction`, `BentoHome.changed`, `GlintPulse.trigger()`
- Produces: panel `GlintPulse { active: panel.visible && bar.prismRimOn }` feeding its chassis `prismGlint`

- [ ] **Step 1:** QA harness: a tile toggle → glint 0→1→0 once, 0 updates after; view switch → one glint; reduced motion (copy's `theme.json`) → 0 glint updates and slides snap; keys `1`..`4`, `w b a`, `Space`, `Esc` (back, then close) do their `keyAction`; `rg "ConnectionsDrawer|MixerDrawer|connOpen|mixerOpen" modules shell.qml` → no hits. Run → FAIL.
- [ ] **Step 2:** Implement; IPC aliases return `"OK"`.
- [ ] **Step 3:** QA → PASS; `qmlformat`/`qmllint` (diff against HEAD for pre-existing warnings); `node tools/bento-check.mjs`, geometry, herdr, deck, launcher-web checks; `tools/build-shaders.sh --check`.
- [ ] **Step 4:** Commit `feat(bento): glint and keyboard; retire connections and mixer drawers`.

### Task 6: Verification and Figma

- [ ] **Step 1:** Full QA pass in a copy: glass bar, solid bar, bezel-fused bar (panel rim/bevel off), bottom bar, idle after close (0 users, 0 updates), line counts vs ceilings.
- [ ] **Step 2:** Add a `toggle "bento" chameleon bento` step to `tools/smoke.sh` (its `connections`/`mixer` steps keep working through the IPC aliases), then ask the user before running it.
- [ ] **Step 3:** Figma: add the Bento home + Wi-Fi view frames and the `bento` module (needs the user to sign in to the Figma MCP). If not available, file a bead.
- [ ] **Step 4:** Close the epic; report.
