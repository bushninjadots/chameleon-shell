# Ryoku — visual system + settings/configuration UX

Scope: Ryoku-dev/ryoku (Arch-based desktop; Quickshell QML shell + Go daemon), design & settings review.
Clone: `/tmp/opencode/ryoku` at commit `0bf1174` ("Merge pull request #884 from Ryoku-dev/release/1.1.0", 2026-11-17).
Paths below are repo-relative (`ryoku/...`); locally they live under `/tmp/opencode/ryoku/ryoku/...`.
Not in the clone (fetched from `raw.githubusercontent.com/Ryoku-dev/ryoku/main/...`): `docs/ui-ux.md`, `docs/barstyles.md`, `docs/stage.md`, `docs/theming.md`, and the public site `https://ryoku.dev`.
No rendered screenshots exist in the clone (only `ryoku/hub/quickshell/art/*` art assets), so the visual read below is **code + design doc**, not pixels. Flagged where that matters.

---

## A. Visual design system

### A0. Takeaway
Ryoku runs a **two-layer design system**: a tiny, strict "paper-and-ink" token core (`ryoku/ui/Singletons/Tokens.qml`, ~360 lines, colour/type/space/geometry/motion, 6px radius, hairline borders, inversion-as-emphasis) that every Ryoku-owned app and the Hub share, and **style-owned geometry/colour** for bar styles and the vendored Shima/iNiR family, which are allowed to own their whole look by contract. Coherence is enforced by tokens, type, and copy rules for Ryoku surfaces, and by explicit contracts (Scene.qml, style `Theme.qml`) for the rest.

### A1. Colour / tokens / theming
- **One token file** for all Ryoku-owned apps: `ryoku/ui/Singletons/Tokens.qml`. Header states "The one place Ryoku's look is defined… nothing hardcodes a hex, a size or a duration" (`Tokens.qml:7-9`).
- Colour is **not constants but a resolution chain**: `role(key, base)` = named scheme (`shell.json themePalette`) → live wallpaper Material roles (`~/.cache/ryoku/colors.json`) while "Match wallpaper" is on → compiled signature default (`Tokens.qml:38-47`, comment `:10-16`).
- Three watched files feed it: `~/.config/ryoku/theme.json` (`followWallpaper`), `~/.config/ryoku/shell.json` (`themePalette`, motion, display/UI scale, bar/widget visibility, font), `~/.cache/ryoku/colors.json` (daemon-published Material roles) (`Tokens.qml:330-362`, readers `:252-328`).
- Signature defaults: paper `#000000`, paperLift `#0a0a0a`, ink `#cdc4ba`, inkDim `#b0a9a0` (`Tokens.qml:50-53`); ink tiers are `onSurfaceVariant` at 0.88 / 0.68 opacity, explicitly to stay ≥4.5:1 (`:69-75`); hairlines/tints are ink-derived (26 / 13 / 42 %, tints 5/10/16 %) (`:91-96`); accent `sun` = Material `primary`, `alert` fixed `#e2342a` (`:100-102`).
- **Wallpaper-derived theming is the default**: `matchWallpaper: true`, and a new palette is cross-faded role-by-role (`blend`, `wallPrev`, `NumberAnimation` on `blend`) — every bound role re-evaluates per frame, skipped under reduced motion (`Tokens.qml:224-271`).
- **Light-mode switch** computed from paper luminance (`Tokens.light`, `:59-63`) so emboss/vignette decorations can flip their scrim.
- Named themes: daemon owns 30-role palettes and writes `themePalette`; the Hub's picker projection is `ryoku/hub/quickshell/schema/ThemeCatalog.js` (comment `:3-15`).
- Docs codify it: "Pure-black paper, warm bone ink… four contrast-solved tiers… nothing sits below 4.5:1", "**Emphasis is inversion, not colour**", "the accent lives on the frame, not the content", `Theme.brand #e2342a` never themes (`docs/ui-ux.md`, "Design language").
- **Deliberate exception**: QS Bar wears the wallpaper's seven colour slots (`color01..07`) and is "the one place the desktop does" wear colour (`docs/barstyles.md`, "Resource cost" + "QS Bar").
- Style families carry their own colour engines: Shima/iNiR's `Appearance.qml` has `globalStyle` dialects `material | inir | aurora | angel | regalia | zzz | cookie | editorial` and per-dialect hover/active/text resolution (`ryoku/shell/quickshell/inir/modules/common/Appearance.qml:59-81`, `:192-263`, `:429-601`). Under Ryoku's frontend this is *gated*: `IrisOptions.ryokuGatedPaths` withholds Material/glass/tint keys and all `iris.appearance.tune.*` when `IrisStyle.ryokuFrontend` is true (`inir/modules/iris/settings/IrisOptions.qml:145-159`).

### A2. Typography
- Four families, one role each: `display` Fraunces, `ui` Space Grotesk, `mono` SpaceMono Nerd Font, `jp` Noto Sans CJK JP JP (`Tokens.qml:105-108`); `ui`/`mono` are overridable from `shell.json fontFamily` (`:303-315`).
- Eight-step size ramp by **role**, not free numbers: fTitle 32, fHero 34, fValue 26, fRow 15, fBody 14, fSmall 13, fMicro 11, fTiny 9 (`Tokens.qml:116-123`). Tracking tokens 1.4 / 2.2 for tracked labels (`:125-126`).
- Rules: mono only for "what is literally valid in a config file" (keys, ranges, defaults, paths), never the UI face (`docs/ui-ux.md`, "Type"). Gerund titles use `display` (Fraunces) — e.g. page titles `SchemaPage.qml:124-129`, rail masthead `Hub.qml:1135-1146`.
- Sizes are scaled per monitor via `Tokens.uiScale` / `uiScaleFor(name)` folded into `px()` (`Tokens.qml:159-188`); the Hub binds the whole UI scale from the Displays page (`hub/quickshell/shell.qml:37-44`).
- Shima/iNiR has its own type scale (`IrisStyle.typeLabel/typeMeta/typeTitleLarge`) and uses Material Symbols glyphs as text (`IrisSetting.qml:100-108`, `IrisSquircle.qml:33-40`).

