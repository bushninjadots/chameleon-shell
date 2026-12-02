# `chameleon-aej`: `ForeverAlkash/rice` Dashboard & Control Centre Reference Analysis

- **Bead:** `chameleon-aej`
- **Branch / Worktree:** `feat/chameleon-aej` at `/home/bender/.config/quickshell/chameleon-aej` (prototype only — zero edits to main tree / `DynamicBar` / `SideRailBar`)
- **Patch:** `/home/bender/.config/quickshell/chameleon-aej/chameleon-aej.patch`
- **Reference Inspected:** `/tmp/opencode/rice/{quickshell/modules/dashboard/Dashboard.qml, HomeTab.qml, HomeWidget.qml, widgets/Card.qml, common/Themes.qml, Ipc.qml, themes/system24.json, themes/midnight.json, themes/README.md, screenshots/dashboard.png, screenshots/home-edit.png}`

---

## 1. Visual & Architectural Notes (`dashboard.png`, `home-edit.png`, QML)
- **`Dashboard.qml` (`278L`):** Full-screen scrim (`0.35`) + downward clip-reveal panel (`1260×760` capped to screen) with an **`86px` 6-tab left rail** (`Home | System | Screen | Network | Audio | Settings`), gliding active tab pill (`Behavior on y`), `Ctrl+Tab`/`Backtab`/`1–6`/arrows navigation, **lazy `visited` page loaders** (`item.active = cur && open` so background pollers stay off until opened), and a **bottom-right diagonal edit ribbon** (`Shape` + rotated `MouseArea` fading in on corner hover or edit mode).
- **`HomeTab.qml` + `HomeWidget.qml` + `Card.qml`:**
  - Pinned full-width hero card at top (avatar, greeting, uptime/status chips, clock, weather) that dims to `"pinned"` during edit mode.
  - **3-column asymmetrical widget board** (`[372, 395, 325]` base widths, `14px` gap) keeping empty columns as drop zones and sharing horizontal surplus evenly across columns.
  - **Fixed + Flex dynamic vertical fill:** Fixed-height cards (`sliders: 174`, `ministats: 106`, `calendar: 280`, `timers: 92`) keep compact sizes while flex cards (`media`, `toggles`, `notes`, `weather`) absorb leftover vertical space proportionally, squeezing safely down to a `56px` floor if crowded.
  - **`HomeWidget.qml`:** One `Loader` per registry key, staggered entrance (`opacity` + `Translate.y: 18 -> 0`, `delay`), edit-mode whole-card drag grip (`scale: 1.04`, `rebind()` after drop), optional TUI **fieldset top-border legend** (`labels: true` cuts the border with a `Theme.surface` label chip), and circular `✕` hide button into a floating bottom **Add-widget pill tray** + `↺` reset.
- **`common/Themes.qml` (`526L`) + `Ipc.qml`:** Rich JSON theme packs (`colors`, `map`, `accents`, `shape: { rounding, border, flat, labels, alpha, glow, blur }`, `metrics: { pageWidth, pageGap, columns, ... }`, CSS `oklch()`/`hsl()`/`var(--token)` color parser, strictly whitelisted `hyprland` keys, live `curl` install by URL + font fetch). Notice `Themes.qml` uses `sh -c` in `listProc`/`hyprSnap`/`hyprApplyNow` and skips contrast guards (`README.md:29`).

---

## 2. Comparison vs Chameleon Bento & `SYS.CFG`

