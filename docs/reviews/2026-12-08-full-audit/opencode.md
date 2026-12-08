# Full audit — opencode (t5q)

**Date:** 2026-12-08 · **Scope:** `modules/customizer/`, `RuntimeCustomizer.qml`, `LiveBarEditor.qml`,
`modules/editor/`, `modules/hub/`, `modules/bento/` + `BentoControlCenter.qml`, `modules/launcher/` + `Launcher.qml`,
`NotificationsDrawer.qml`, `PowerMenu.qml`, `PrivacyPanel.qml`, `UpdatesPanel.qml`, `SetupsPanel.qml`,
`modules/connections/`, `modules/wallpaper/` + `Wallpaper*`, `modules/music/` + `MusicSurface`, `modules/relay/`,
`modules/pet/` + `DeskPet`, `modules/stash/`, `modules/herdr/` + `HerdrDrawer.qml`
**Lens:** UX/UI consistency from code (tokens, copy, popup/keyboard behaviour, states, a11y, motion, duplicated widgets)
**Method:** read-only source review against `DESIGN.md` / `PRODUCT.md` / `ARCHITECTURE.md` + the 2026-12-04/05 audits.
No code, state, service or git changes were made.

**P0: none found in this scope.** The surfaces load and their primary paths are implemented; the problems below are
behavioural/consistency and accessibility gaps, not crashes.

---

### STASH-1  [P1]  Stash drawer takes exclusive keyboard focus but never gives it to an item
- **where:** `modules/stash/StashDrawer.qml:43` (`WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive`),
  `:65` (`Keys.onEscapePressed` on the `ColumnLayout`), opened by `shell.qml:100`
  (`LazyLoader { active: StashService.opened; StashDrawer {} }`). There is no `forceActiveFocus()`, `focus: true`,
  `HyprlandFocusGrab` or click-catching scrim anywhere in the file.
- **what:** the layer window is keyboard-exclusive, but no item owns focus on open and the only Escape handler sits on
  a non-focused container. QML key events go to the window's `activeFocusItem`; an ancestor `Keys` handler does not
  run when no descendant is focused. Clicking a button focuses it (`PanelAction`), so Escape only starts working after
  a mouse click. There is also no outside-click close (unlike Power/Privacy/Setups/Launcher).
- **why it matters:** keyboard users can open Stash and then have every key swallowed by the shell; they must find the
  mouse and click Close. This is the only top-level overlay in the scope without the focus-claim pattern.
- **fix:** give `content` `focus: true`, call `forceActiveFocus()` when the drawer is created/open, and add either a
  `HyprlandFocusGrab` or a full-screen click-to-close layer as the other panels do. **Effort S**

### PRIV-1  [P1]  Privacy panel shows stale sensor state and hides later failures
- **where:** `modules/PrivacyPanel.qml:72` (`onExited: if (code !== 0) root.readError = …`),
  `:75-76` (parse error sets `readError`), `:145` (`visible: root.st === null`), `:151`
  (`model: root.st === null ? [] : root.rows`), `:82` (`runner.onExited` ignores the exit code).
- **what:** the error line is only shown while `st` is still null. After the first successful `state` read, a failed
  refresh (backend gone, timeout, invalid JSON) leaves the previous `st` in place and keeps rendering the old mic/cam
  rows; `readError` is set but invisible. A failed toggle command (`runner`) is never surfaced at all — it only
  triggers another refresh.
- **why it matters:** this panel is the place a user checks whether the mic or camera is live. It can show "MUTED /
  CONNECTED / not in use" from an old sample while the backend is unavailable, which is worse than showing an error.
- **fix:** keep a `stale`/`lastGood` flag and render an amber `[!]` banner (with `HazardBar`) whenever the latest
  attempt failed, including above existing rows; check `runner`'s exit code and keep its stderr for the failure line.
  **Effort S**

---

### PRIV-2  [P2]  Privacy "ON" states use `Theme.signal` instead of `Theme.nominal`
- **where:** `modules/PrivacyPanel.qml:159-160`
  (`stateColor: … !usable ? Theme.muted : modelData.on ? Theme.signal : Theme.muted`).
- **what:** a live microphone/camera/share state is painted with the selection/focus colour. `DESIGN.md` reserves
  `Theme.signal` for focus, selection, the active workspace and slider fill; connected/healthy/ON state belongs to
  `Theme.nominal`.
- **why it matters:** the semantic contract is the shell's main readability rule — signal currently means "this row is
  selected" elsewhere in the same panel (the 2px bar and selected background), so an ON sensor and a selected row are
  the same vermilion. Colour loses its meaning.
- **fix:** use `Theme.nominal` for `on` states (panic stays `Theme.warning`), and keep `Theme.signal` for the row
  selection only. **Effort S**