### A3. Shape, strokes, elevation, blur
- **A hair of rounding**: `Tokens.radius = 6`, `border = 1px` (`Tokens.qml:138-139`); docs: cards/rows/inputs/chips/menus take it, true circles only for status dots/knobs (`docs/ui-ux.md`, "Geometry"). Control heights: row 48, cell 104, ctl 26, rail 268 (`Tokens.qml:140-150`).
- **Depth is a hairline, not a shadow**: Hub/panels are flat with `Tokens.line`; overlays separate with `paperLift` + `lineStrong` border (`docs/ui-ux.md`; `Hub.qml:1874-1880` search card, `:1978-1986` diff card; `SettingCard.qml:28-34`).
- Popovers in the Hub animate position/opacity only; no elevation shadow anywhere in app chrome (`docs/ui-ux.md`: "No shadows in app surfaces").
- **Blur/glass belongs to shell surfaces**: Shima computes `compositorBlurActive` from capability + performance settings, and falls back to painting glass from the wallpaper (`Appearance.qml:96-158`); stage editor blurs/dims the live desktop behind a lifted card (`docs/stage.md`, "The Stage Editor").
- **Shape families diverge by owner**: Hub/apps 6px; Sky-style Kairos island uses large radii (hover 40, music 40 / peek 28, cover 16, `IslandMetrics.js:9-50`); Shima uses squircle icon tiles with `IrisStyle.iconRadius(width)` and gradient plates (`IrisSquircle.qml:15-32`); Stage widget configs use Material shapes incl. `Appearance.rounding.full` circular buttons (`DesktopClockWidgetConfig.qml:17-36`).
- Strokes on Shima are hairline + tinted borders (`IrisStyle.hairline`, `IrisStyle.tintBorder(accent)` for focused search, `IrisSettings.qml:447-453`).

### A4. Spacing / density across surfaces
- One spacing scale only: 4 / 8 / 12 / 16 / 24 / 32 / 48 (`Tokens.qml:129-135`); docs forbid values in between.
- **Hub** (dense, print-like): rail 268 wide (`Tokens.railW`), page head inset = sheet column x (`SchemaPage.qml:89-91`), card max 520 wide, 3 columns when the measure allows (`SettingsSheet.qml:104-118`), 24px gaps between cards/columns (`Tokens.s5`). Window opens at 99 % screen and 99 % of (height−56) — "Ryoku Settings is a page, not a dialog" (`hub/quickshell/shell.qml:13-35`).
- **Bar styles** each set their own density: Kairos rest pill 34 tall / 15 px type / 22 px padX, hover 380×150 at r40, 6 px top gap (`IslandMetrics.js:9-21`); Orpheus is a liquid top bar with `scale 0.85–1.3`, `depth 8–40`, default `opacity 0.94` and three spans/forms (`docs/barstyles.md`, Orpheus key table); QS Bar exposes Size 100–200 % (`docs/barstyles.md`, "Per-style settings"); Sumi is four rails painted by the built-in frame scene (`docs/barstyles.md`, intro).
- **Stage/desktop**: widget resize snaps to 5 % (Shift free), moves snap to grid/centre/other widgets, size badge on the frame (`docs/stage.md`, "The Stage Editor").
- **Shima settings** uses a density multiplier `IrisStyle.density` applied to nearly every metric (`IrisSettings.qml:37`; `IrisSetting.qml:78-88`).

### A5. Motion & reduced motion
- App motion is a 4-token set: snap 90 / move 170 / swap 210 / flap 110, `OutCubic`/`OutQuad` (`Tokens.qml:190-195`); plus a full Material-3-expressive duration/curve set ported from caelestia-dots (`:197-217`), used by `ui/Anim.qml` and `Tokens.durSmall…durXl`.
- **Every duration is gated twice**: `dur(ms) = reduceMotion ? 0 : ms * motionScale` (`Tokens.qml:155-157`); `motionScale` and `reduceMotion` come from `shell.json theme.motion` (`:287-292`). Components additionally gate `Behavior`s on `!Tokens.reduceMotion` (e.g. `Btn.qml:39-40`).
- Shell surfaces have a second, richer set (`Motion.*`: barReveal 250, sidebarEnter 400, push 420 OutQuint, notif 420/340, spatial 500 spring, effects 200), each already `dur(ms)`-scaled so they must not be re-wrapped (`docs/ui-ux.md`, "Motion"; `docs/barstyles.md`, "Tokens and icons").
- Shima: `Appearance.animationsEnabled` = not GameMode + not `performance.reduceAnimations`; `calcEffectiveDuration` returns 0 when off (`Appearance.qml:94-95`, `:312-316`); Iris itself has a Motion settings section (`IrisOptions.qml:713`).
- Structural motion is deliberate: page swaps wait for card grids to "settle" then slide (never crossfade) with a 250 ms cap (`Hub.qml:1499-1614`); card folding animates height+opacity (`SettingCard.qml:101-115`); tabs slide in the direction of travel (`SettingsSheet.qml:406-426`).
- **Risk noted in code**: the palette cross-fade re-evaluates every colour binding per frame for up to `durSlowEffects` (300 ms) — bounded to palette changes (`Tokens.qml:224-250`).

