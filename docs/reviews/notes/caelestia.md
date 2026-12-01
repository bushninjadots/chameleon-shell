# Caelestia Shell (`caelestia-dots/shell`) — visual system & settings-UX evidence notes

Local clone read at `/tmp/opencode/caelestia`, HEAD `d88fc0a` ("chore(nix): update flake inputs").
282 `.qml` files; **371** declared config properties (`CONFIG_PROPERTY` / `CONFIG_GLOBAL_PROPERTY` / enum variants across `plugin/src/Caelestia/Config/*.hpp`, incl. 125 token properties).
No screenshots in-repo (`assets/` holds only `wallpaper.webp`, `dino.png`, two GIFs, `logo.svg`); README embeds one demo video (`README.md:13`, GitHub user-attachment). All visual description below is derived from code + token values, not from pixels — marked where inference.

---

## A. Visual design system

### A0. The one-sentence identity (takeaway)

A **Material 3 Expressive desktop rendered as one continuous, physically deformable surface**: a right-edge vertical taskbar, all panels/notches merged into a single SDF "blob" sheet whose corners fillet into each other, content that stretches with the panel while it opens, wallpaper-derived M3 palettes, and M3 Expressive spring curves with genuinely long (350–650 ms spatial) durations. It is not a "widgets on a bar" shell; it is a "liquid slab with holes cut in it" shell.

### A1. Colour tokens

**Takeaway:** colours are 100 % wallpaper-derived Material 3 roles loaded at runtime from a JSON written by the Caelestia CLI (matugen), with a bespoke luminance-aware translucency model — not a hand-authored palette.

Cited findings
- Palette source: `services/Colours.qml` — a `FileView` watches `` `${Paths.state}/scheme.json` ``, `onLoaded: root.load(text(), false)`, and `load()` maps `scheme.colours` keys onto `m3<Name>` properties. The shell owns **no** theme file of its own; the CLI does the derivation (`caelestia scheme set`, `services/Colours.qml:setMode()` → `Quickshell.execDetached(["caelestia","scheme","set","--notify","-m",mode])`).
- Role set = full M3: `m3primary/secondary/tertiary`, `on*`, `*Container`, `surface`, `surfaceDim/Bright/ContainerLowest…Highest` (6 surface tiers), `surfaceVariant`, `inverse*`, `outline`, `outlineVariant`, `shadow`, `scrim`, `surfaceTint`, plus non-standard `m3success/onSuccess/successContainer`, and 16 ANSI `term0…term15` roles for terminal theming (`services/Colours.qml:163-283`). Roughly 70 colour roles.
- Light/dark is a scheme property, not a solver: `readonly property bool light: showPreview ? previewLight : currentLight`, set from `scheme.mode === "light"` (`services/Colours.qml:19,63`). Toggle in GUI: `modules/nexus/pages/WallpaperAndStyle.qml:129-134` ("Dark theme" → `Colours.setMode`).
- Translucency is custom math, not alpha: `transparency.enabled/base/layers` (`plugin/src/Caelestia/Config/appearanceconfig.hpp:262-266`, defaults `false / 0.85 / 0.4`). `layer(c, n)` returns `Qt.alpha(c, base)` for layer 0 and `alterColour()` for deeper layers; `alterColour` offsets by luminance `(1 - base) * (1 + wallLuminance*k)` and rescales RGB, i.e. **transparency is compensated against wallpaper brightness** — measured by `ImageAnalyser { source: Wallpapers.current }` → `wallLuminance` (`services/Colours.qml:24,120-123`).
- Light-mode compensation: base alpha is reduced by 0.1 in light mode (`Colours.qml:151`).
- Hyprland coupling: blur for the drawer layer is enabled/disabled from the same toggle and `ignore_alpha` is set to `base - 0.03` (`reloadHyprRules()`, `Colours.qml:78-104`), reloaded with a 30 ms cooldown + a timer equal to `expressiveSlowEffects` so the blur rule lands after the fade.
- `Colours.on(c)` picks `hslLightness 0.9` or `0.1` for on-colours rather than using `m3on*` (`Colours.qml:53-58`).
- A hard-coded fallback palette exists inline (`M3Palette` defaults, `Colours.qml:237-283`) — the only literal hex values in the QML tree.

Inferences
- Because the palette is regenerated per wallpaper, the shell's "look" is a function of the user's wallpaper; two users' shells read as different products. Strong for identity, weak for brand consistency.
- The `wallLuminance` term is effectively a hand-rolled contrast-repair heuristic; it is not a contrast guarantee.

Gaps / risks
- **No contrast or accessibility checks anywhere in the tree**: `grep -ri "contrast\|wcag\|a11y\|accessib"` returns one hit, an icon named `contrast` (`modules/launcher/services/M3Variants.qml:62`). Text/background ratios are whatever matugen produced. `m3outline` is used as the subtext colour on settings rows (`modules/nexus/common/ToggleRow.qml:78`), which in the light-scheme screenshot-equivalent would be the classic low-contrast pairing — unverified without rendering.

### A2. Typography

**Takeaway:** a single variable grotesque (Google Sans Flex) with a rounded-axis default, three nominal weights, a strict 3-size × 6-style ramp, and *no* tabular-figure setting — numeric stability is achieved by monospace and by per-widget metric fitting instead.