### CFG-1  [P2]  SYS.CFG help copy renders at 9px, below the functional text floor
- **where:** `modules/customizer/CustomizerCard.qml:106-113` (description `CustomizerLabel` with no `pixelSize`
  override) → `modules/customizer/CustomizerLabel.qml:8` (`font.pixelSize: Theme.sizeSm` = 9).
  The same applies to every card description in the customizer (e.g. `BarMotionCard.qml:24`, `:110`).
- **what:** multi-sentence explanatory copy ("Choose what stays visible, then set what reveals the other sections…")
  is set in the 9px compact-label size. `DESIGN.md:27-33` defines 9px as compact bar labels, drawer rows and badge
  values, and the handoff's theme mapping says functional text stays at `Theme.sizeMd` (11) or larger. The code's
  de-facto body size is `Theme.sizeRead` (10), a token that does not exist in the documented ramp.
- **why it matters:** settings explanations are the only help text in the customizer, and they are the smallest,
  lowest-contrast text in the panel. This is a scanability/legibility regression against the Operate spec.
- **fix:** raise card descriptions to at least `Theme.sizeMd` (and normal weight), then either document `sizeRead` as a
  real step for dense secondary copy or remove it. **Effort S**

### CFG-2  [P2]  Interactive hit targets below the 24×24 rule
- **where:** `modules/customizer/CustomizerChoice.qml:29` (`implicitHeight: 21`), then callers override it smaller:
  `modules/customizer/ModuleListCard.qml:49,55` (17px), `modules/customizer/HyprTab.qml:138-141` (17px),
  `modules/customizer/BarMotionCard.qml:188,236-240` (17px); also `modules/wallpaper/StudioBtn.qml:16` (22px) and
  `modules/relay/RelayLink.qml:16` (`label.implicitHeight + 4`, ≈17px). 33 customizer/editor chips are 17–21px tall.
- **what:** the visible chip is the hit area; its `MouseArea`/`PanelAction` fills that 17–21px rectangle. `DESIGN.md`
  §3 rule 3 requires clickable controls to expand hit areas to at least 24×24 even on a 22–30px bar.
- **why it matters:** dense settings rows are exactly where small chips cluster, so misclicks are common on touch and
  with a trackpad. Keyboard users are unaffected; pointer users are not.
- **fix:** keep the compact 17–21px visual but give every interactive chip a minimum 24px hit area (MouseArea margins
  or a 24px transparent delegate), as `PanelAction` already does elsewhere. **Effort S**

### UPD-1  [P2]  Upgrade can be launched repeatedly; `upgradePending` is not read
- **where:** `modules/UpdatesPanel.qml:111-114` (`IslandButton { text: "Upgrade"; onActivated: UpdatesService.upgrade() }`
  with no `enabled`/`busy` binding); `services/UpdatesService.qml:23` declares `upgradePending`, set at `:45`, cleared
  at `:51`, but no QML reads it (grep over `modules/` finds no use).
- **what:** while an upgrade terminal is open (`upgradePending === true`) the Upgrade button remains enabled and
  launches another `deck-run.sh tui upgrade-system.sh`. The Refresh button only guards `checking`.
- **why it matters:** a double click opens two package-manager terminals racing on the same database, and the panel
  gives no indication that an upgrade is already running.
- **fix:** bind `enabled: !UpdatesService.upgradePending && !UpdatesService.checking`, label it
  `UPGRADING…` while pending, and optionally show the recheck countdown. **Effort S**

### CONN-1  [P2]  Bluetooth rows are unlabelled for screen readers; forget is mouse-only
- **where:** `modules/connections/ConnBtList.qml:96-105` and `:170-177` — both `PanelAction`s omit the `label`
  property, so `PanelAction.qml:9-12` produces `Accessible.name: ""`. The paired row's forget control at `:118-128`
  is a `ConnLabel` text "×" with `Accessible.role/name` and a child `MouseArea`; the text is not focusable and the
  `MouseArea` is not in the tab chain.
- **what:** a screen reader announces an unnamed button for connect/disconnect and pair. Keyboard users can connect
  and pair (the PanelAction is focusable) but cannot reach or trigger "forget".
- **why it matters:** the Bluetooth list is the only way to remove a bad pairing, and it is currently pointer-only;
  the primary actions are unlabelled in assistive tech.
- **fix:** add `label: qsTr("Connect to %1") / qsTr("Disconnect from %1") / qsTr("Pair %1")` to both PanelActions, and
  replace the forget text/MouseArea with a focusable `PanelAction` (or `CustomizerChoice`-style chip) carrying
  `qsTr("Forget %1")`. **Effort S**

