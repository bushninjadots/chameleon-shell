# Desktop widget visuals and compatibility plan

19 December 2026 · Chameleon · Proposed implementation · Beads chameleon-3odz

## The promise to the user

Choose **what the widget shows** with Layout and **how it looks** with Visual. A GitHub heatmap can use Stencil, keep Prism colors, run without motion and float directly on the wallpaper. Switching to Halftone changes its marks. The selected dates, size, position, opacity, data source and actions stay put.

Every visual must have a usable rendering on every desktop widget and layout. Layouts are specific to their data. A calendar can look like a technical instrument while retaining its dates and navigation. It should never need a music stream to do so.

**Frameless means fully transparent outside the content.** No plate, veil, scrim, shadow, enclosing border, gradient wash, blur or ambient backdrop, even on a busy wallpaper. Opacity is the user's fill setting. Remember it while frameless and restore it exactly when the user chooses a filled mode. Never raise it for contrast. Edit handles appear only during editing.

## What exists today

The inventory comes from `services/widgets/WidgetLayoutMath.js`. Six types expose 26 named layouts. Six others have a single implicit layout. Use all 32 as the compatibility baseline. Retain the saved identifiers, including when a label changes.

| Widget | Existing layouts | Proposed integration and behavior to preserve |
|---|---|---|
| Clock | orb, editorial, analog, split, dotmatrix, vertical | Extend Orb with orbital rings, Split with mechanical flaps and Editorial with poster typography. Add liquid numerals. Preserve date, battery and pointer response. |
| GitHub | heatmap, skyline, compact | Reuse Skyline for pixel skyline. Add constellation, fingerprint and circular calendar. Keep chronological order, day lookup, contribution levels and refresh. |
| System activity (sysactivity) | heatmap, coding, rhythm | Add topographic contours, radial activity and waveform landscape. Map time to position and activity to height or density. Retain time labels and daily totals. |
| Git Info (gitinfo) | focus, radar | Retain Focus and Radar. Style branch labels, change marks and radar ticks. Preserve repository switching, dirty state and actions. |
| Weather | forecast, compact | Add line illustration, atmosphere and astronomical orbit. Use actual conditions. Show sun position only with valid location and time data. Preserve warnings and units. |
| Visualizer | radial, horizon, strands, waves, bars, mirror, led, spikes, dots, scope | Share radial spectrum and liquid waveform drawing with Media. Preserve channel order, sensitivity and stopped state. |
| Media | implicit | Keep current player. Add vinyl, magnetic tape, circular spectrum and liquid waveform. Preserve artwork, metadata, transport and seeking. Use progress when spectrum data is unavailable and label it as progress. |
| Notes | implicit | Add floating typography, handwritten treatment and terminal transcript. Use drawn pen strokes for the handwritten character and retain JetBrains Mono for readable, selectable copy. Preserve completion, pinning and opening. |
| Telemetry | implicit | Add mechanical gauges, DNA helix and concentric rings. Keep units, labels, warnings and unavailable states. Identify both helix series explicitly. |
| Agents (herdr) | implicit | Style status marks, names and activity trails. Preserve agent identity, urgency, counts and jump actions. |
| Calendar | implicit, shared Bento card | Style dates, selection and event marks. Preserve month navigation, today and agenda actions. |
| Workspaces | implicit, shared Bento card | Style workspace numbers, occupancy and active marks. Preserve monitor scope and switching. |

## Ten visuals plus the existing appearance

Ship **Original** as the default. Each additional visual has a recognizable static form at minimum size. Apply the same design rules to digits, charts, lists and icons. Decorative effects stay inside the marks themselves.