Cited findings
- Families (`plugin/src/Caelestia/Config/appearanceconfig.hpp:150-200`): `GoogleSansFlex` (headline/title/body/label), `CaskaydiaCove NF` (mono), `Material Symbols Rounded` (icons, filled/outlined variable), and `Rubik` pinned for **clock** and **workspace labels** with an explicit code comment: *"Google Sans Flex doesn't play well with unicode symbols apparently, so use Rubik instead"* (`appearanceconfig.hpp:196-198`).
- Font is shipped, not assumed: `assets/google-sans-flex/GoogleSansFlex-VariableFont_GRAD,ROND,opsz,slnt,wdth,wght.ttf`, loaded in `shell.qml:31-33`.
- Variable axis default: every style config carries `QVariantMap vaxes = { {"ROND", 25} }` (`appearanceconfig.hpp:126`), i.e. all UI text is on the **rounded** axis by default. Aesthetic consequence: soft, friendly, "expressive" letterforms throughout — the opposite of a brutalist HUD.
- Ramp (size / weight): headline 32/28/24 @ Medium(500); title 22/16/14 @ 500; body 16/14/12 @ 400; label 14/12/11 @ 500,500,400; mono 16/14/12 @ 400; icons 36/24/18/15 (declared as `48/1.33`, `32/1.33`, `24/1.33`, `20/1.33` — icon sizes are optical, not typographic).
- Second, coarse scale for non-text UI (`plugin/src/Caelestia/Config/tokens.hpp:110-118`): `fontSize.small 11 / smaller 12 / normal 13 / larger 15 / large 18 / extraLarge 28`. Note the incoherent ordering (`small 11` < `smaller 12`) — a naming bug that survives in the public token schema.
- Global multipliers: `appearance.font.scale`, plus a runtime `FontBuilder` API used per-call (`Tokens.font.title.large` or `Tokens.font.body.builders.small.scale(1.1).width(110).build()`, see `modules/nexus/pages/AboutPage.qml:83`, `modules/bar/components/Clock.qml:16-30`).
- Numeric handling: no `Font.PreferFullHinting`/tabular feature is set; `StyledText` only sets `renderType: Text.NativeRendering`, `textFormat: PlainText` (`components/StyledText.qml:10-13`). The clock instead **fits digits**: `fontFor()` computes `min(1.05, max(hourMetrics.width, minMetrics.width)/metricWidth)` and bakes letter-spacing, with a special case for `"11"` (`Clock.qml:18-23`). Mono is used where alignment matters (telemetry).
- Typography is translatable: strings go through `Tr.tr()` with inline `// TRANSLATORS:` comments (e.g. `modules/nexus/pages/ServicesPage.qml:78-79`).

Gaps
- No evidence of optical-size (`opsz`) usage even though the axis is in the font and the file name advertises it.
- Weights are ints (400/500) rather than named tokens; no 600/700 anywhere → hierarchy is carried by size, not weight. That is a deliberate, coherent choice but caps emphasis contrast at "slightly heavier".

### A3. Shape & geometry — the morphing identity

**Takeaway:** shape is the product's signature. Radii are a 9-step M3 scale; panels are *not* rectangles but SDF blobs that smooth-union with the screen frame and each other; every radius change, press, and workspace switch is a shape animation.