### WIFI-1  [P2]  Wi-Fi list traps page scrolling (still open)
- **where:** `modules/connections/ConnWifiList.qml:32-33` caps the list at 184px and `:54-60` gives it its own
  `Flickable`; the list is embedded in the Bento drill `Flickable` (`modules/bento/BentoBay.qml:157` / `drillFlick`)
  and in the island NET body's scroll.
- **what:** when the pointer is over the Wi-Fi list, the wheel scrolls the 184px inner list, not the surrounding
  panel, so the VPN list and the Bluetooth section below can feel unreachable unless the pointer is moved outside the
  list.
- **why it matters:** this was reported in the previous round and is still present; it makes the network panels feel
  stuck exactly where the user is looking.
- **fix:** let the list grow to its content and remove the inner Flickable (the parent already scrolls), or gate the
  inner wheel to when its content overflows and forward the rest to the parent. The Bluetooth list was already fixed
  this way; Wi-Fi should match it. **Effort S**

### TELEM-1  [P2]  Telemetry fault line can never show a network error (still open)
- **where:** `modules/bento/cards/TelemetryCard.qml:28-34` — `BentoLogic.faultLine({ connected: …,
  lastError: "", … })`.
- **what:** `faultLine` (`modules/bento/BentoLogic.js:24-30`) shows `s.lastError` before the connected/thermal/battery
  checks, but this caller always passes an empty string. Any `NetworkService`/backend error is therefore invisible in
  the telemetry card even though the card is the "fault" surface.
- **why it matters:** a degraded network state reads as healthy while the fault line stays empty; the card's whole
  purpose is the one-line fault.
- **fix:** pass `NetworkService.lastError` (or the relevant service error) and add a fallback for `reachable === false`.
  **Effort S**

### UX-1  [P2]  Label, button and compact-menu primitives have drifted apart (systemic)
- **where:** ten label components with the same job — `BentoLabel`, `ConnLabel`, `LauncherLabel`, `EditorLabel`,
  `CustomizerLabel`, `HerdrLabel`, `MixerLabel`, `NotifLabel`, `BarLabel` (+ `HubText`) — plus five inline
  `component Label: Text` in `PowerMenu.qml:98`, `PrivacyPanel.qml:86`, `SetupsPanel.qml:54`,
  `CaptureToast.qml:51`, `ReactorArtistPage.qml:47`. Seven button primitives: `IslandButton` (24px),
  `HubButton` (30px), `MusicButton`, `BentoMediaButton` (28/34px), `StudioBtn` (22px), `RelayLink` (≈17px),
  `components/PanelAction` (bare).
- **what:** defaults already differ in size, weight, letter-spacing, height, focus ring and accessible role. The three
  keyboard-first menus (Power/Privacy/Setups) additionally repeat the same `HudFrame + keyBox + footer + row
  Rectangle + MouseArea + Accessible` structure with separate copies.
- **why it matters:** every new surface re-invents the same three widgets, so the compact scale and focus/hit rules
  drift (see CFG-2), and fixes have to be applied 5–10 times. The differences are visible: `ConnLabel` and
  `LauncherLabel` are 9px bold with 0.4/0.5 tracking, `CustomizerLabel`/`EditorLabel` use 0.8, `HubText` defaults to
  12px.
- **fix:** extract `ChamLabel` (size/weight/tracking props), `ChamButton` (one 24px-min hit area, one focus ring,
  role/name fields) and a `SoloMenu`/`MenuRow` used by Power, Privacy, Setups and Stash. Keep the module-specific
  styling as properties. **Effort M**

---

### LAUNCH-1  [P3]  Lens preview has no image error state (still open)
- **where:** `modules/launcher/LauncherLensPreview.qml:31-40` — the `Image` has `asynchronous`, `cache: false`,
  `sourceSize`, but no `onStatusChanged`/`status === Image.Error` branch.
- **what:** if the captured PNG fails to decode or disappears, the 132×78 frame stays as an empty dark box with a
  click target, while the surrounding text may still say "SCANNING…"/counts.
- **why it matters:** the preview is the confirmation that Lens captured the right region; a blank frame is
  indistinguishable from a slow read.
- **fix:** add an error branch with a `[!]` line/label icon and disable the click. **Effort S**

### WALL-1  [P3]  Remote wallpaper thumbnails fail silently (still open)
- **where:** `modules/wallpaper/WallpaperCarouselCard.qml:33-45` — `onStatusChanged` only handles local entries
  (`if (status === Image.Error && !root.remote && !root.thumbMissing) …`). `InkplateStrip.qml:105` only retries the
  direct URL, and only if one exists.
- **what:** a failed Wallhaven thumbnail leaves a blank card with no "unavailable" state or retry.
- **why it matters:** the carousel is a visual picker; a blank card looks like an empty slot rather than a failed
  image.