### A6. Iconography
- Hub/apps: almost no icon set — typography and marks carry meaning (`//` lead, kanji seals, `▸` caret, `↺` reset, `///`, barcode/marginalia ornaments reserved for dead margins; `docs/ui-ux.md` "Poster ornament").
- Shell/bar: two glyph primitives, `Pill.MaterialIcon` (Material Symbols Rounded ligature, fill 0/1) for verbs and `Pill.SymbolIcon` (flattened symbolic SVG, freedesktop names) for status glyphs (`docs/barstyles.md`, "Tokens and icons"); Material Symbols variable font ships (`ryoku.dev` preinstalled list).
- Shima: Material Symbols everywhere (`IrisSetting`, `IrisSettings` search/clear/gear), and a **squircle icon pack** with two styles: tinted squircle vs app-icon tile with gradient glyph (`IrisSquircle.qml:15-40`).
- Identity mark: 力 seal, fixed vermillion `Theme.brand/alert`; a "Japanese glosses" toggle swaps it to `R` and hides kana (`Tokens.qml` not; `Hub.qml:119-122`, `UiPreferences.qml:29-32`, `GlobalPage.js:68-72`).

### A7. How identity holds across 7 bar styles + widget styles
- Contract, not convention: each folder style ships `Scene.qml` (per-monitor `PanelWindow` with `property var modelData`), may own `components/ modules/ panels/`, and is resolved by one table `BarProducts.builtins` → `sceneUrl(id)`; store styles resolve via `~/.local/state/ryoku/store/barstyles.json` (`docs/barstyles.md`, "How selection works").
- What stays shared: desktop verbs and services (`Wm`, `Media`, `Sysinfo`, `Battery`, `Weather`, `Audio`, `Network`, `Tray`, `AudioBars`, `VoiceBars`), the frame's popout/menu manager, and Ryoku's Super+Space / Super+V / Super+, / Super+Escape / Alt+Space (`docs/barstyles.md`, "What a style may own").
- What a style may diverge on: its whole look, its settings surface, and presentation-only gates (`styleOwnsBanners`, `styleOwnsFeedback`).
- Known cost: styles differ in idle cost and the Hub flags it with `▲` on `resourceTier === "heavy"` (`hub/quickshell/pages/StoreDesignGallery.qml:171,209-210`; legend `pages/BarStudioPage.qml:255-265`; measured table in `docs/barstyles.md`).
- Coherence risk: style-owned settings surfaces are separate apps with their own visual language (Orpheus pages, QS Bar Settings, Kairos Settings, Python guide, Shima's 20-section settings), so identity is held by *tokens where adopted* and *contracts elsewhere*, not by one component kit. See B9.

### A8. Representative components (cite these)
| Component | Path | What it shows |
|---|---|---|
| `Tokens` singleton | `ryoku/ui/Singletons/Tokens.qml` | the whole look: palette chain, type ramp, spacing, geometry, motion, per-monitor scale |
| `SettingRow` | `ryoku/ui/SettingRow.qml` | dense row anatomy: label/desc/example, inline vs banded control, struck default + ↺, typed numeric, changed edge, disabled opacity, search spotlight |
| `SettingCard` | `ryoku/ui/SettingCard.qml` | hairline card, collapsible header with `summary`, header rule only when open |
| `ActionBar` | `ryoku/ui/ActionBar.qml` | dirty heartbeat + "PREVIEWING · NOT SAVED", diffs, RESET/REVERT/SAVE with reset set apart |
| `SchemaPage` | `ryoku/hub/quickshell/SchemaPage.qml` | one page renderer for 24 schema files: eyebrow + Fraunces title + blurb + tabs + capability-filtered rows |
| `SettingsSheet` | `ryoku/hub/quickshell/SettingsSheet.qml` | card-column bucketing, inline/banded control choice, list-record editor, no-match state, focusKey spotlight |
| `IrisSetting` | `ryoku/shell/quickshell/inir/modules/iris/settings/IrisSetting.qml` | the other kit: accessible row, per-row reset dot, locked/note states, range scrubber with magnetic default + live preview |
| Kairos island | `.../barstyles/kairos/IslandMetrics.js`, `Scene.qml` | style-owned geometry and morph surface; 3 sizes, exclusive-zone band |
| Stage widget config | `ryoku/shell/quickshell/stage/modules/settings/configs/widgets/DesktopClockWidgetConfig.qml` | the third kit: Material sections, icon-per-control, immediate writes |

---

## B. Settings / configuration UX (the core)

### B0. Takeaway
Ryoku has **five settings surfaces with three different write models**, and mostly good reasons for each — but the seams between them are the main usability risk. The Hub is a genuinely strong "many options, good usability" implementation: schema-driven pages, one renderer, fuzzy global search that jumps to the row, progressive disclosure, dirty/diff/save with live preview and honest revert. Iris (Shima) is a second, equally serious settings app with better accessibility and search tolerance but a different vocabulary and no global search across the Hub. Stage is a direct-manipulation editor where "the live desktop is the document" (undo instead of save). Per-style studios (Orpheus, QS Bar, Kairos, Python) are small, instant-apply panels reached by hand-off. Stage widget inspectors are 78 per-widget pages of immediate-write controls with no search and almost no reset.

### B1. Inventory: which surface owns what
| Surface | Code | Entry | Scope | Write model |
|---|---|---|---|---|
| Ryoku Settings ("the Hub") | `ryoku/hub/quickshell/` (`Hub.qml`, `SchemaPage.qml`, `SettingsSheet.qml`, `pages/*`, `schema/*.js`) | `Super+,`, `ryoku-shell hub open <page>` | machine, compositor, shell, desktop, keys, system | draft → SAVE (per page), plus a few immediate writers |
| Shima / iRiS settings | `ryoku/shell/quickshell/inir/modules/iris/settings/` (`IrisSettings.qml` 1486 lines, `IrisSetting.qml` 1359, `IrisOptions.qml` 1013) | bar gear under `barStyle: iris`, or `qs -c shell ipc call iris settings` | the whole Shima frame family (island, bubbles, dock, panels, CC, spotlight, notifications, sound, display, battery, gaming, player, equalizer, frame music, anime, sources) | **instant apply**, per-row reset, back/forward history |
| Stage Editor | `ryoku/shell/quickshell/shell/modules/stage/`, `ryoku/shell/quickshell/stage/` (+ `78` `*Config.qml` in `stage/modules/settings/configs/widgets/`) | right-click desktop → Edit desktop, `Super+Shift+D`, `Super+Alt+M` | desktop composition: wallpaper framing, style, dock, widgets, visualizer, depth | **live edits + one undo stack**, no save, no global reset |
| Bar Studio | `hub/quickshell/pages/BarStudioPage.qml` + `hub/quickshell/barstudio/` | Hub → DESKTOP → Bar Studio | bar style choice, Sumi frame/rails/zones, Obi/Nacre small editors, hand-offs | staged live (`hub.stageLive`) then Hub SAVE/REVERT |
| Per-style studios | Orpheus (inside `barstyles/orpheus/`), QS Bar `controlcenter/`, Kairos `barstyles/kairos/settings/` | style's own gear/logo; Hub hand-off cards | that style's look only | instant apply through the daemon, own Saved/Saving/Not saved footer (Orpheus) or per-control patch |

Evidence for the hand-off architecture: `BarStudioPage.qml:13-23` (ownership comment), `:160-197` (open QS Bar / Orpheus / Iris / Python / Nomarchy settings via IPC/CLI), `hub/quickshell/Hub.qml:69-107` (retired page names hand off to the desktop editors instead of duplicating them).

### B2. Hub architecture: schema → one renderer (the strongest idea)
- **A settings page is data**. 24 row-bearing schema modules (of 29 `.js` in `hub/quickshell/schema/`, `.pragma library`, each `var rows = [...]`) describe `tab, group, key, label, desc, ctl, src, opts, lo, hi, unit, pct, when, adv, keywords, set, fields`. Measured locally: **284 `key`s / 295 rows**, control histogram `sw 76, step 67, seg 44, slid 29, action 29, text 8, readout 7, color 6, pick 4, chips 4, list 3, multi 2` + one-offs (timezone map, location, layoutdemo, reload-cover) — script-free count over `schema/*.js`.
- Examples of copy quality: `GlobalPage.js:12-23` ("Language / Interface language; Auto follows your system locale."), `:33-40` ("24-hour time / … Turn off for 12-hour time with AM/PM."), `:113-135` (blur toggle + strength, strength gated `when: { deckFrostEnabled: [true] }`).
- **One page renderer**: `SchemaPage` draws eyebrow (`力 GROUP`), Fraunces title, blurb, tabs only when >1, and the sheet (`SchemaPage.qml:87-186`); `Hub.qml:12-16` states the intent: "30 pages that differ only in data should not be 30 files that differ in code".
- **Grouping**: rows carry `group`/`tab`; the sheet derives groups from surviving rows and buckets them into 1–3 balanced columns, shortest-first, counting each card header as three rows (`SettingsSheet.qml:104-152`). Empty groups/tabs vanish automatically.
- **Card grid geometry comes from page width, never from the open tab** — an explicit fix for a "whole page shuffles when you switch tabs" bug (`SettingsSheet.qml:98-116`).
- Schema scale claim vs measurement: `docs/ui-ux.md` says "540 settings across 33 pages" with a much larger histogram; the public site says "29 Hub pages · 230 Settings"; the local tree has 284 keys/295 rows across 24 schema files, *plus* the active compositor's rows fetched at runtime from `ryoku-hub desktop schema` (`hub/quickshell/Singletons/ProviderSchema.qml:7-37`). Inference: doc/site counts are of different unions (provider + tabs + stage rows) at different versions; do not treat any of the three as the current exact number.

### B3. Navigation, search, disclosure
- **Rail**: masthead (`力 RYOKU / SETTINGS`), search field, 9 groups (`OVERVIEW / DEVICES / LOOK / COMPOSITOR / DESKTOP / KEYS & APPS / SYSTEM / EXTEND / unnamed Credits`) (`Hub.qml:137-162`), each item with a kanji seal (`:168-177`). Selection is typography: bone plate + `//` lead, group header steps up the ink ramp (`:1325-1359`); the rail auto-scrolls the active item into view (`:1216-1228`).
- **Progressive disclosure**: one rail-foot `Advanced` switch hides `adv: true` *sections* and per-page `adv` rows; the open section always stays visible, and search still reaches hidden rows (`Hub.qml:111-115`, `:1172-1200`, `:1303-1313`; `SettingsSheet.qml:43-47`, `:75-84`). Advanced is persisted via `ryoku-hub config set advanced` and restored at startup (`Hub.qml:115`, `:893-900`).
- **Global search is the actual answer to "hundreds of options"**: the index includes every page, every schema row (label, desc, key, option values), the provider's own rows, and a curated per-section keyword table (`Hub.qml:183-215`, `:238-306`); a synonym table adds intent mapping (`transparency→opacity`, `wifi→connections wireless network`, `potato→performance`, …) (`:312-330`); scoring is exact-word > substring > subsequence > bounded-Levenshtein typo, with a 60-hit cap (`:333-439`). Choosing a hit navigates to the section, switches its tab, scrolls the row to centre and flashes it (`:1832-1863`; `SettingsSheet.qml:329-357`).
- Search UX details: results card under the field with `n / N` cursor and hit count (`Hub.qml:1865-1959`), Up/Down walks hits while focus stays in the field (`:1157-1168`), Enter opens (`:1156`), Escape clears then closes (`:1094-1098`), Ctrl+K / Ctrl+F focuses search (`:1099-1104`).
- **Discoverability aids**: `UPDATES` corner chip with alert dot (`Hub.qml:1678-1716`), `FILES` chip opening a popover that names the exact config files behind the page and opens them in the editor (`:1718-1750`, `:622-666`), remembered last section (`:63-66`, `:880-892`), cross-section keywords for pages with no schema rows (Connections, Rashin) (`:179-215`).
- **In-page search**: the sheet filters by query across tab/groups, shows `NO MATCH` with the query echoed only when a search caused emptiness (`SettingsSheet.qml:75-90`, `:1114-1136`).

### B4. Row anatomy, help, units, defaults, reset
- Row = label (`fRow`, ink) → description (`fSmall`, 2 lines max, `inkMuted`) → optional `eg` worked example in mono (`SettingRow.qml:148-176`); control inline right or in a band beneath when it needs room (`chips`, `multi`, `list`, `reload-cover`, `layoutdemo`, `seg` with ≥3 options) (`:42-55`; `SettingsSheet.qml:298-316`).
- **Units** are first-class: `unit` string, `pct` → `%`, slider readout rounds to 10 %/1 % (`SettingsSheet.qml:159-177`, `:323-326`); ranges clamp typed input into the row's own `lo/hi` and cast to the right kind (`step`→int, `slid`→ratio) (`:189-205`). Entry: `fontSize` 8–24 pt, `fontScale` 0.8–1.5 %, `deckFrost` 0–1 % (`GlobalPage.js:91-135`).
- **Changed state**: a 2 px ink edge, the struck old value and `↺` appear on hover (`SettingRow.qml:92-98`, `:100-135`, `:196-274`). Subtlety: several schema pages pass `defaults: hub.committed` (last save), not `hub.defs` (factory), so the struck number and ↺ mean "revert to saved" for those pages while the bar's `RESET TO DEFAULTS` resets to factory (`DesktopPage.qml:145`; `GlobalPage.qml:119`; `GameBarPage.qml:29`; `ActionBar.qml:10-13`). Two different resets share one glyph — a real inconsistency.
- **Disabled rows fade to 0.4 and stop input** so an inert control never looks live (`SettingRow.qml:57-61`); rows can also hide entirely on a dependency through `when` (`SettingsSheet.qml:59-73`, example `GlobalPage.js:134`).
- **Action rows** are first-class: 29 `action` rows (Generate, Clear, Prune, Open…), 15 `list` record editors with per-record card, per-field control kinds, "N ENTRIES", `CLEAR ALL` (disabled via `armed`) and `+` add (`SettingsSheet.qml:247-292`, `:697-857`).
- **Empty/error states** are honest: "PORTING IN PROGRESS" for pages not yet rebuilt (`Hub.qml:1638-1665`), clipboard "Measuring what the history holds…" and error strings (`DesktopPage.qml:41-72`), install rows probe `ryoku-host pkg installed` and show `INSTALLED` in place of the button (`SettingsSheet.qml:518-553`).

### B5. Persistence, validation, live preview
- **Daemon owns `shell.json`**: QML never parses or writes it. `Singleton Settings` subscribes to the `settings` topic (full tree per change, `revision` counter), sends `settings.patch` / `settings.reset` over a second socket with ids, 5 s deadline, ack/error callbacks, and a 2 s reconnect (`hub/quickshell/Singletons/Settings.qml:7-15`, `:63-217`). Comment: "schema, defaults, validation, clamping and migration for shell.json live in the daemon".
- Hub store model: `draft` (live), `committed` (disk), `defs` (factory) (`Hub.qml:571-602`); dirty = count of keys where draft ≠ committed + compositor diffs + page dirty + live-changed (`:702-709`); SAVE writes only changed keys, then rebases (`:778-807`); REVERT restores draft and asks the compositor to restore preview state (`:808-816`).
- **Live preview is explicit and bounded**: `liveKeys` (frame geometry, bar style, fonts, `obi/nacre/qsbar/dock`, clipboard size/radius) are staged to the running shell via a 130 ms coalesced `settings.patch` (`Hub.qml:711-747`); everything else previews only where the page implements it; quit and Revert walk the desktop back to a captured baseline (`:716-776`, `:1006-1031`).
- Compositor settings persist through a **neutral nested store** (`ryoku-hub desktop get/save/preview/restore`), with dotted-path reads, added/removed keys counting as changes, and throttled 140 ms preview (`Hub.qml:933-1092`).
- **Diff is a feature**: `VIEW DIFF` in the action bar opens a popover listing each changed key with was → now, grouped by file, in each file's own JSON syntax (`Hub.qml:1962-2042`; ActionBar `:67-79`).
- Files are user-editable and safe: `FILES` explains "Your config"/"Shipped defaults" layering, and hand-edits are read back on open (`Hub.qml:618-649`). Docs: user edits live in `~/.config/ryoku/user_edits`, survive updates, and a removed/renamed `shell.json` key needs a doctor reconciler (`AGENTS.md:64-71`).
- **Per-surface namespaces** avoid collisions: `orpheus`, `qsbar`, `kairos`, `obi`, `nacre`, `python`, `inir.iris.*`, `dock`, `controls`, `gamebar.*` (`docs/barstyles.md` "Per-style settings"; `Hub.qml` defs at `:577-602`; Kairos writer `IslandSettings.qml:63-80`).
- **Validation**: typed numbers clamp (`SettingsSheet.qml:189-205`); options come from one table (`set: languages|locales` → `I18n.pickerOptions`, `:237-245`); daemon rejects a patch and the page rolls back with the error shown (Controls immediate writer: `ControlsPage.qml:48-77`) or `wmSaveError` line (`Hub.qml:976-989`, `:1773-1784`).
- **Immediate writers inside the Hub** (the honest exception): Controls layout writes `settings.patch("controls", …)` with a completion callback, rolls back on failure and changes the footer text to "SAVING CONTROLS…" / "CONTROLS NOT SAVED · RETRY IN PAGE" (`ControlsPage.qml:16-77`, `:120-135`; `Hub.qml:944-951`, `:1758-1760`). The dirty count therefore cannot describe those pages; they own their own footer string.

### B6. Keyboard, accessibility, destructive guards
- Hub keyboard: Ctrl+K/Ctrl+F search, Up/Down in results, Enter open, Esc clears query then quits (`Hub.qml:1094-1104`, `:1157-1168`). Every control is reachable by Tab and operable by Return/Space: `Sw` (`ui/Sw.qml:10-17`), `Btn` (`ui/Btn.qml:21-27`), typed value fields (`SettingRow.qml:211-233`). Focus is drawn as a bone border, not a ring (`Sw.qml:26`, `Btn.qml:38`, `SettingRow.qml:213-220`).
- Hub **accessibility is thin**: only 2 `Accessible.*` uses in `hub/quickshell` + `ui/` vs 58 in Iris settings. Shima rows expose names/roles/checked/expand state (`IrisSetting.qml:139-141`, `IrisSettings.qml:536-537`, `:646-648`).
- **Destructive-action guards** are layered and specifically designed:
  - Reset is a *draft* operation (reversible with Revert) and sits behind a divider away from Save (`ActionBar.qml:10-13`, `:87-94`).
  - User/plugin deletion is a modal plate: bone background, 2 px border, unambiguous verb (`REMOVE`), explicit consequence text, CANCEL (`AddonsPage.qml:2100-2185`; comment cites DESIGN.md §1/§4).
  - File-destroying deletion requires typing the account name; protected accounts are refused in copy (`pages/users/RemovePersonDialog.qml:46-55`, `:12-24`).
  - `Btn.armed` disables affordances with nothing to act on, while staying legible at 0.5 opacity (`Btn.qml:9`, `:32-38`; used by REVERT/SAVE and `CLEAR ALL`).
  - Unsaved live Bar Studio edits are walked back before the window closes, including compositor-initiated close (`hub/quickshell/shell.qml:46-54`; `Hub.qml:1006-1031`).

### B7. Iris (Shima) settings: a second serious settings app
- **Three navigation layouts** chosen in settings: `sidebar` (272 px list), `rail` (76 px marks with hover captions), `home` (all areas on one page) (`IrisSettings.qml:49-53`, `:392-409`, `:415-503`).
- **20 sections in 5 visual clusters + footer cluster** for Sources/More Settings; each section carries title, subtitle, and a one-line `tip` written as an affordance ("Rest on the Island to peek, click to keep it, scroll for volume") (`IrisOptions.qml:710-731`).
- **Hierarchy**: section → group(s); a single-group section opens straight into it; breadcrumb via `openGroup`/`leaveGroup` (`IrisSettings.qml:57-61`, `:252-256`). Ten "More Settings" pages grouped Desktop/System/Shell with keywords, several of which **hand off to the Hub** (monitors, autostart, services, shortcuts, advanced) (`IrisOptions.qml:733-744`; `IrisShortcutsPage.qml` opens Hub Keybinds).
- **Search**: 24-hit cap, exact-word ranking then a forgiving matcher (`IrisSearch.score`) for initials ("nl" → Night light), one typo, letters-in-order, and short aliases (`bt`, `dnd`, `wifi`) (`IrisSettings.qml:63-103`; `IrisSearch.qml:13-16`, `:24-29`, `:79-132`). Enter opens the first result (`IrisSettings.qml:193-202`). Search results group by section (`:104-117`).
- **Row quality**: per-row reset dot that appears only when modified, with its own Accessible name (`IrisSetting.qml:63-79`, `:110-143`); description expands from 2 to 12 lines on click when truncated (`:145-162`); `locked()` + `note()` explain *why* a control is off, in the accent colour with an info/link glyph — "so a row never reads as broken" (`:163-180`; note producers `IrisOptions.qml:174-191`).
- **Units & ranges**: `rangeText` formats display units and decimals from `step`/`scale`, `zeroLabel` for a named zero, `%` attached without a space (`IrisOptions.qml:113-121`); the scrubber magnetically holds at the default within 2 % while dragging, "so it can always be found again" (`IrisSetting.qml:252-266`); drags preview live at ≤32 ms but only on paths that can cheaply re-render, and write once on release (`:35-48`, `:267-272`).
- **Choice rendering is automatic**: inline segmented when ≤3 short choices; chips when the seg would overflow; swatches when every choice has a colour; material cards; tiles; font previews; zone pickers with a place map (`IrisSetting.qml:69-76`, `:224-355`, `:403-434`).
- **Keyboard**: Esc unwinds search → group → advanced page → close; Ctrl+F search; Ctrl+Up/Down step sections; Alt+Left/Ctrl+[ back; Alt+Right/Ctrl+] forward; mouse back/forward buttons (`IrisSettings.qml:338-364`, `:383-390`). IPC verbs `back|forward|next|prev|search:<q>|open` for bindings (`:275-284`).
- **Host flexibility**: same UI runs as an overlay over the desktop or as a normal window, and carries its place across hosts (`IrisSettings.qml:23-26`, `:349-354`; `IrisSettingsWindow.qml`, `IrisSettingsOverlay.qml`).
- **Cross-surface seam**: its `pages` registry only holds Shortcuts and About; machine settings are explicitly the Hub's (`IrisSettings.qml:165-173`, comment "Ryoku Hub owns every machine-level settings page").
- Accessibility: 58 `Accessible.*` uses; eyebrows/roles are set on custom rows and switches (e.g. `IrisSettings.qml:646-648`, `IrisSetting.qml:391`).

### B8. Stage widget inspectors: 78 pages, immediate write, no search
- 78 `*Config.qml` files in `ryoku/shell/quickshell/stage/modules/settings/configs/widgets/`, each a `ContentPage` with a back button, `ContentSection`/`ContentSubsection` hierarchy, Material icon per control, and **direct writes** (`Config.options.background.widgets.clock_cookie.sides = value` etc.) — e.g. `DesktopClockWidgetConfig.qml:63-110`, `:117-149`, `:328-361`, `:386-394`, `:411-418`.
- Measured controls across those 78 files: **332** (`ConfigSwitch` 208, `ConfigSelectionArray` 64, `ConfigSlider` 40, `ConfigTextField` 12, `ConfigSpinBox` 8) — i.e. the single densest option surface in the product.
- Dependencies are handled by inline `visible:`/`enabled:` bindings rather than a schema (`DesktopClockWidgetConfig.qml:328`, `:387`, `:406`).
- Only 6 of the 78 files mention any reset; there is no per-row default, no search, no units convention visible, and no diff. Labels are one line, descriptions are rare (`ConfigSwitch { text: … }`).
- Docs describe the intended framing: widget settings open as a *temporary* drawer page inside the Stage Editor with quick Size/Lock/Depth/Remove above the full inspector, reached by double-click / Enter / Settings, with the catalogue search focusable by Ctrl+F and one undo stack for everything (`docs/stage.md`, "The Stage Editor", "Per-display widgets").

### B9. Do the surfaces add up to three mental models? (comparison)
| Axis | Hub | Iris (Shima) | Stage / widget inspectors |
|---|---|---|---|
| Navigation | rail + 9 groups, page tabs, global search | 20 sections in 5 clusters + 10 more pages, group page, search | toolbar catalogues + drawer sections + per-widget detail page |
| Grouping unit | schema `group` inside a tab, cards | section → group, cards | section → subsection, stacked |
| Search | global fuzzy over every row + synonyms, jump-to-row | per-app fuzzy with typo/initials, Enter → group | catalogue search only (Ctrl+F), none inside inspector pages |
| Write | draft → SAVE (+ a few immediate) | instant apply | instant apply |
| Undo / revert | REVERT, per-row ↺ (to saved), factory RESET | per-row reset to factory default | one global undo stack, no save, no global reset |
| Live preview | explicit `liveKeys` staged to the running shell | per-path preview on drag | the live desktop *is* the preview |
| Keyboard | search + Tab/Enter on controls | full: search, section stepping, back/forward, mouse buttons | editor-wide: arrows, +/-, 0, L, Enter, Ctrl+Z/Y, Ctrl+A, Ctrl+F |
| A11y | thin (2 uses) | strong (58 uses, roles/labels/states) | unknown (not in clone) |
| Help | 1-line desc (≤2 lines), optional example, source file on hover | 2–12 line desc, `tip` per section, `note` explaining locks | labels only |
- **Verdict**: three models, but two of them are *justified by object of control*: the Hub edits **configuration** (needs staging/diff because it changes live and can be wrong), Stage edits **composition** (direct manipulation needs undo, not save), and per-style studios edit **one style's look** (instant, local, reversible by trying again). What hurts is not the count but:
  1. **The reset vocabulary is inconsistent** across Hub (saved vs factory), Iris (factory), Stage (undo only).
  2. **Search coverage is inconsistent**: Hub search is global; Iris search only covers Shima; Stage inspectors have none; a user who learned "type the thing" in one place loses it in another.
  3. **Accessibility is inconsistent**: Iris is keyboard/AT-serious, the Hub is pointer-first.
  4. **Ownership is sometimes invisible**: Bar Studio, QS Bar Settings, Kairos Settings, Python guide and Iris settings all touch bar-ish things; the Hub mitigates this with hand-off cards and a "which bar is active" gallery, but the user must still learn "the bar's own gear" as a concept.

### B10. Concrete strengths
- Schema-driven pages + one renderer: adding an option is a data edit; layout, defaults, search, reset and diff come free (`SchemaPage.qml:12-20`; `SettingsSheet.qml:10-18`).
- Global search that actually lands on the row, with synonyms and typo tolerance, and never dead-ends on a filtered page (`Hub.qml:238-439`, `:509`, `:1832-1863`).
- Honest save states: dirty heartbeat, "PREVIEWING · NOT SAVED", the diff in the file's own syntax, and an ActionBar that cannot be forgotten by a page (`ActionBar.qml:5-13`; `Hub.qml:41-51`).
- Draft/committed/defs separation with a daemon as the single writer, ack + timeout + rollback, and reconnect (`Settings.qml:7-15`, `:77-140`).
- Capability gating everywhere: rows are *dropped*, not shown dead — compositor caps, host caps, dead store keys, `tilingLayout` for the layout demo (`SchemaPage.qml:57-67`; `Settings.qml:44-61`; `Hub.qml:488-523`).
- Progressive disclosure that is real: `adv` rows behind one switch, dependency-gated rows, collapsible cards that say what they hide (`SettingCard.qml:62-70`).
- Search-jump affordance: switch tab, scroll, flash 1.6 s (`SettingsSheet.qml:329-357`).
- Destructive actions designed (bone plate, verb, consequence, type-to-confirm for erasure) rather than defaulted to a red OK.
- Iris's "never reads as broken" doctrine: locked + note + reset dot + magnetic default; descriptions expand on demand.
- Hub/Stage/Shima all expose CLI/IPC routes for every surface (`hub/quickshell/shell.qml:69-82`; `Hub.qml:87-107`; `IrisSettings.qml:275-284`; `docs/barstyles.md` "QS Bar Settings", "Kairos Settings").

### B11. Concrete weaknesses / risks (with evidence)
- **Reset means two different things** in the Hub and shares the `↺` glyph: row reset → last saved (pages passing `hub.committed`), footer `RESET TO DEFAULTS` → factory (`DesktopPage.qml:145` vs `Hub.qml:817-822`; `ActionBar.qml:10-13`).
- **Search does not cover the whole product**: no global search over Stage widget options or per-style studios; Shima's search is per-app. There is no "settings palette" that reaches everything, even though the Hub's index proves the technique (`Hub.qml:238-306`).
- **Accessibility gap**: Hub has essentially no Accessible metadata; custom TapHandler-based rows/controls are not announced, and focus traversal relies on Tab order rather than explicit key navigation (2 vs 58 `Accessible.*`).
- **Density is high in the default state**: 3 card columns of 48 px rows with 13 px descriptions at a 32 px title — good for scanning, but the row's control can sit far from its label on wide screens even with the 520 px card cap (`SettingsSheet.qml:104-118`).
- **Immediate writers bypass the Hub's safety net**: Controls layout (and presumably other studio pages) writes on click with no Staging or Diff; the dirty count does not include them, so "SAVED · LIVE ON YOUR DESKTOP" can be true while a page is mid-write (`ControlsPage.qml:62-77`; `Hub.qml:702-709`).
- **Stage widgets have the weakest option UX**: 332 immediate controls, 78 pages, labels only, no search inside the inspector, 6/78 mention reset. The editor's undo helps, but there is no per-option default and no explanation of what a control does.
- **Doc/code drift on counts and themes**: `ThemeCatalog.js` comment says "the 57 static themes" but the file contains 10 static + 2 dynamic (`ThemeCatalog.js:3-29`; `grep -c 'sw: \[' → 10`), while `docs/theming.md` says "57 named palettes". Hub counts likewise disagree (docs 540/33, site 230/29, local 284 keys/24 files + runtime provider rows). This makes user-facing claims hard to trust and is itself a settings-governance smell.
- **Three type/geometry dialects coexist** (Hub paper-ink 6 px, Shima squircle/glass with its own `IrisStyle`, Kairos 40 px morph surfaces) — coherent by contract but visibly three products; whether that reads as "one desktop with styles" or "several apps" is a judgement that needs screenshots (gap).
- **Retired-surface residue**: ThemeCatalog + `hub/quickshell/Singletons/Theme.qml` (docs: "a leftover … should go the next time that preview is touched") and the "PORTING IN PROGRESS" page template show migrations that stop half-way (`docs/ui-ux.md`, "The shell resolves the same palette"; `Hub.qml:1638-1665`).
- **No in-product way to see "where is this setting?"**: FILES shows the JSON file, not the docs; section keywords help search but the rail has no "recently changed" or "modified only" view. `IrisOptions.modified()` exists but is used per row, not as a filter.

### B12. Gaps / unknowns (do not guess)
- No screenshots or recordings were available in the clone, so contrast, blur legibility, and the "does it feel like one product" question are **not** visually verified. `docs/ui-ux.md` includes rendered images (`media/hub-page.webp`, `media/desktop.webp`) that were not fetched.
- Orpheus, QS Bar, Python, Nomarchy and Sumi settings code is **not in the clone**; their UX is described from `docs/barstyles.md` only (routes, namespaces, apply behaviour). Line-level claims about those surfaces are unverified.
- `IrisStyle` (Shima's token file) and `stage/modules/stage/` (the Stage Editor chrome, `WidgetInspector`) are outside the clone; the Inspector's own component set/units/a11y are unknown.
- The daemon's validation rules (clamping table, migration list) live in Go under `ryoku/shell/ipc/` which was not cloned; only the QML-facing contract is verified (`Settings.qml:7-15`). The `shell.json` schema itself (`schema.go`?) was not inspected, so "what happens on an out-of-range hand-edit" is unverified beyond the doc claim that the daemon validates and migrates.
- Screen-reader behaviour on a real Qt/Quickshell build was not tested; the Accessible counts are static evidence, not runtime verification.
- Whether the Hub's 3-column grid holds up at 1280 px and at 4K with `uiScale` is untested (the code computes 1–3 columns from width and clamps cards at 520 px, but no render).
- Public docs site (`docs.ryoku.dev`) was not crawled beyond `ryoku.dev`; user-facing wording there may differ from the repo docs quoted above.

---

## Appendix: quick file index used
- Tokens: `ryoku/ui/Singletons/Tokens.qml`; `ryoku/ui/Singletons/UiPreferences.qml`; `ryoku/ui/Singletons/Ink.qml` (referenced by docs, not read in full).
- Hub shell: `ryoku/hub/quickshell/Hub.qml` (2 000+ lines), `shell.qml`, `SchemaPage.qml`, `SettingsSheet.qml`, `Singletons/Settings.qml`, `Singletons/ProviderSchema.qml`, `schema/*.js` (29 modules, 24 with rows), `pages/*.qml` (60+).
- Hub primitives: `ryoku/ui/{SettingRow,SettingCard,ActionBar,Btn,Sw,Field,Tabs,Section,Cell}.qml`, `ryoku/hub/quickshell/ColorField.qml`, `barstudio/*`.
- Shima: `ryoku/shell/quickshell/inir/modules/iris/settings/{IrisSettings,IrisSetting,IrisOptions,IrisSearch,IrisSettingsWindow,IrisSettingsOverlay,SettingsPageHost,IrisSquircle,IrisShortcutsPage}.qml`; `inir/modules/common/Appearance.qml`.
- Bar styles: `ryoku/shell/quickshell/shell/modules/bar/{Bar.qml,Frame*.qml,barstyles/kairos/*}`.
- Stage: `ryoku/shell/quickshell/stage/modules/settings/configs/widgets/*.qml` (78).
- Docs (remote): `docs/ui-ux.md`, `docs/barstyles.md`, `docs/stage.md`, `docs/theming.md`; site `https://ryoku.dev` (29 pages / 230 settings / 7 bar styles v1.0.0).