Cited findings
- Radius scale (`tokens.hpp:59-71`): 4 / 8 / 12 / 16 / 20 / 28 / 32 / 48 / `full=INT_MAX` (`extraSmall…extraExtraLarge`), multiplied by `appearance.rounding.scale` (`appearanceconfig.cpp:38-63`).
- Spacing and padding have **identical** 8-step ladders (4/8/12/16/20/28/32/48) but are separate scales (`tokens.hpp:73-107`) — deliberate: you can tighten padding without changing gaps.
- The blob engine (`plugin/src/Caelestia/Blobs/`): `BlobGroup` collects up to **80 rects per group** into one `ShaderEffect` (`blob.frag` uniform `vec4 rectData[80]`), each a signed-distance rounded box; union via `smin`/`smax` with a **circular-arc fillet** of radius `smoothing` — the shader comment explains they replaced a cubic with a true circular blend because the cubic "deviated over the whole band" (`plugin/src/Caelestia/Blobs/shaders/blob.frag:47-62`). `BlobInvertedRect` carves the *outside* of the desktop: a ring of `border.thickness` around the whole screen.
- Consequence, visible in `modules/drawers/ContentWindow.qml:161-176`: the screen frame (`borderThickness 10`, `border.rounding 25`, `smoothing 20`) and every open drawer are **one connected surface**. When a drawer is open its corner fillets into the screen frame; when closed, nothing shows.
- Panels physically deform: `PanelBg` is a `BlobRect` with `deformScale: (deformAmount * Config.appearance.deformScale)/10000`, `deformAmount` per panel — dashboard 0.1, launcher 0.1, session 0.2, sidebar 0.03, OSD 0.25, popouts 0.05–0.15 (`ContentWindow.qml:180-255,338-349`).
- And the *content* deforms with it: each panel gets `transform: Matrix4x4 { matrix: <panelBg>.deformMatrix }` (`ContentWindow.qml:296-334`), and the utilities panel additionally receives `horizontalStretch: (sidebarBg.rawDeformMatrix.m11 - 1)/2 + 1`. Text and icons therefore squash/stretch with the container — the single most distinctive (and most opinionated) choice in the shell.
- Press feedback is a shape morph, not a fade: `StateLayer` grows a `RadialGradient` circle to `endRadius = (maxCornerDistance + (shapeMorph ? 24 : 0)) * 1.3` over `expressiveSlowEffects * 2` ms (`components/StateLayer.qml:33-118`).
- Buttons morph radius by state: pressed → `rounding.small`, checked → `medium`, default → `large`, round → `height/2` (`components/controls/ButtonBase.qml:18-73`), eased with `Anim.DefaultEffects` (200 ms).
- Workspaces use the external `M3Shapes`/`qt6-m3shapes-git` library: focused workspace gets a **random** shape from an 18-entry `MaterialShape` list on every focus change (`modules/bar/components/workspaces/Workspace.qml:27,50-58`), unfocused = `Square` (occupied) or `Circle` (empty), scaled 2/3 : 1/3 : 1/4 (`Workspace.qml:88-99`).
- Elevation is a 6-level dp ramp on `RectangularShadow`: `dp = [0,1,3,6,8,12]`, `blur = (dp*5)^0.7`, `spread = -dp*0.3 + (dp*0.1)^2`, colour `m3shadow @ 0.7` (`components/effects/Elevation.qml:6-12`).
- Stroke language: there is **no stroke token**. `StyledRect` (the base of nearly every surface) has no border at all — only a colour behaviour (`components/StyledRect.qml`). Outlines are carried by colour roles (`m3outline`, `m3outlineVariant`) used as 1 px hairlines (e.g. the clock's date separator, `modules/bar/components/Clock.qml:66-70`) and by a handful of local borders (`StyledRadioButton` 2 px ring, `components/controls/StyledRadioButton.qml:22-23`; search-field outline, `modules/nexus/NavPane.qml:23`). The only structural border is the 10 px chassis frame. Compared to a brutalism HUD with 1 px accents, this shell is essentially line-free.

Inferences
- The blob system is the technical moat: it produces junction fillets (panel-to-panel, panel-to-screen-edge) that a normal `Rectangle`-based shell cannot fake, and it is why the shell reads as a single object rather than a stack of cards.
- Randomised focused-workspace shapes is a *brand* gesture with a usability cost: the "you are here" affordance becomes shape-of-the-day while all non-focused targets stay square/circle, so the *category* signal survives even though the token signal does not.

Gaps
- `Config.border.rounding` (default 25) and `Tokens.rounding.*` are unrelated systems that both feed visual curvature; nothing reconciles them, and neither is exposed in the GUI.
- No light/dark-specific elevation or outline tuning.

### A4. Spacing & density

**Takeaway:** a spacious, low-density default scaled for 1440p-ish screens, with the taskbar as a 60 px right rail and panels capped around 430–854 px; density is adjustable only via global scales, not per-surface.

Cited findings
| Surface | Geometry | Source |
|---|---|---|
| Taskbar (vertical, right edge) | `contentWidth = sizes.bar.innerWidth (40) + 2*max(padding.small 8, border.thickness 10)` = **60 px**; entries stacked with `spacing: spacing.medium` (12); first/last entries get `padding.large` (16) | `modules/bar/BarWrapper.qml:24-27`, `modules/bar/Bar.qml:12,107`, `Bar.qml:225-231` |
| Bar entry order | `logo, workspaces, spacer, activeWindow, spacer, tray, clock, statusIcons, power` | `plugin/src/Caelestia/Config/barconfig.hpp:126-137` |
| Dashboard | width fallback **854**, anchored top-centre, slides down from `-implicitHeight-5` | `modules/dashboard/Wrapper.qml:30-44` |
| Launcher | width fallback **630**, bottom-centre; item **600×57**, wallpaper tile 280×200 | `modules/launcher/Wrapper.qml:41`, `tokens.hpp:186-191` |
| Sidebar / Notifications / Utilities | **430** wide each | `tokens.hpp:194,214,221` |
| OSD | slider **30×150** | `tokens.hpp:196-198` |
| Nexus (settings) | height = `0.7 × screen.height`, width = height×16/9, min **800×500**, nav ≤600 (actual `width/3`), content ≤**800**, popup 300×200–800 | `modules/nexus/Nexus.qml:23-24,100`, `tokens.hpp:236-249` |
| Screen frame | 10 px all sides, radius 25, smoothing 20; content inset additionally by bar width on the left | `borderconfig.hpp:8-10`, `ContentWindow.qml:41-42,75` |
| Settings rows | `padding.largeIncreased` (20) horizontal, `padding.medium` (12) vertical, adjacent rows merged into one card | `modules/nexus/common/ToggleRow.qml:18-19`, `StepperRow.qml:24-26` |

- Padding rhythm is 4-based and consistent: 4 → 8 (icon gaps) → 12 (row vertical) → 16 (section) → 20 (row horizontal) → 28 (page gutter) → 32 → 48 (hero).
- Adaptive sizing is a *token* concept, not a layout concept: components switch layout below numeric thresholds stored in the config (`nexus.networkShowEthDetailWidth 620`, `networkShowVpnDetailWidth 620`, `perfBattWidthSingle 400`, `dashboard.mediaTabWidth 1000`) — e.g. `tokens.hpp:150-183,245-246`. So "responsive" is encoded as magic numbers in a user-editable file.
- Bar hide/show is a *width* animation of the wrapper (`implicitWidth` 60 ↔ `border.thickness`), i.e. the rail slides horizontally out of the screen edge; there is no separate hide offset (`BarWrapper.qml:47-77`).

Inferences
- Density is "comfortable laptop", not "dense cockpit": a 60 px rail with 12 px gaps and 57 px launcher rows is roughly 2× the information density of a Waybar-with-10px-font setup.
- Because every dimension is a token with a `scale`, the shell can be re-densified globally (`appearance.spacing.scale`, `padding.scale`, `rounding.scale`) — but only globally, and only by editing JSON (see B).

### A5. Motion

**Takeaway:** Material 3 Expressive, taken literally — 13 curve presets including the 4-point `emphasized` bezier, spatial durations of 350/500/650 ms (long by desktop-shell standards), effects 150/200/300 ms, plus a real spring simulation for panel deformation.

Cited findings
- Tokens (`tokens.hpp:14-43,120-131`):
  - curves: `emphasized = [0.05,0,0.1333,0.06,0.1667,0.4,0.2083,0.82,0.25,1,1,1]` (a 4-segment CSS-style cubic list consumed by Qt's easing), `emphasizedAccel/Decel`, `standard (=0.2,0,0,1)`, `standardAccel/Decel`, `expressiveFastSpatial (0.42,1.67,0.21,0.9)` ← overshoot, `expressiveDefaultSpatial (0.38,1.21,0.22,1)`, `expressiveSlowSpatial`, and three matching `*Effects` curves.
  - durations: `small 200 / normal 400 / large 600 / extraLarge 1000`; expressive spatial **350 / 500 / 650**; expressive effects **150 / 200 / 300**.
- Single mapping layer: `components/Anim.qml` is a `NumberAnimation` with an `enum Type` of 13 names (StandardSmall…SlowEffects); `components/CAnim.qml` is the colour twin, hard-wired to `expressiveSlowEffects`.
- Global kill-switch: `appearance.anim.durations.scale` multiplies every duration (`Anim.qml` reads `Tokens.anim.durations.*`, which are `token * scale`, `appearanceconfig.cpp:180-207`). The workspace shape animation applies it explicitly twice (`Workspace.qml:97`).
- What actually animates (non-exhaustive): panel offset+opacity (`Wrapper.qml:46-48`), bar width (`BarWrapper.qml:64-76`), blob deformation (spring), radius morphs (`ButtonBase.qml:84-92`), state-layer ripple (`StateLayer.qml:88-118`), text cross-fade on change (`StyledText.qml:18-31`), page switch = fade-out → swap → fade+slide-up with distance `padding.extraLarge` and direction from index delta (`modules/nexus/Pages.qml:64-101`), wallpaper transitions (below), `LazyListView` add/remove height (`Workspace.qml:78-84`).
- Spring physics for deformation (`plugin/src/Caelestia/Blobs/blobrect.hpp:94-96`, `blobrect.cpp:80-126`): `stiffness 200`, `damping 16`, `deformScale 0.0005`; stretch target `1 + min(speed*deformScale, 0.35)` capped at **35 %**, gated at `speed > 5 px/s`, angle-aligned to velocity, integrated implicitly to stay stable on frame drops (comment explains the `1/(1+c·dt)` choice).
- Wallpaper transitions: **27** named shaders in `plugin/src/Caelestia/Shaders/*.frag` enumerated in `enums.hpp:25-50` (`chromatic-bloom, crosswarp, ink-splash, heat-melt, voronoi-shatter, zoom-blur-pull, …`), driven by `components/widgets/WallpaperImpl.qml:12-104` with `duration * Tokens.anim.durations.scale`.
- Reduced motion: **none**. `grep -r "reducedMotion\|accessib\|prefers"` → 0 hits. The only lever is `anim.durations.scale` (set 0 to make everything instant), which is undocumented as an accessibility feature and unexposed in the GUI. `appearance.deformScale` is a second, separate lever for the jelly.
- Related but external: game mode writes `animations:enabled 0`, `decoration:blur:enabled 0`, `decoration:rounding 0`, `gaps *= 0` into Hyprland, not into the shell (`README.md:930-946`, `daemons/GameMode.qml`).

Inferences
- 500 ms panel opens with a 1.2-overshoot curve will read as "expensive" and slightly slow to a power user; the shell compensates by making *dismissal* use `Emphasized` (fast) while *appearance* uses the default expressive curve (`BarWrapper.qml:66-76`).
- Because content is matrix-transformed, deformation cannot be disabled per-component without breaking layout — so `reduced-motion` is genuinely hard to retrofit here. That is a design debt a reviewer should name.

### A6. Iconography & decorative language

- Icons: Material Symbols Rounded only, with variable `fill` 0/1 and `grade 25` used as state (`modules/nexus/navpane/NavLocations.qml:107-113`; `noFill: true` in the page registry for "Connected devices", `modules/nexus/PageRegistry.qml:47`). Sizes come from the icon font ramp, never literals.
- Decorative/identity props, all code-driven, none bitmap: SDF blob sheet, 27 wallpaper shaders, radial-gradient ripples, `Shape`-drawn morphing toggle icon (an X that becomes a check by moving 4 points, `components/controls/StyledSwitch.qml:63-120`), wavy sliders (`StyledSlider.qml:11-13`, `waveFrequency 6`), an animated SVG logo in About (`modules/nexus/common/AnimatedLogo.qml`).
- Playful assets used as *content*: `assets/bongocat.gif` (media placeholder), `assets/kurukuru.gif` (session), `assets/dino.png` (empty notifications) — referenced from `paths.*` defaults (`README.md:955-957`). These read as "cute" against an otherwise restrained system — a tonal inconsistency worth flagging.
- No stamps, barcodes, hazard stripes, grid overlays, corner brackets, or telemetry decals: the entire "HUD decor" vocabulary is absent by design.

### A7. How consistency is enforced

- One attached-property token object per item, screen-aware: `Tokens` (C++) is a `QQuickAttachedPropertyPropagator` that propagates the screen down the item tree and resolves `Config`/`Tokens` per monitor layer, warning when accessed without a screen (`plugin/src/Caelestia/Config/tokensattached.cpp:47-100`). Components read `Tokens.rounding.*`, `Tokens.spacing.*`, `Tokens.font.*`, `Colours.palette.*` — hard-coded hex is confined to `Colours.qml`'s fallback.
- One control kit on QtQuick Templates: `components/controls/` (ButtonBase, StyledSwitch, StyledSlider, StyledSpinBox, StyledTextField, Menu, SplitButton, SearchBar, StyledScrollBar, CircularIndicator/Progress, LoadingIndicator) + `components/containers/` (StyledWindow, StyledListView, StyledFlickable with vertical fade masks).
- One row kit for settings: `modules/nexus/common/{ToggleRow,StepperRow,SelectRow,TextFieldRow,SliderRow,NavRow,InfoRow,SectionHeader,ConnectedRect}` — every settings screen is composed of these, so row rhythm/typography cannot drift.
- i18n and units are centralized (`plugin/src/Caelestia/I18n/{Tr.qml,Units.qml}`), not per-widget.

Representative components to cite in a comparison
1. `components/StateLayer.qml` — ripple + radius inheritance from any parent (duck-typed `parent.radius`).
2. `components/controls/StyledSwitch.qml` — shape-drawn state icon, `implicitWidth = height*1.7`, pressed knob widens to `1.2×`.
3. `modules/drawers/ContentWindow.qml` — blob group + `PanelBg` + matrix-propagated panel transforms.
4. `modules/bar/components/workspaces/Workspace.qml` — M3 shape randomisation, LazyListView height animation.
5. `modules/nexus/common/ToggleRow.qml` — merged-card row with label/subtext columns.
6. `components/widgets/WallpaperImpl.qml` — shader transition with capture/`ShaderEffectSource`.

---

## B. Settings & configuration UX

### B1. Inventory of configuration surfaces (the answer to "is there a GUI?")

**Takeaway:** **Yes — there is a real GUI settings app (Nexus), and it is a proper window, not a JSON editor.** But it is a *device-and-appearance* settings app that exposes roughly a quarter of the shell's options; the other ~70 % live only in `~/.config/caelestia/shell.json` (and `shell-tokens.json`). So the honest characterisation is **"GUI for panels/connectivity, JSON for everything else"** — a hybrid, not JSON-first, and not GUI-complete.

Surface matrix
| Surface | Path / mechanism | Scope |
|---|---|---|
| JSON, main | `~/.config/caelestia/shell.json` (not created by default; omitted options use defaults) — `README.md:196-200` | all 371 properties |
| JSON, tokens | `~/.config/caelestia/shell-tokens.json` — `README.md:966-977`, `rootnodes.cpp` (`TokensSingleton`), behind a `> CAUTION … may change or be removed without notice` banner | radii/spacing/padding/font sizes/anim curves+durations/component sizes |
| JSON, per-monitor overlay | `~/.config/caelestia/monitors/<name>/shell.json` and `…/shell-tokens.json`, deep-merged over global | any non-`globalOnly` key |
| GUI | **Nexus** — a `FloatingWindow` (`modules/nexus/WindowFactory.qml:24-56`), title `"Nexus — <page>"`, min 800×500, height 0.7×screen, 16:9 | see B2/B8 |
| CLI | `caelestia shell …` IPC (`caelestia shell -s` lists), `caelestia scheme set`, `caelestia wallpaper -f/-r`, global shortcuts via Hyprland (`README.md:163-176`) | actions + scheme/wallpaper, not arbitrary keys |
| Declarative | Home Manager module `programs.caelestia.settings = { … }` generating the same JSON (`README.md:985-1010`) | all keys |
| Nix package | `caelestia-shell` / `-git` / `with-cli` (`README.md:29-64`) | — |

- Nexus is opened three ways: Hyprland global shortcut `nexus` (`daemons/Shortcuts.qml:18-22`), IPC `caelestia shell nexus open` (`daemons/Shortcuts.qml:139-146`, `target: "nexus"`), and the "settings" quick-toggle in the utilities panel (`modules/utilities/cards/Toggles.qml:112-121` — closes the panel, then `WindowFactory.create()`).
- It is a **separate toplevel window**, so it appears in the taskbar/window list and can be alt-tabbed; page changes retitle the window (`WindowFactory.qml:48`). That is a meaningfully different UX from shells that open settings as an in-shell overlay.

### B2. Nexus: navigation model, grouping, structure

- **Nav rail** (left, ≤600 px but usually `width/3`) with a **page registry** as the single source of truth: `modules/nexus/PageRegistry.qml` defines 11 entries with `{label, icon, description, category}` grouped into 5 categories: *appearance* (Wallpaper & style), *connectivity* (Network, Connected devices, Audio), *system* (Updates, Plugins), *shell* (Panels, Apps, Services, Language & region), *about* (About).
- Registry entries carry a one-line `description` ("Wallpaper, fonts, colours") rendered as the row's second line (`navpane/NavLocations.qml:120-129`). Category boundaries are visualised as *radius changes*, not dividers: first/last row of a category get `rounding.extraLarge` (28), mid-rows `extraSmall` (4), the current page `extraLargeIncreased` (32) — i.e. the nav list is itself a merged card stack with a pill highlight (`NavLocations.qml:47-53`).
- **Two-level depth only**: top page → sub-page stack (`NexusState.subPageIdxStack`, `openSubPage/closeSubPage`, `modules/nexus/NexusState.qml:6,20-30`), back button injected by `PageBase` when `isSubPage` (`modules/nexus/common/PageBase.qml:26-42`). Deepest observed: Panels → Taskbar → Bar Workspaces/Clock/… (index 6–10 in `PageCompRegistry.qml:120-140`). Hierarchy is expressed by *index into a flat stack*, so ordering is positional and fragile — adding a page renumbers every sub-page reference (`onClicked: root.nState.openSubPage(6)` in `TaskbarPanel.qml:74`).
- Page content is grouped by `SectionHeader` ("Behaviour", "Components", "Scroll actions", "Fuzzy search", …) with rows merged into one card per section via `first`/`last` flags (`modules/nexus/pages/panels/TaskbarPanel.qml:20-100`).
- Pages load asynchronously through `Component.incubateObject` and switch with a fade + 32 px directional slide, direction computed from `currentPageIdx > lastPageIdx` (`modules/nexus/Pages.qml:14-101`).
- Two registry entries are **placeholders**: "Updates" and "Plugins" map to `PlaceholderComp` ("Page under construction") — `PageCompRegistry.qml:97-105`, and `AboutPage` hard-codes `pluginCount: 0` with the comment *"Plugin support is not wired up yet"* (`AboutPage.qml:12-13`).

### B3. Search — declared but dead

- `modules/nexus/NavPane.qml:17-41` renders a `SearchBar` with placeholder **"Search settings"** and binds `nState.searchOpen = searchField.text.length > 0`.
- `searchOpen` is **never read anywhere**: `grep -rn "searchOpen" modules/nexus/` returns exactly two hits — the declaration (`NexusState.qml:11`) and the binding (`NavPane.qml:39`). No filtering of `PageRegistry`, no option index, no result list.
- **Verdict: the single most prominent affordance in the settings app is non-functional.** This is the sharpest, most citable weakness in the whole review. It also explains why option discovery depends on the JSON reference: the UI promises a searchable settings surface and delivers a no-op field.

### B4. Live preview & feedback

Strengths
- **Apply-on-change, no OK/Cancel/Apply button anywhere.** Every row writes straight to the config object (`onToggled: GlobalConfig.bar.persistent = checked`), and the shell reacts live. This is the correct model for a shell and matches the "never restart" philosophy.
- **Wallpaper palette preview**: `Wallpapers.preview()` sets `Colours.showPreview` and regenerates colours from the hovered/selected wallpaper; in the launcher's wallpaper list, moving the selection retints the entire shell in real time (`services/Wallpapers.qml:41-63, 88-110`; consumer `modules/launcher/WallpaperList.qml:57-61`, lock on commit at `modules/launcher/Content.qml:69`).
- Unit-aware live readouts: the transparency row shows `Base %1, layers %2` as its subtext (`WallpaperAndStyle.qml:118-124`); GPU row subtext shows the *detected* GPU name (`ServicesPage.qml:212`); Panels page subtexts summarise state ("Always visible" / "Reveal on hover" / "Reveal on drag", `PanelsPage.qml:32`).
- Failure feedback is proactive: load success/issues/failure and save failure each raise a toast (`rootnodes.cpp:14-67`), and an all-options toggle exists (`utilities.toasts.configLoaded`).

Weaknesses
- The preview lives in the **wrong surface**: the launcher's wallpaper list previews the palette; Nexus's own "Wallpapers" page (`modules/nexus/pages/wallandstyle/WallpaperSelect.qml`) applies immediately with **no hover preview**, and its "Colours" destination is a stub (below). So the richer colour UX is behind a keystroke the user must already know.
- Diagnostics are **transient toasts only**. `RootNode::diagnostics()` returns a list of `{type, option, message}` (`plugin/src/Caelestia/Settings/common.hpp:60-78`) but no page renders it; once the toast fades, "Config loaded with 3 issues" is unrecoverable without a log.
- No preview of destructive/scary options (idle timeouts, session commands, face-auth provider) — they apply instantly.

### B5. Defaults, reset, validation, persistence

Persistence (strong)
- `SettingsFile` (`plugin/src/Caelestia/Settings/settingsfile.cpp`): save debounce **500 ms** (`setInterval(500); // Save at most once every 500ms`, line 41), load debounce **50 ms** to coalesce watcher events, `QSaveFile` atomic writes, **3 load retries** on parse errors with the explicit reasoning *"Likely a partial write"* (lines 29-33, 92-105), watcher on **both file and directory** so that creating `shell.json` later is picked up (`initWatcher()`, lines 76-90), and `writeNow()` in the destructor so a crash-free exit never loses the last edit.
- Sparse write-back: `ObjectNode::toJson(sparse=true)` only emits keys in `m_overrides` (`objectnode.cpp:54-84`), so the shell never rewrites defaults into the file. This is the right call for a schema that evolves.

Schema & validation (strong)
- The schema is generated from C++ `Q_PROPERTY` metadata: `Schema::build(metaObject, baseOffset)` → `Descriptor{key, type, metaIndex, isNode, defaultValue, globalOnly, allowedTypes, codec}` (`plugin/src/Caelestia/Settings/schema.hpp:36-71`). Types are real `QMetaType`s; unions are declared with `allowedTypes = settings::unionTypes<QString, QStringList>()` (e.g. `general.idle.idleAction`, `generalconfig.hpp:34`).
- Decode failures produce typed `Diagnostic`s (`UnknownOption | GlobalOption | TypeMismatch | InvalidValue`) and the offending value is **quarantined**, then re-emitted on save — so a typo is *preserved, not deleted*, while the rest of the file still loads (`objectnode.cpp:85-165`, `quarantine.hpp`).
- Global-only keys written into a per-monitor overlay are rejected with a diagnostic rather than silently ignored (`rejectGlobalSync`, `warnGlobalSync`).
- Non-schema validation exists at the widget layer: `TextFieldRow.validate` regex + `errorText` that replaces the subtext in `m3error` (`modules/nexus/common/TextFieldRow.qml:15-16,60-71`), used for `launcher.actionPrefix` with `/^[^a-zA-Z0-9\s]$/` and `maximumLength: 1` (`LauncherPanel.qml:45-62`); `StepperRow` clamps via `from/to/stepSize` + `StyledSpinBox`.
- Missing keys are *not* migrated — they simply fall back to defaults (`resetUnvisited`, `objectnode.cpp:167-190`). There is **no schema version field and no migration code** (`grep -rn "version\|migrat" plugin/src/Caelestia/Settings/` → one unrelated comment). This is acceptable *because* writes are sparse and defaults are per-key: old files keep working across releases.

Reset (weak)
- `resetOption(key)` / `resetToDefaults()` exist and are correct — they reset to the fallback (per-monitor) value or the default, with a dedicated `WriteOrigin::QmlReset` (`plugin/src/Caelestia/Config/objectnode.cpp:11-38`).
- **No UI exposes it.** Only `services/VPN.qml:107` calls it (to drop a VPN provider override). The launcher prefix field carries a TODO admitting the gap: *"TODO: replace with GlobalConfig.launcher.resetOption("actionPrefix") on empty commit when reset is fixed"* (`LauncherPanel.qml:56`). There is no per-row ↺, no "Reset section", no "Reset all", and no "Open config file" affordance in About.

### B6. Naming, units, discoverability

Naming — mixed
- Good, self-describing: `bar.persistent`, `bar.showOnHover`, `bar.dragThreshold`, `launcher.maxShown`, `notifs.defaultExpireTimeout`, `launcher.useFuzzy.{apps,actions,schemes,variants,wallpapers}`, `utilities.toasts.nowPlaying`.
- Ambiguous or unit-less: `bar.workspaces.shown` (count of pills, not "visible"), `launcher.maxWallpapers` vs `maxShown`, `general.idle.timeouts[].timeout` (seconds, never stated), `border.smoothing` (px of fillet radius), `appearance.deformScale` (a 1e-4-ish multiplier), `nexus.wallpapersPerRow`, `mediaGifSpeedAdjustment: 300`.
- Inconsistent encodings for the same concept: `notifs.fullscreen` is an **int enum** (`0/1`, order-defined by `enums.hpp:18`) while `utilities.toasts.fullscreen` is a **string** `"off" | "important" | "all"` (`utilitiesconfig.hpp:14`, values at `NotificationsPage.qml:33`). A JSON author has to know both.
- Enums are ints in JSON across the board (`wallpaperTransition`, `lyricsBackend`, `gpuType`, `clockFormat`, `dataUnits`, `TemperatureUnit`, `BarWorkspaceDisplay`, `BarWorkspaceCapitalisation`) — the file says `"wallpaperTransition": 14` where the shader is `InkwellDrop`. This is the worst readability regression of an otherwise well-typed schema.
- Units in the GUI are handled well where they exist: ms stored / seconds displayed with explicit round-tripping, and translator comments marking "ms"/"seconds" (`ServicesPage.qml:78-110`).
- The token file is *self-documenting by name only* while the README explicitly warns it may be "changed or removed without notice" — a contradiction that pushes cautious users away from the very file that controls density.

Non-author discoverability
- Primary path is the **1076-line README**, which contains a full example config, an explicit warning *not* to copy it ("options or their default values may change across updates, resulting in a stale config"), and a table of per-monitor **ignored** options (`README.md:200-235,240-247`). Documentation quality is high; it is still a document, not an interface.
- There is no `--print-defaults`, no JSON-schema export, no shell completion for keys, no in-app option browser, and no "documentation" link from Nexus.
- The launcher is a partial discovery path for *actions* (`>scheme`, `>variant`, `>wallpaper` prefixes; `launcher.actionPrefix` default `>`), including a beautifully written scheme-variant catalogue with per-variant prose ("A playful theme - the seed colour's hue does not appear in the theme", `modules/launcher/services/M3Variants.qml:14-60`) — but that is a launcher feature, not settings.

### B7. Destructive-action guards

- One explicit guard: `launcher.enableDangerousActions` (default **false**) gates shutdown/logout actions, with GUI copy *"Allow actions that shut down or log out"* (`LauncherPanel.qml:108-117`).
- Session commands are data, not fixed strings: `session.commands.{logout,shutdown,hibernate,reboot}` are `QStringList`s (argv, no shell), and icons are configurable (`sessionconfig.hpp:15-36`) — good for overriding `systemctl` vs `loginctl`.
- Lock auth is configurable (fprint and face-auth providers Howdy/Visage, max tries) — all JSON-only, none guarded, none confirmable (`lockconfig.hpp`).
- **No confirmation, undo, or auto-revert anywhere.** Toggling "Persistent" off, or setting a 5 s idle timeout, applies immediately and silently. A reviewer comparing against a shell with "apply with 8 s auto-revert" (`[LAYOUT UPDATED // AUTO-REVERT IN 08s]`) should score this as a missing safety layer.

### B8. Coverage: what the GUI actually exposes

Counted from `grep "GlobalConfig." modules/nexus` vs the schema (~371 properties, 125 of which are internal size/anim tokens). ≈**100 distinct option paths** are writable from Nexus.

| Section | Declared | In Nexus | Notable JSON-only gaps |
|---|---|---|---|
| `bar.*` | 40 | ~30 | `tray.hiddenIcons`, `workspaces.workspaceIcons/specialWorkspaceIcons/ignoredTags`, `excludedScreens`, `entries` order |
| `dashboard.*` | 16 | 14 | `mediaUpdateInterval`/`resourceUpdateInterval` moved to Services page |
| `launcher.*` | 22 | 12 | `actions`, `specialPrefix`, `favouriteApps`, `hiddenApps` (partly via Apps page) |
| `notifs.*` | 9 | 5 | `clearThreshold`, `expandThreshold`, `actionOnClick`, `fullscreenExpireTimeout` |
| `services.*` | 15 | 11 | `playerAliases`, `weatherLocation` (page says "coming soon") |
| `utilities.*` | 27 | ~14 | `gameMode.options` (whole Hyprland override map), `vpn.provider` list |
| `general.*` | 25 | 4 (apps only) | `idle.*` (timeouts/actions/inhibit), `battery.warnLevels`, `logo`, `language`, `showOverFullscreen` |
| `appearance.*` | 18 | 1 (`transparency.enabled`) | `deformScale`, `rounding/spacing/padding.scale`, entire `font.*`, `anim.*` |
| `background.*` | 19 | 2 | `wallpaperTransition` (27 shaders!), `desktopClock.*`, `visualiser.*` |
| `lock.*` | 11 | **0** | everything |
| `osd.*` | 4 | **0** | everything |
| `session.*` | 11 | **0** | everything |
| `border.*` | 3 | **0** | thickness/rounding/smoothing |
| `paths.*` | 6 | **0** | wallpaperDir, lyricsDir, gifs, face |
| `nexus.*` | 3 | 2 | `wallpapersPerRow` |

Structural reading: **100 % of "which panel is on / what's in the taskbar" is GUI; ~0 % of "how does it look, how does it move, how does it lock" is.**

### B9. Strengths (with evidence)

1. **A real schema, not a JSON blob** — descriptors from QMetaObject, typed codecs, per-key diagnostics, union types (`schema.hpp`, `objectnode.cpp`). This is better than most Wayland shells and better than many GTK apps.
2. **Quarantine, not destruction** — unknown/mistyped keys survive a round-trip (`Quarantine::apply` in `toJson`), so a user's typo or a future option is never silently deleted.
3. **Per-monitor overlays with explicit `globalOnly` semantics** and a README table of what is ignored per monitor — a genuinely rare feature, and the failure mode (silently ignored key) is documented rather than hidden (`rootnodes.hpp`, `README.md:210-235`).
4. **Robust persistence**: 500 ms debounce, 50 ms coalesce, atomic `QSaveFile`, 3 retries for partial writes, dir+file watching, flush on destruction (`settingsfile.cpp`).
5. **Sparse writes + defaults per key = no migration burden**; old configs keep working and the file stays small.
6. **Apply-instantly UI with per-row help**: every row has a subtext sentence, units are disambiguated, and steppers clamp rather than validate-and-reject.
7. **Merged-card visual grouping** (`ConnectedRect` + `first/last`) makes a long settings list scannable without dividers — the same blob language as the shell, so settings feel native.
8. **Nexus is a proper window** with a real title that tracks the page, min size, and page-transition motion — it behaves like an app, not a popup.
9. **i18n is first-class** (`Tr.tr` everywhere with translator intents; `Units.qml` for locale-derived 12/24 h, °C/°F/K, binary/decimal).
10. **Home Manager module** lets Nix users declare the same JSON (`README.md:985+`).

### B10. Weaknesses (concrete, prioritised)

1. **Dead search box.** `SearchBar` "Search settings" sets `NexusState.searchOpen`; nothing consumes it (`NavPane.qml:17-41` vs `NexusState.qml:11`). Prominent, central, and inert — the worst possible place for a no-op.
2. **Stub pages inside a shipped settings app**: "Updates" and "Plugins" (`PageCompRegistry.qml:97-105` + `PlaceholderComp`), plus "Colours" — the destination of the primary "Colours" button on the Wallpaper & style page — which is literally *"Page under construction / will be available in a future update"* (`modules/nexus/pages/wallandstyle/ColourSelect.qml:22-46`, invoked from `WallpaperAndStyle.qml:108-118`). And "Location picker coming soon" (`LanguageAndRegion.qml:120-155`).
3. **No reset to defaults in the UI** despite a working C++ API and a TODO in the code acknowledging it (`objectnode.cpp:11-38`, `LauncherPanel.qml:56`). Combined with sparse writes, a user cannot undo an experiment except by editing JSON.
4. **No "open config" / "edit JSON" / "diagnostics" surface.** About shows versions only (`AboutPage.qml`). A user who reads a toast "Config loaded with 2 issues" has nowhere to go.
5. **The most expressive features are unreachable from the GUI**: 27 wallpaper transitions, animation curves/durations/scale, rounding/spacing/padding scales, full font system, `deformScale`, screen border, lock (incl. face auth), OSD, session, desktop clock, visualiser. For a shell whose identity *is* motion and shape, shipping zero motion/shape controls in the settings app is the central design contradiction.
6. **Int-encoded enums in JSON** (`"wallpaperTransition": 14`, `"notifs.fullscreen": 1`) and **two encodings for the same concept** (int vs `"off"/"important"/"all"`). Hostile to hand-editing, brittle to enum reordering.
7. **Sub-page addressing by array index** (`openSubPage(6)` … `openSubPage(10)`) couples every "go to page" call to the order of `PageCompRegistry`; reordering pages silently rewires navigation.
8. **Diagnostics are toast-only** — no persistent, filterable issue list, no jump-to-offending-key.
9. **No contrast/accessibility safeguards** anywhere (no WCAG check, no reduced-motion, no high-contrast scheme, no font-size accessibility ramp beyond the global `font.scale`). Combined with wallpaper-derived palettes, this is the biggest correctness risk for a real user.
10. **`shell-tokens.json` is advertised as unstable** ("may change or be removed without notice") while being the only route to density/font control — it discourages exactly the users who need it.
11. Naming incoherence in the public token schema: `fontSize.small (11)` < `fontSize.smaller (12)`.
12. No per-monitor *GUI*: the overlay feature is JSON-only, and Nexus always edits the **global** layer (`GlobalConfig.*`), so a multi-monitor user cannot express per-screen intent from the UI at all.

### B11. What "JSON-first with a GUI patch" costs

- **Discovery cost:** the GUI's coverage is skewed to toggles, so a new user learns "settings = Nexus" and then hits a wall the moment they want to change spacing, borders, or lock behaviour. The README is the real settings app; Nexus is a shortcut for the easy 25 %.
- **Trust cost:** a prominent dead search field plus two stub top-level pages plus a stub "Colours" page read as "unfinished", even though the underlying config engine is the most rigorous part of the codebase. The engineering quality and the perceived completeness are inverted.
- **Safety cost:** instant-apply + no reset + no undo + no auto-revert + transient diagnostics = a user can degrade their shell with one click and has no in-product path back.
- **Accessibility cost:** wallpaper-derived colour + no contrast checking + no reduced-motion = the shell's beauty is load-bearing on assumptions it never verifies.
- **Counterweight:** the JSON+CLI+tokens+overlays+H-M stack means a power user can express *anything*, reproducibly, in version control. This is a "pro tool with a friendly front door", not a toy. If the review is scoring "configurability depth", caelestia wins; if it is scoring "settings as a designed product", it loses to shells that expose appearance/motion in-app.

---

## C. Quick comparison hooks (for the design director)

- **Density:** 60 px right rail, 12 px gaps, 57 px launcher rows, 430 px panels, 40 px body-medium type — "roomy", not "cockpit".
- **Signature:** continuous SDF blob sheet + velocity-stretched panels (content included) + M3 Expressive 350–650 ms spatial motion + randomised M3 workspace shapes.
- **Colour:** 100 % wallpaper-derived M3, ~70 roles, luminance-compensated translucency, zero manual palette.
- **Shape:** 9-step radius scale + `full`; radius morph on press/check; right angle never appears except in text.
- **Strokes/decals:** none — no hairlines-as-style, no brackets, no stripes, no grids. Contrast this explicitly against a brutalist/HUD shell.
- **Settings:** a genuine windowed settings app (11 pages, 2-level stack, merged-card rows, per-row help, apply-instantly), covering ~25 % of a 371-property typed schema; JSON/tokens/per-monitor/H-M for the rest; **no working search, no reset, no motion/appearance controls**.

## D. Unknowns / not verifiable from this clone

- Rendered contrast ratios and actual perceived type sizes (no screenshots; would need to run the shell).
- Whether `deformScale`-driven content stretching is as legible in motion as it reads in code (spring 200/16, 35 % cap is aggressive).
- Exact IPC/CLI surface breadth (`caelestia shell -s` output is generated by the installed CLI, not in this repo; `README.md` only shows `mpris getActive trackTitle`).
- Whether the `M3Shapes` library's shape set renders as expected at 40 px (external `qt6-m3shapes-git` dependency, not vendored).
- Whether `PageRegistry`'s commented-out "Display" page and `plugins`/`updates` stubs are near-term roadmap or abandoned.
- Per-monitor GUI support: `GlobalConfig` writes suggest none, but a "current monitor" toggle could exist outside the files read here — no such code found.