- **fix:** for remote entries show a muted `image` icon + `THUMBNAIL UNAVAILABLE` (or retry once against `directUrl`)
  and keep the card clickable only if the direct URL exists. **Effort S**

### HERDR-1  [P3]  Detail-card hover selection is never released (still open; verify intent)
- **where:** `modules/herdr/HerdrDetailCard.qml:131` — `onHoveredChanged: if (hovered) { card.hoveredAgentAddr =
  line.modelData.address; HerdrService.requestTail(...) }` with no `else` branch; `:44-46` keeps a 2s tail timer while
  `activeAddr !== ""`.
- **what:** after the pointer leaves the last hovered agent, `hoveredAgentAddr` stays set, so `activeAgent` stays that
  agent (not the workspace's top agent) and the 2s tail poll continues for the same address.
- **why it matters:** the side card can keep showing one agent's screen after the pointer moved away, and the tail
  process stays alive for a card that is no longer being inspected. This contradicts "costs nothing when unseen".
- **fix:** clear `hoveredAgentAddr` on un-hover (restoring `workspace.top`), or explicitly make the last hover a
  pinned selection with a visible pin/close affordance. Decide the intent, then bind the timer to it. **Effort S**

### LAUNCH-2  [P3]  Clipboard delete via the × loses keyboard focus (still open)
- **where:** `modules/launcher/LauncherWindow.qml:337` (`PanelAction … onActivated: deleteClipAt(rowItem.index)`),
  `components/PanelAction.qml:19-22` (focuses itself on click), `modules/Launcher.qml:214-229` (delete removes the
  row; no focus restore).
- **what:** the `×` PanelAction takes focus when clicked, then its delegate is removed. Nothing returns focus to the
  search field, so the next keystroke goes nowhere. The keyboard Delete path (`LauncherWindow.qml:106-110`) is fine
  because focus stays in the field.
- **why it matters:** deleting several clips with the pointer breaks the typing flow the launcher is built around.
- **fix:** after `deleteClipAt`, call `win.searchField.forceActiveFocus()` (or let the row deletion keep the field as
  the focus owner by not focusing the transient PanelAction). **Effort S**

### ARCH-1  [P3]  Module file-size ceilings exceeded
- **where:** `modules/Launcher.qml` **483** lines, `modules/launcher/LauncherWindow.qml` **354**,
  `modules/BentoControlCenter.qml` **354**; `ARCHITECTURE.md` §2 caps `modules/` at 350 lines (the 720-line
  multi-layer exemption is explicitly for `DynamicBar.qml` only).
- **what:** three files exceed the ceiling; Launcher.qml is 38% over and mixes controller state, IPC-facing model,
  process runners and two launcher component loaders.
- **why it matters:** the controller is the hardest file to review for focus/query races, and it is already the place
  where past resets broke.
- **fix:** move search/model helpers into `modules/launcher/LauncherModel.js` (or a `Launcher` service), and split the
  two `Component { … }` blocks into their own QML files; in Bento, move the morph/unroll geometry into a
  `BentoMorph` item. **Effort M**

### COPY-1  [P3]  Three label vocabularies for the same setting
- **where:** `modules/editor/NotchToolbar.qml:146` `"FLOAT FRAME"` vs `modules/customizer/FrameModeCard.qml:20`
  `"FLOATING"` (same `bezel.frameModes.<bar>` write); `modules/customizer/ModuleOptions.qml:76`
  `{ v: "pins", t: "GRID" }` vs `:83` `{ v: "pins", t: "PINS" }` (same value word means two different things);
  `modules/customizer/BarDecalsTab.qml:197` `"Top visible"` vs `modules/customizer/HomeTab.qml:83` `"Top bar"` (same
  `bars.top.enabled` key).
- **what:** the same state is named differently on adjacent surfaces, and "pins" is overloaded between the overview
  layout and the notch workspace style. The audit's earlier label-drift finding is partly fixed (ModuleListCard rows
  now use full words) but these three remain.
- **why it matters:** settings search and copy become ambiguous; "GRID" and "PINS" sit in the same card with the same
  stored value.
- **fix:** make `FLOATING` the one word, rename the overview option to `CARD GRID` / `OVERVIEW GRID` (or change the
  notch style to `WORKSPACE PILLS`), and use `TOP BAR` everywhere for `bars.top.enabled`. **Effort S**

### BENTO-1  [P3]  Seam double-bevel threshold still uses the bar height, not the chassis body (still open)
- **where:** `modules/bento/BentoSeam.qml:46` — `readonly property real bevel: … ((pop.bar.barH || 34) < 32 ? 1.5 :
  3.5) : 0`.