| Visual | Text and icons | Charts and data marks | Reduced motion, small size or software rendering |
|---|---|---|---|
| Inkform | Tapered underlines and ink contours | Flowing paths that react to the pointer | Static tapered paths |
| Stencil | Bold numerals with cutouts in large glyphs | Interrupted bars and solid ticks | Bold labels and split ticks |
| Technical | Tabular labels and small registration ticks | Scales, crosshairs and measured lines | Major ticks only |
| Halftone | Dot-built display numerals, solid small text | Dot size and density encode values | One distinct dot size per level |
| Holographic | Offset spectral edges on large glyphs | Two-tone traces with a solid core | Crisp paired strokes, no glow |
| Editorial | Prominent value, compact caption | Asymmetric emphasis on the key series | Single clear hierarchy |
| Wireframe | Outline display glyphs, solid captions | Open markers and fine contours | Pixel-aligned lines and solid active mark |
| Liquid Chrome | Clipped reflective bands inside large glyphs | Highlight bands inside bars and curves | Fixed two-stop highlight |
| Brutalist | Heavy type and tight alignment | Chunky steps and high-contrast blocks | Fewer, larger steps |
| Particle | Point clusters around key values | Sampled points follow the data | Bounded stationary clusters |

Use Theme typography, Matugen tokens and semantic roles throughout. Mono retains luminance differences and shape cues. Signal remains reserved for focus and selection. Preserve nominal and warning meanings, including warning stripes and [!]. Decorative patterns never imitate alerts. Keep readable text and accessible names underneath stylized display glyphs.

## Independent controls and saved state

| Control | Proposed behavior |
|---|---|
| Layout | Keep the existing widget-specific `style` field. Name the control Layout to distinguish it from Visual. Keep saved sizes. Offer suggested dimensions as an explicit Fit action. |
| Visual | Add `visual` with stable values original, inkform, stencil, technical, halftone, holographic, editorial, wireframe, liquid-chrome, brutalist and particle. Clock Layout Editorial and Visual Editorial remain independent. |
| Color | Preserve `tone` values prism, signal and mono. Resolve readable foregrounds after the chosen tone. |
| Fill and opacity | Preserve glass, tinted, solid and frameless. Keep the existing normalized opacity, including zero. Show the saved value as inactive for frameless. |
| Typography | Add `typeScale` with inherit, compact, standard and prominent. Use existing Theme sizes and weights. Keep units readable and prevent clipped labels. |
| Motion | Add `motion` with inherit, off, subtle and full. System reduced motion always wins. A paused visual still updates its data. |
| Detail | Add `detail` with auto, low and high. Cap decoration to available space and renderer capabilities. Never drop primary data to retain an effect. |

Missing fields resolve to Original, inherit, inherit and auto respectively. Resolve unknown values safely without rewriting stored data on load. Preserve the existing default style for empty strings. Avoid a migration that rewrites all widgets.

Use the existing editor for a compact preview picker. Offer per-widget changes first and an explicit **Apply visual to this display** action. Reset Visual affects only that field. Preview on the real wallpaper with the current data and selected fill. Keep a draft in memory, commit once on Apply, and discard on Escape, focus dismissal, output removal or profile switch. Show only visible previews and freeze inactive examples. No preview may invoke a widget action or start a second data subscription.

## Implementation waves

### 1. Restore transparency and establish the baseline

Inspect `modules/widgets/WidgetFrame.qml`, `services/theme/Contrast.js`, `WallZonesService.qml` and every face. The current frame can draw a RectangularShadow from framelessPlan. Remove the veil and stop estimating contrast against its color. Retain rectangle sampling and foreground adaptation. Audit nested cards, clock faces, glass sheen and hover effects for hidden fills. Keep genuine content such as album art, chart cells and buttons.

Use the sampled wallpaper beneath each widget and the actual chosen fill alpha. For mixed luminance, sample smaller text and chart regions, choose light or dark ink locally and use a thin glyph contour only where necessary. Never promise a single color can meet contrast on arbitrary mixed pixels. Target 4.5:1 for text and 3:1 for meaningful graphics. Distinguish heatmap levels by geometry as well as color. Recompute on wallpaper, geometry, monitor or theme changes without idle polling.

**Exit gate** Compare rendered pixels outside the content mask with the original wallpaper. Require zero added alpha in frameless mode, including on hover. Check red, black, white, split and detailed wallpapers. Verify glass at zero and low opacity, then switch away and back. Save baseline screenshots for all existing layouts.

### 2. Establish the data model and one working example

Keep the catalog and layout identifiers in WidgetLayoutMath.js. Add a pure visual resolver beside it for defaults, allowed values, capabilities and compact variants. Extend add, update, preset and restore paths. Route edits by output and widget ID through `services/WidgetLayoutService.qml`. Keep `hud.desktopWidgets` and `hud.codingWidgets` separate. Preserve Minimal, Creator, Cockpit and Coding presets, including automatic Coding transitions. Do not copy one display's choices into another.

