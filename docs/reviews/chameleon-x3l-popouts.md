# `chameleon-x3l`: Port `quickshell-dots` Bar Popout Open/Close Animation

- **Bead:** `chameleon-x3l`
- **Branch / Worktree:** `feat/chameleon-x3l` at `/home/bender/.config/quickshell/chameleon-x3l`
- **Patch:** `/home/bender/.config/quickshell/chameleon-x3l/chameleon-x3l.patch`
- **Reference Inspected:** `/tmp/opencode/quickshell-dots/.config/quickshell/{modules/bar/Bar.qml, modules/bar/popouts/Popouts.qml, config/Theme.qml, components/DropShade.qml, components/Slider.qml, components/ListSettle.qml, services/OsdGate.qml, services/Sfx.qml}`

---

## 1. Reference Inspection Findings (`quickshell-dots`)
1. **`modules/bar/Bar.qml`:**
   - Tall overlay `PanelWindow` (`implicitHeight: Theme.barHeight + 600`, `exclusiveZone: Theme.barHeight`) with dual-region `mask` covering only `bar` + `popouts.hitbox`, leaving open workspace area click-through.
   - `WlrLayershell.keyboardFocus: popouts.pinned ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None` + `HyprlandFocusGrab { windows: [root]; active: popouts.pinned; onCleared: popouts.close() }` — hover never steals keyboard focus, clicking/pinning enables input + outside-click dismiss.
   - Hover-intent `HoverHandler` + `triggers` map with `within(item, x)` (`±4px` hit buffer), neutral-gap preservation (`stay()` on row spacing between sibling triggers), far-half close (`far()`), and a **140ms `switchDelay`** timer when moving across neighboring triggers.
   - Gliding background hover pill (`pillItem`) driven by `Behavior on x/width` with `Theme.emphasizedDecel`.
2. **`modules/bar/popouts/Popouts.qml`:**
   - Single shared backdrop `Shape` (`CurveRenderer`) behind the bar: `PathRectangle` with **`6px` overlap** under the bar edge + **`14px` concave `PathArc` flares** growing progressively only along the exposed vertical wall (`r = min(14, max(0, exposedSpan - corner))`).
   - Imperative `onOpenChanged` animation setup (`NumberAnimation` on `reveal` `0 -> 1`) so height-based duration `(open ? 240 + 0.45 * height : 230 + 0.4 * height) * speed` and asymmetric easing (`emphasizedDecel` open / `emphasizedAccel` close) always evaluate against the new `open` state.
   - Morphing `drawnCenter`, `width`, and `height` (`Theme.animPanel`, `Theme.emphasized`), jumped immediately (`instant = !open`) on cold open and queued (`queued`) if reopening >40px away while still closing.
   - Page crossfade (`opacity` 300ms `OutCubic` + `Translate.y` `-12 -> 0`), clamped horizontal centering (`flare + 6` margin), passive `PointHandler` inside `panel` for click-to-pin, slider `busy` hold, and longer `closeTimer` (`700ms` media vs `280ms` otherwise).
3. **`config/Theme.qml` & `components/DropShade.qml`:**
   - 8 selectable motion presets (`m3`, `snappy`, `fluid`, `bouncy`, `smooth`, `fade`, `pop`, `zoom`) exposing `speed`, `style`, `decel`, `accel`, `spatial`, `emphasized`, plus `revealOpacity(p)` / `revealScale(p)` for in-place styles.
   - `DropShade.qml` shows free-fall gravity/restitution physics with `FrameAnimation` (useful reference for command-palette/media shade).

---

## 2. Chameleon Adaptation (`chameleon-x3l`)
- **Shared Stage Behind the Bar ([`modules/island/BarPopoutStage.qml`](../../modules/island/BarPopoutStage.qml) + [`BarPopoutPage.qml`](../../modules/island/BarPopoutPage.qml) + [`BarPopoutMath.js`](../../modules/island/BarPopoutMath.js)):**
  - Mounted once inside `DynamicBar` at `z: -1` behind bar chrome for **both top and bottom** bars (bottom bars automatically mirror `revealClip`, `Shape` `PathSvg`, flares, and page `Translate.y` upward).
  - Continuous/notched/bezel bars use `6px` bar overlap + symmetric `14px` concave flares (`panelSvg` draws a single seam-free fill path + open hairline stroke stopping at `barEdge`); narrow floating islands automatically clamp flare radii against `[hostBounds.x1, hostBounds.x2]` and set `effOverlap = 0` so no stray ears protrude into open wallpaper.
  - Exposes `barSurfaceH` and `popoutStageH` on [`DynamicBar.qml`](../../modules/DynamicBar.qml) so `exclusiveZone`, [`BentoControlCenter.qml`](../../modules/BentoControlCenter.qml), [`TacticalIsland.qml`](../../modules/TacticalIsland.qml), and `BarDotVisualizer.qml` keep exact bar height.
  - Preserves existing `Ui.islandPopup` sync (so `Osd.qml` suppresses volume OSD while open) and preserves **side rails (`SideRailBar.qml`) and `CornerDock.qml` untouched** via thin [`*Popup.qml`](../../modules/island/VolumePopup.qml) wrappers around shared `*Body.qml` pages (`TimeBody`, `VolumeBody`, `NetBody`, `PlayerBody`) with lazy `Loader`s gated on `active` for zero idle polling.