- **what:** the bevel lift is chosen from `pop.bar.barH`, but a fused bar's drawn body is the chassis (bezel) height,
  which differs from `barH`. The seam can be offset by 1.5–3.5px against the bar it is supposed to meet.
- **why it matters:** a 1px-class visual contract; the Bento slab and the bar outline can appear misaligned on fused
  bars, which reads as a rendering bug.
- **fix:** use the same body height the bar renderer uses (`pop.bar.barSurfaceH` or the bezel/chassis body), falling
  back to `barH`. **Effort S**

---

## Systemic patterns

1. **Primitive drift.** Ten label components, seven button types and three copies of the same keyboard menu. The
   same visual job has different defaults and different a11y behaviour depending on which module you are in.
2. **First-load errors are handled; refresh and command failures are not.** Privacy is the clearest case, but the
   pattern (a Process updates error text that only one branch renders) repeats across service-backed panels.
3. **Hit targets are designed at 17–22px even though the spec says 24.** Customizer chips, editor chips, StudioBtn
   and RelayLink all shrink the clickable rectangle with the visual.
4. **Top-level overlays do not share a keyboard contract.** Power, Privacy, Setups, Updates, Launcher, Hub, Herdr and
   Wallpaper claim focus (some also grab outside clicks); Stash does not.
5. **Semantic colour is mostly disciplined, but "active/healthy" still slips to `Theme.signal`** in Privacy (and the
   relay focus-lock line is at least arguable). Nominal exists for exactly this.
6. **Duplicate rows for the same concept** (Wi-Fi row, BT row, VPN row, sink row, notification event row): each
   hand-rolls height, state ink, label and PanelAction label.
7. **Image/remote failures are still the least-handled state.** Lens, Wallhaven thumbnails and Studio thumbnails fall
   back to an empty frame rather than an explicit failure.

## Top 10 upgrades

1. **Shared `ChamLabel` + `ChamButton` + `SoloMenu` primitives** with one 24px hit area, one focus ring and one
   accessible role/name contract. (UX-1, CFG-2)
2. **Make `CustomizerChoice` a 24px hit target while keeping the 17–21px visual**, and stop callers shrinking it
   further. (CFG-2)
3. **Give Stash the same focus contract as the other panels**: `focus: true` + `forceActiveFocus()` on open,
   `HyprlandFocusGrab` or a click-to-close scrim. (STASH-1)
4. **Make Privacy's status auditable:** a visible `[!]` banner on any failed refresh/toggle, keep the last-known rows
   labelled as stale, and use `Theme.nominal` for ON. (PRIV-1, PRIV-2)
5. **Single-flight the upgrade** with `upgradePending` and a visible `UPGRADING…` state. (UPD-1)
6. **Label the Bluetooth connect/pair actions and make Forget a focusable button.** (CONN-1)
7. **Remove the Wi-Fi inner scroll trap** (or forward wheel events), matching the Bluetooth list fix. (WIFI-1)
8. **Pass the real network error into the telemetry fault line.** (TELEM-1)
9. **Raise SYS.CFG help copy to `Theme.sizeMd`, and reconcile `Theme.sizeRead` with `DESIGN.md`.** (CFG-1)
10. **Make the last hover in Herdr a deliberate pin or release it**, and restore launcher focus after × delete.
    (HERDR-1, LAUNCH-2)

---

## Cross-check of claude.md

Read-only verification of V-4, V-5, V-7, V-8 and V-10 against the current tree.

### V-4 — Launcher/clipboard take typed text the moment they map
**Partly confirmed; the proposed universal fix is refuted for the launcher.**
- Mechanism is real: `LauncherWindow.qml:26` / `InkformLauncherWindow.qml:23` set
  `WlrKeyboardFocus.Exclusive`, and `Launcher.qml:374,479` force focus on open. The `openedAt` 250 ms guard
  (`LauncherWindow.qml:28-35`) only stops a grab-clear from closing the window; it does not delay key delivery.
- But a launcher exists to receive the first keystroke: a shared V-1 grace period would swallow the first
  character of intentional typing. Root cause is not "no grace" but the inability to distinguish a deliberate
  hotkey open from an IPC open. Better fix: pass the open source through `Ui.launcherOpen` and suppress typeahead
  only for IPC/manual opens, or accept immediate typing for search surfaces.

### V-5 — Four panel-title styles
**Confirmed in substance; two examples are wrong.**
- Confirmed: `HubTop.qml:18-23` is huge display face (`fontDisplay`, `sizeXl*2/2.6`); `WindowSwitcher.qml:95`
  and `UpdatesPanel.qml:52` are 12 px bold; `SettingsPanel.qml:135` (`:: SYS.CFG`) and
  `modules/overview/canvas/CanvasSearchBar.qml:22` are mono eyebrows.