| Feature Area | `ForeverAlkash/rice` | Chameleon `Bento` / `SYS.CFG` | Assessment |
|---|---|---|---|
| **Surface footprint & chrome** | Unified `1260×760` overlay (`86px` 6-tab rail) combining Control Centre, Telemetry, Wi-Fi/Audio, Settings | Split `BentoControlCenter` (`3-bay` popup anchored to trigger/notch) + draggable `SYS.CFG` inspector | Keep split quick-drawer **Bento** for daily speed; rice's 6-tab modal fits a full-screen hub (`Super+D` / Bento expand) cleanly |
| **Column sizing & vertical fill** | `[372, 395, 325]` asymmetrical widths; fixed + flex vertical fill fills 100% board height with zero dead air | Equal/preset bays inside `Flickable`; fixed vertical stacking leaves trailing voids or scrolls early | **Borrow:** flex vertical fill + empty-column drop retention (`DashboardBoardMath.js`) improves Bento immediately |
| **Card customization ergonomics** | Corner diagonal ribbon -> whole-card drag + floating pill `ADD:` tray + drop indicator + TUI fieldset legends | Header `EDIT LAYOUT` chip -> drag handle `::` + keyboard `Alt+Arrows`/`Delete` + `HIDDEN:` chips + `UNDO` | Keep Chameleon's keyboard `Alt+Arrows` + `UNDO` (missing in rice); borrow corner ribbon hover affordability & floating tray polish |
| **Settings & Theme UX** | Clean categorized tabs (`SettingsTab`), slide-down Theme pack picker, JSON theme install by URL | 5 stacked tabs + **`Ctrl+K` fuzzy search** + **10s `AutoRevertToast`** safety net + live sliders/toggles | Chameleon's `Ctrl+K` search & 10s safety revert are much safer; rice's compact JSON Theme Packs (`oklch`/`var(--)` + layout metrics) complement Chameleon presets |
| **Accessibility, security & Contrast** | No screen-reader `Accessible.*` roles, no `sh -c`-free process hygiene, theme packs bypass contrast checks | Full `Accessible.*` tree, zero `sh -c` in UI, `Theme.contrastFloor`, strict `ARCHITECTURE.md` size ceilings | Chameleon is strictly stronger on security, contrast, and a11y; any borrowed ThemePack engine **must** run through `Theme.contrastFloor` and HTTPS-only installer scripts |

---

## 3. Prototype Built in Worktree (`chameleon-aej`)
Created a standalone, non-invasive prototype under `modules/dashboard/` (leaving `DynamicBar.qml`, `SideRailBar.qml`, and `Bento` untouched):
- [`modules/bento/DashboardBoardMath.js`](../../modules/bento/DashboardBoardMath.js) — pure 3-col asymmetrical `[372, 395, 325]` geometry + fixed/flex vertical fill + drag insertion/add/remove/reset math.
- [`services/theme/ThemePack.js`](../../services/theme/ThemePack.js) + [`tools/theme-install.sh`](../../tools/theme-install.sh) — pure `oklch()`/`hsl()`/`var(--)`/`#hex` JSON theme pack parser, Hyprland key whitelist (blocks `exec`/`bind`), HTTPS-only installer script (zero `sh -c` in QML).
- [`modules/dashboard/DashboardSlot.qml`](../../modules/dashboard/DashboardSlot.qml) — per-slot `Loader`, staggered `opacity`+`Translate` entrance (`Theme.reducedMotion`-safe), hover border, TUI top-border legend, whole-card drag + `24px` `✕` button.
- [`modules/dashboard/DashboardBoard.qml`](../../modules/dashboard/DashboardBoard.qml) — pinned hero banner + 3-col fixed/flex board + drop-line indicator + floating `ADD:` tray & 5s hint pill.
- [`modules/dashboard/DashboardPanel.qml`](../../modules/dashboard/DashboardPanel.qml) & [`DashboardOverlay.qml`](../../modules/dashboard/DashboardOverlay.qml) — `1260×760` scrim/reveal host, `86px` 6-tab left rail with gliding indicator & lazy `visited` `Loader`s reusing Chameleon's live `BentoViews` (`wifi`/`audio`) + `TelemetryCard`/`CalendarCard` + corner edit ribbon + live pack installer preview.

---

## 4. Recommended Cherry-Picks for Main Chameleon
1. **Dynamic fixed/flex vertical fill inside `BentoBay.qml`:** Adopt `DashboardBoardMath.js`'s vertical surplus fill so Bento bays feel balanced with zero awkward bottom gaps while keeping Chameleon's `Alt+Arrows` + `UNDO` safety.
2. **Lazy `visited` tab loading inside `RuntimeCustomizer.qml` / future Hub tabs:** Only construct heavy tab bodies once visited and gate pollers on `current && visible`.
3. **Rice Theme Pack importer (`ThemePack.js` + `tools/theme-install.sh`):** Allow importing community `system24`/`midnight`-style JSON theme packs safely (`https://` + Hyprland whitelist + `Theme.contrastFloor` enforcement) alongside Matugen/presets.
4. **Optional `CARD LEGENDS` toggle in Bento:** Fieldset-style lowercase border labels (`showLegend`) pair natively with monochrome/cyber-cockpit hairline aesthetics.
5. **Bottom-right corner edit ribbon + staggered `Card` entrances** (`Theme.animMs` / `reducedMotion`-gated) as an optional polish pass for Bento or a dedicated `Super+D` Dashboard view.