- **Hover + Click + Keyboard Harmonization:**
  - Hovering opens unpinned (`WlrKeyboardFocus.None`, no focus steal); clicking a hover-opened trigger or anywhere inside the panel (`PointHandler`) pins it (`pinned = true`, `WlrKeyboardFocus.OnDemand`, `HyprlandFocusGrab` active -> outside click closes); clicking the same trigger again while pinned closes it; toggling from `barKeys` (`Space`/`Return`) opens pinned with `keyboardOpened = true` + `Escape` dismiss.
  - Fixed two real edge cases caught during offscreen testing: `inPanelZone` excludes coordinates behind the bar during `reveal < 1` so neighbor-trigger switches aren't masked, and `IslandPopupHost` switches pages synchronously when `bar.popouts.open` is already true without an unnecessary focus-grab delay.
- **Motion Presets & Busy Hold:**
  - [`services/Theme.qml`](../../services/Theme.qml) adds `motionPresets` (`m3`, `snappy`, `fluid`, `bouncy`, `smooth`, `fade`, `pop`, `zoom`) respecting `Theme.reducedMotion`.
  - [`components/ParametricSlider.qml`](../../components/ParametricSlider.qml), [`BentoMediaSeek.qml`](../../modules/bento/BentoMediaSeek.qml), [`MediaCard.qml`](../../modules/bento/cards/MediaCard.qml), and [`MixerStreamList.qml`](../../modules/mixer/MixerStreamList.qml) expose slider drag/scrub state so holding any volume or seek slider suspends the close timer cleanly.

---

## 3. Coordination Note for `chameleon-3un` (`t4z`)
- `SideRailBar.qml` was not modified.
- `DynamicBar.qml` changes are localized (~35 lines total across imports, `barSurfaceH`/`popoutStageH`, `keyboardFocus`/`HyprlandFocusGrab` preserving `t4z`'s `keyboardShelfOwner` and `screen ? screen.width : 1920`, `normalMask` hitbox, `anySlotAt`, and `BarPopoutStage` + `HoverHandler` mount).

---

## 4. Extra Ideas Worth Adopting from `quickshell-dots`
1. **Gliding Bar Hover/Active Pill (`Bar.qml:258-287`):** A single floating background highlight behind the currently hovered/open module inside `SectionStrip`/`singleBox` gliding with `emphasizedDecel` instead of discrete per-well highlight fade-ins.
2. **Expose 8 Motion Presets in SYS.CFG `HomeTab`/`LookTab`:** Now that `services/Theme.qml` carries `motionPresets` (`m3`, `snappy`, `fluid`, `bouncy`, `smooth`, `fade`, `pop`, `zoom`), adding a compact pill selector in SYS.CFG lets users switch between tactical `snappy`, playful `bouncy`, or zero-slide `fade`/`zoom` live.
3. **`OsdGate` Singleton (`services/OsdGate.qml`):** Centralize OSD suppression flags (`volume`, `mic`, `brightness`) across `BarPopoutStage`, `BentoControlCenter`, and `Launcher`/`TacticalIsland` rather than substring-matching `Ui.islandPopup`.
4. **In-Place `ListModel` Diffing + `ListSettle` (`NetworkPopout.qml`, `ListSettle.qml`):** Diff Wi-Fi/BT rows by SSID/MAC in place inside `ConnWifiList`/`ConnBtList` instead of full `Repeater` model resets during 15s background scans.
5. **Drop-Shade Physics Container (`components/DropShade.qml` + `modules/media/MediaShade.qml`):** Optional gravity/restitution curtain (`FrameAnimation` gated on `visible`) for a full-screen Super+M Now Playing view or notification/launcher shade when `motionStyle === "slide"` / `"m3"`.
6. **Subpixel Workspace Strip Smoothing (`modules/bar/Workspaces.qml:46-47`):** Set `layer.enabled: anim.running; layer.smooth: true` only during workspace scroll transitions so glyphs never shimmer on fractional HiDPI outputs.
7. **Opt-in CC0 UI `Sfx` Service (`services/Sfx.qml`):** Quiet micro-sounds (`popOpen`/`popClose`/`popSwitch`/`slide`/`workspace`) with automatic `sfxMuteMusic` ducking when MPRIS media is playing (off by default for desktop hygiene).