- Wrong example: `NotifHistory.qml:36` is also a mono eyebrow through `HudFrame`
  (`components/HudFrame.qml:126-131`, 8 px), not "huge display sans NOTIFICATIONS". Wrong category:
  `PowerMenu.qml:128`, `SetupsPanel.qml:80` and `StashDrawer.qml:47` do have `tagText` eyebrows
  ("SYS.POWER // CONTROL", "SYS.SETUPS // LAUNCH", "STASH // BOX"); they have no display title, not no title.
- Root cause: every window draws its own header. Better fix stands: one `PanelHeader` (eyebrow + title + close)
  using the DESIGN scale.

### V-7 — Close affordances differ everywhere
**Confirmed.**
- Boxed ✕: `NotifHistory.qml:90-101`. Bare ✕: `HubTop.qml:50-55` (HubButton icon close) and
  `InkplateStage.qml:264` (`PillChip "✕"`). Text button: `StashDrawer.qml:115` ("Close"). Hint only:
  `LauncherWindow.qml:51-53` (`… · ESC`). No close control: `PowerMenu.qml:132` and `SetupsPanel.qml:83`
  only print ESC in the footer; `UpdatesPanel.qml` and `WindowSwitcher.qml` have neither a close control nor
  a footer (both rely on click-outside/Esc).
- Root cause: no shared header/hint bar. Better fix: the V-5 header carries the close; one shared hint footer
  gives every overlay the same Esc/close line.

### V-8 — Truncated labels
**Partly confirmed: three truncations are real, one is not a truncation.**
- Edit dock: confirmed. `LiveBarEditor.qml:156-164` now uses "FLOATING / FLUSH EDGE / CENTER NOTCH" in a
  fixed 560 px row that also holds SPLIT ALL / MERGE ALL / + NOTCH / SYS.CFG; `EditorChip` inherits
  `CustomizerChoice`'s `elide: Text.ElideRight` (`CustomizerChoice.qml:38`), so the longer chips elide.
  Root cause: full words plus one fixed row. Better fix: two rows or a wrapping `Flow`, keeping the full words
  and the hint tooltips.
- SYS.CFG subtitle: confirmed. `SettingsPanel.qml:136-144` appends `· N CHANGED` and elides the whole line.
  Better fix: move the changed count to its own badge so the shape/placement text never truncates.
- Wallpaper meta: refuted as written. `InkplateInspector.qml:83-84` already separates `PRINT n / m` and
  `dimensionsText` into two cells with `RowLayout.spacing: 6`, and `InkplateCanvas.qml:20` inserts `" × "`.
  The literal "34931696 × 1131" run-together is not reproducible from code; the real issue is that the
  dimensions have no unit or label. Better fix: `PRINT 1094 / 3493 · 1696 × 1131 PX`.
- Stash "Drop to Cham": refuted. `StashDrawer.qml:113` is the complete string and `IslandButton` sizes to its
  label. It is unclear copy (Cham is the pet), not truncation. Better fix: "Feed Cham" or "Drop files to Cham".

### V-10 — Empty / loading states that say the wrong thing
**Partly confirmed; the notifications part is refuted.**
- Notifications: refuted. `NotifHistory.qml:109-130` already shows a dedicated DND bar
  ("DO NOT DISTURB // POPUPS SUPPRESSED") and `:55-59` has the DND toggle; the empty line is
  "NO NOTIFICATIONS // ALL CLEAR" (`:145`), not "No notifications yet". The hub's copy is also correct:
  `HubEvents.qml:39` says "Focus is on — nothing new" under DND.
- Updates: partly confirmed. `UpdatesPanel.qml:55` prints `Repo %1   AUR %2` unconditionally while checking
  (`:65`), so "Repo 0 · AUR 0" can appear during a check. But Refresh is already disabled
  (`:108 enabled: !checking`); only Upgrade lacks the guard (`:111-114`), which is the same defect as UPD-1.
  Root cause: the summary row is not gated on `checked`, and Upgrade ignores `upgradePending`.
  Better fix: render `—` until `checked`, and gate both buttons on `!checking && !upgradePending`.