Extract a small shared foreground and visual context from WidgetFrame before adding controls. Pass it through both the native widget loader and the Bento card loader. Use optional bindings on shared cards so opening Control Center outside the desktop stays unchanged. Keep rendering separate from data ownership. A visual change must leave the loaded widget, focus, subscriptions and interactions alive.

Prove the design with Stencil and Halftone on the clock, GitHub heatmap and Calendar. This covers display text, dense data and the shared-card route. Verify a visual-only patch cannot change any sibling setting, geometry or other widget. Reopen the shell and verify persistence.

### 3. Cover every existing layout and entry point

Build reusable QML marks for labels, ticks, dots, outlines, bars and paths under `modules/widgets/`. Add the static versions of all ten visuals first. Route every face through the shared context, including nested clock and visualizer loaders. Use a solid readable mark as the last fallback. Keep pointer handling on the existing controls and decorative items outside the input path.

Connect the editor, `modules/customizer/StyleTab.qml`, `modules/launcher/LauncherProviders.qml` and the existing widgets IPC target to one resolver. Preserve old style commands and validate new visual commands before writing. A bulk visual change only patches existing widgets on the chosen output. An empty display stays empty. Verify keyboard navigation, focus restoration, preview cancellation and repeated switching.

### 4. Add the new data layouts in small groups

First extend Clock, Notes and Telemetry. Next add GitHub and System activity layouts. Then add Weather, Media and Visualizer layouts. Reuse existing faces where the table identifies overlap. Give genuinely new layouts independent identifiers, default and minimum sizes, routing and hit tests. Keep all data transformations in pure helpers beside their owners.

For each group, test every new layout against all ten visuals and Original before starting the next. At small sizes simplify ornament, then reduce secondary detail, then use an equivalent compact representation with the selected layout retained. Indicate the compact rendering in the picker. Missing data gets a clear unavailable or empty state. No synthetic live readings.

### 5. Add optional motion and polish

Start with pointer response and data transitions. Add shader effects only after the static versions pass. Use existing Qt Quick primitives, Theme.animMs and compiled shaders where needed. Gate timers, frame callbacks, spectrum demand and shader updates on visibility, activity and motion policy. Avoid continuous decorative motion at rest. Cap particle counts by area and reuse geometry. Keep previews static unless explicitly active.

Use an isolated Quickshell instance for interactive checks. Compare idle CPU, wakeups and frame times with Original on the same display and data. Reject recurring idle work or regressions in input responsiveness. Verify software rendering, missing shaders, reduced motion and disabled effects all keep the user's selected visual and produce readable static content.

## Release evidence and rollback

- Generate the matrix from the registry. The baseline is 32 layouts × 11 visuals × 4 fills × 3 tones = **4,224 combinations**. Exercise all combinations in resolver tests and render each with representative content in an isolated harness. Recalculate as layouts land.
- Rotate minimum, default and maximum sizes, dark and light palettes, wallpaper samples, opacity endpoints, motion modes, renderer paths and display scales across those cases. Add targeted tests for difficult combinations. Include long labels, empty data, disconnected devices, duplicate widgets, monitor removal and profile changes.
- Extend `tools/desktop-widgets-check.mjs` and `tools/contrast-check.mjs`. Verify old state round trips, field isolation, zero alpha, readable accents, monotonic data levels, warnings, failures and fallback selection. Check QML file limits, lint, shader builds where applicable and runtime logs after each wave.
- Review real screenshots at native resolution. Recheck the saturated red wallpaper with Clock, GitHub, Activity, Git Info, Agents and Notes simultaneously. Verify actions, drag, resize and keyboard operation on both native and shared cards. Never exercise keyboard-grabbing panels on the user's live session.
- Ship a visual only after every supported layout has a reviewed static rendering. If an effect fails, use its static form. If a visual cannot load, resolve to Original for that session, preserve the saved choice and expose a diagnostic. Roll back each wave independently without resetting the user's layout.

The first useful release is transparent, adaptive widgets with independently selectable static visuals across all existing layouts. New layouts and accelerated effects can follow without forcing a configuration change.