- Window switcher: confirmed, with the measured value corrected. `WindowSwitcher.qml:67-70` sets
  `HudFrame.height: Math.min(410, win.height - 24)` regardless of `windows.length`, so two rows still get the
  full 410 px frame (the screenshot's 300 is the same defect under a smaller screen cap). Root cause: height is
  a constant cap, not content-derived. Better fix:
  `height: Math.min(410, win.height - 24, content.implicitHeight + frame.padding * 2)`.

---

## Missed-scope addendum

Scope: `modules/daybreak/`, `modules/notif/`, `modules/dashboard/`, `modules/deck/`.
Lens: the same UX/UI consistency pass, including the V-5/V-7/V-10 notes for the live Faultline notification rail.

**V-note correction:** the live drawer on the running Faultline shell is `modules/daybreak/DaybreakInboxContent.qml`
(hosted by `modules/PenSurfaces.qml:60-63` under `Ui.notificationsOpen`). `modules/notif/NotifHistory.qml` is the
non-Faultline drawer and gates itself off for that skin (`NotifHistory.qml:9-11`). The three V findings therefore
land on Daybreak, not NotifHistory:
- **V-5 confirmed for Daybreak:** `DaybreakInboxContent.qml:61-75` is the real huge display title
  (`fontDisplay`, `Theme.sizeXl * 3.5` ≈ 63px, `HorizontalFit`). NotifHistory's title is only an 8px mono
  eyebrow, so the earlier cross-check's example attribution was wrong.
- **V-7 confirmed for Daybreak:** its close is a square `DaybreakButton` icon with no persistent box
  (`:76-88`), another bare-✕ variant alongside Hub/Wallpaper.
- **V-10 confirmed for Daybreak:** the empty state says "No notifications yet" (`:164`) and no file under
  `modules/daybreak/` reads `NotificationService.dnd` at all, so the drawer cannot explain DND-held notifications.

### DAY-1  [P2]  Daybreak inbox has no DND state and its empty copy ignores it
- **where:** `modules/daybreak/DaybreakInboxContent.qml:162-168` (`text: root.filter === "unread" ?
  "No unread notifications" : "No notifications yet"`). Grep over `modules/daybreak/` finds no `dnd`/`DND`
  reference; there is no notice bar and no DND toggle in the rail.
- **what:** under Do Not Disturb the drawer looks identical to "nothing has happened"; there is no way to see or
  change DND from the live notifications surface (NotifHistory, the other drawer, already has both —
  `NotifHistory.qml:55-59` toggle and `:109-130` bar).
- **why it matters:** this is precisely V-10. A user opening notifications while DND is on is told "No notifications
  yet" instead of "popups are held by Focus/DND", and cannot lift DND without leaving the drawer.
- **fix:** add the DND notice + toggle to the Daybreak tools row (reusing the NotifHistory copy and
  `NotificationService.setDnd`), and branch the empty text: "No notifications — Focus is on" when DND. **Effort S**

### DAY-2  [P3]  Daybreak header is a one-off (huge display title + bare icon close)
- **where:** `modules/daybreak/DaybreakInboxContent.qml:61-75` (title) and `:76-88` (square icon close).
- **what:** it confirms V-5/V-7 in the strongest form: a 63px `fontDisplay` title with no eyebrow, and a close that
  is an unboxed icon-only `DaybreakButton`, unlike the boxed ✕ in NotifHistory or the text "Close" in Stash.
- **why it matters:** the rail is the main notification surface on the Faultline skin, so the inconsistency is the
  one users see daily; the title also has no shared scale/role with the Hub or SYS.CFG.
- **fix:** move the title/close into the shared `PanelHeader` proposed in V-5, with the display title as a variant;
  the close keeps the 34px target and gets a consistent box/role. **Effort S**

### DAY-3  [P3]  Daybreak filter chips are buttons, not selected tabs
- **where:** `modules/daybreak/DaybreakInboxContent.qml:97-120` — the Row is `Accessible.PageTabList`, but each chip
  is a `DaybreakButton` whose public role is `Accessible.Button` (`DaybreakButton.qml:45`), and selection is only
  encoded in the string `", selected"` appended to `accessibleName` (`:117`); no `Accessible.selected` is set.
- **what:** assistive tech hears "Show all, selected, button" rather than a tab with a selected state, and the
  PageTabList has no per-tab roles.
- **why it matters:** filter state is visual (vermilion fill); screen-reader users get a verbal workaround instead
  of the semantic state.
- **fix:** add a `tab`/`selected` mode to `DaybreakButton` (or set `Accessible.role: PageTab` and
  `Accessible.selected: active` on the chip) and keep the visible fill. **Effort S**

### DAY-4  [P3]  Notification history lists cannot be scrolled or walked by keyboard
- **where:** `modules/daybreak/DaybreakInboxContent.qml:137-153` — the `ListView` has no `activeFocusOnTab` and no
  `Keys` handlers; `modules/notif/NotifHistory.qml:153-161` — the `Flickable` likewise. The only focusable items
  inside Daybreak entries are the mark-read `DaybreakButton`s (`DaybreakEntry.qml:103-115`).
- **what:** keyboard focus can reach All/Unread, Mark all read, Clear all and each row's mark-read, but arrow/Page
  keys do not move through the history; long lists can only be scrolled with the pointer.
- **why it matters:** PRODUCT.md requires full keyboard operation for drawers. Tabbing every mark-read button is not
  navigation, and a read notification offers no focus stop at all.
- **fix:** make the list `activeFocusOnTab: true` and handle Up/Down/PageUp/PageDown, or use a roving row focus with
  Enter to open / Space to mark read; give the Flickable the same keyboard scroll. **Effort S**

### NOTIF-1  [P3]  Two notification drawers with different features
- **where:** `modules/NotificationsDrawer.qml:43` mounts `modules/notif/NotifHistory.qml` for every skin except
  Faultline (`NotifHistory.qml:9-11`), while `modules/PenSurfaces.qml:60-63` mounts
  `modules/daybreak/DaybreakInbox.qml` for Faultline. NotifHistory has DND toggle + notice + journal grouping;
  Daybreak has All/Unread + Mark all read but no DND.
- **what:** the same `Ui.notificationsOpen` opens one of two independently built drawers with different controls and
  copy. A feature added to one (DND here) is absent from the other.
- **why it matters:** behaviour changes with the bar skin, and every fix must be duplicated; the Daybreak gap in
  DAY-1 is a direct result.
- **fix:** make one drawer with skin-specific styling, or extract the shared state/empty/DND logic into a common
  item both surfaces host. **Effort M**

### DASH-1  [P3]  `modules/dashboard/` is an unmounted prototype (a third overview)
- **where:** `modules/dashboard/DashboardOverlay.qml` (55), `DashboardPanel.qml` (260), `DashboardBoard.qml` (198),
  `DashboardSlot.qml` (185) — 698 lines. A repo-wide QML grep finds no reference to `DashboardOverlay`/`DashboardPanel`
  outside the folder; `shell.qml` and `modules/PenSurfaces.qml` do not instantiate it. The file itself says
  "chameleon-aej prototype" (`DashboardOverlay.qml:7`).
- **what:** a second 1260×760 six-tab dashboard reusing the Bento cards, with no route to open it; the shell already
  has Bento and WorkspaceOverview, so code now contains three overview/dashboard concepts (V-11).
- **why it matters:** it cannot be used, it doubles the maintenance of the card layouts, and it makes the product
  surface map ambiguous for future work.
- **fix:** mount it behind an explicit setting/preset and document it, or delete the folder; do not leave a third
  unreachable dashboard. **Effort M**

### DECK-1  [P3]  Blank blade when a query has no matches
- **where:** `modules/deck/DeckList.qml` has no zero-row branch; `services/deck/DeckRank.js:54-69` returns `[]` when
  tokens match nothing; `modules/deck/CommandDeck.qml` hides the inspector when `current === null`.
- **what:** typing a query with no hits leaves the 260px blade empty below the prompt: no "no matches", no clear
  affordance, and no indication whether the deck is scanning.
- **why it matters:** the user cannot tell an empty result set from a failed scan, and the only recovery is knowing
  to press Esc.
- **fix:** when `query !== "" && rows.length === 0`, show a muted "NO MATCHING KEYS / TOOLS" row plus
  "ESC CLEARS THE FILTER"; distinguish `DeckService.scanning` with its own line. **Effort S**

### DECK-2  [P3]  Deck tabs and utility disclosures are 18–20px hit targets
- **where:** `modules/deck/DeckSearch.qml:22` (`height: 18` tab items), `modules/deck/DeckBlade.qml:47`
  (`height: 20` disclosure rows); both are filled by `MouseArea`/`PanelAction`.
- **what:** the clickable rectangle equals the small visual; this extends CFG-2's sub-24px hit-target finding to the
  deck.
- **why it matters:** the deck is a keyboard-first surface but is also pointer-driven for tab and cartridge
  disclosure; 18px rows are easy to miss.
- **fix:** keep the 18/20px visuals but expand the hit area to at least 24px (transparent margins on the
  MouseArea/PanelAction). **Effort S**

### DECK-3  [P3]  Three more copies of the label primitive
- **where:** `modules/deck/DeckList.qml:20-24`, `modules/deck/DeckSearch.qml:18-22` and
  `modules/deck/DeckInspector.qml:26-30` each define `component Mono: Text` with `Theme.sizeSm`, bold and a
  0.4–0.6 letter-spacing.
- **what:** the deck adds three more inline label styles to the ten label components and five inline `Label`s
  already counted in UX-1, all within ~450 lines of deck UI.
- **why it matters:** the same primitive drift keeps multiplying; the deck's labels currently differ in tracking
  from the Bento/Conn/Launcher families.
- **fix:** fold these into the shared `ChamLabel` from UX-1 and keep a `mono`/`size`/`tracking` property. **Effort S**
