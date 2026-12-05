# HyprFM knowledge layer — UX and theme contract

Status: planning (docs only, no code). Task HYPRFM-UX under HYPRFM-KNOWLEDGE.
Scope: a local knowledge layer like Phials, with no plugins and no remote access:
- custom properties (text / date / status / rating), tags and ratings
- saved views (filters / sort / columns)
- a Markdown Page per file
- board, calendar and gallery views
- richer metadata

Every new surface must be fully themeable through HyprFM's TOML themes.

Grounded in the source at `21dcdc3`. Files referenced:
- `src/services/themeloader.cpp`
- `src/qml/theme/Theme.qml`
- `src/qml/components/QuillThemeBinding.qml`
- `src/qml/components/QuickPreview.qml`
- `src/qml/components/FilterPanel.qml`
- `src/qml/views/*`
- `src/services/configmanager.*`
- `src/services/metadataextractor.h`
- `themes/*.toml`

Mode: Operate. People come here to finish a task (find, sort, annotate files), so scanability, keyboard speed and consistency with the existing grid / detailed / miller views matter more than expression.

---

## 0. Context and assumptions

| Item | Value (assumed where marked) |
|---|---|
| Platform | Linux desktop, Hyprland/Wayland. Qt 6 QML. Ships as an AppImage (the user runs 0.7.1) and as Flatpak / AUR / Nix. |
| Screen | Rectangular window that tiles from about 480 px wide up to full 4K. Layouts must collapse below 720 px (the inspector closes and the views bar scrolls). |
| Design system | HyprFM `Theme` singleton (12 colour roles plus radius/spacing/font/animation tokens), bridged into Quill (`Q.Theme`). No Qt Quick Controls style. |
| Viewing distance | Desk, about 60 cm. Body text is `Theme.fontNormal` (point-based, follows the system font). |
| Input | Keyboard first, then mouse and touchpad. No touch-only actions. Every shortcut is rebindable through the existing `[shortcuts]` config. |
| Locale | Dates and numbers through `QLocale` (assumed). Mirroring for right-to-left languages is not used today, but no new layout should hardcode `x`. |

---

## 1. Information architecture

The layer adds **one panel, one bar, one editor and three view modes**. Nothing becomes a new window.

```
Main window
├─ Toolbar / Breadcrumb                 (existing)
├─ Saved-views bar            NEW       a strip of view chips under the breadcrumb
├─ Content
│   ├─ File view                        grid · detailed · miller (existing) + board · calendar · gallery (NEW)
│   └─ Inspector dock         NEW       right side: tags · rating · properties · page excerpt · metadata · file info
├─ Page editor                NEW       opens in the inspector's place (wide) or as a tab-like overlay (narrow)
├─ Quick Preview (Space)                existing overlay + Tags/Rating/Status rows + a Page tab
└─ Status bar                           existing + index progress / read-only notice
```

Ownership rules:
- **The inspector is the single place to edit.** Quick Preview, the board, the calendar and the gallery show values and offer fast keys. A full edit goes through the inspector, so each typed editor exists only once.
- **A saved view is just a stored state of the existing view**: path scope, filters, sort, mode, columns and group-by. It is not a new type of place. The sidebar is unchanged; views live next to the content they filter.
- **Remote, trash and archive paths** (`isRemoteUri`, `trash:///`, archive browsing) show knowledge **read-only, with an explanation**. Nothing is written there: no remote access, and no write paths that could fail halfway.

---

## 2. Surfaces and flows

### 2.1 Inspector (properties panel)

Toggle: **Ctrl+I** (currently free). It is a dock on the right edge, resizable, and its width persists in `session.json`. When the window is under 720 px it becomes an overlay sheet instead of a dock.

Section order (most used first; each section is a Quill `Collapsible` whose open/closed state persists):
1. **Header**: icon or thumbnail, name (F2 renames, as today), kind and size.
2. **Tags**: a chip input.
3. **Rating**: 0 to 5.
4. **Status**: one value from the folder's schema.
5. **Properties**: typed key/value rows, plus a **+ Property** button.
6. **Page**: the first 6 lines of the rendered page excerpt, with **Open page** (Ctrl+Shift+P) and **New page** buttons.
7. **Metadata**: what `MetadataExtractor::extract` already returns (EXIF, audio tags, video, PDF). These rows are read-only and can be copied, and **Promote** turns one into a property (for example EXIF date → "Shot on").
8. **File info**: path, dates, permissions and git status (existing data).

Typed editors (one component per type, shared by every surface):

| Type | Display | Edit | Keys |
|---|---|---|---|
| Text | Single line, elided, full value in a tooltip **and** in the accessible name | `TextField`. Shift+Enter makes it multi-line (grows to 6 lines, then scrolls). | Enter commits, Esc reverts, Tab moves to the next row |
| Date | `QLocale` short date, plus a relative hint ("in 3 days") in `subtext` | Text field that accepts typed dates (locale format, ISO, "today", "+3d"), with a calendar popover on Alt+Down | Up/Down = ±1 day, PageUp/PageDown = ±1 month |
| Status | Chip: label colour + **text** (never colour alone) | Dropdown of the schema's options, filtered by typing. "New option…" at the end. | First letter jumps to an option, Enter picks |
| Rating | 5 glyphs: filled ones in `rating`, empty ones as `muted` outlines. Text "3 of 5" for screen readers. | Click a glyph. Clicking the current value clears it. | 0–5 set the value when focused, Left/Right step it |

Flows:
- **Add a property.** Press **+ Property** (or **Ctrl+Shift+I**). Pick a type from the 4 types. Name it: autocomplete offers properties already in the schema, so a typo doesn't fork the schema. Focus then lands in the value editor.
- **Multi-selection.** The header shows "12 items". Shared values display normally; differing values show "Mixed" in `muted` italics. An edit applies to all items as **one undo step** in the existing `UndoManager`, and a toast confirms "Rating set on 12 items — Undo (Ctrl+Z)".
- **Remove.** Delete on a focused row removes the value. A toast offers Undo. Removing a property from the **schema** needs a confirm dialog that states how many files lose the value.

### 2.2 Tags

- A chip input with no separate tag manager. Type to filter existing tags; **Enter** adds (creates the tag if new); **Backspace** on an empty field selects the last chip and a second Backspace removes it; **Left/Right** move between chips.
- Each tag colour is one of 8 theme **label slots** (§4.3), shown as a tinted fill plus a dot in the slot colour. The chip text is always `text` or `tag_text`, chosen for contrast.
- Tags can also be set from the file view: **Ctrl+T** is taken (new tab), so use **Ctrl+Shift+G** ("tag"), which opens a small popover at the selection with the same chip input.
- Rename and merge tags under Settings › Knowledge › Tags. That page lists tags with usage counts. Merging asks for confirmation.

### 2.3 Saved-views bar

A 1-row strip (`compactControlSize` high) under the breadcrumb. **It is hidden until the first view is saved**, so people who never use views see no extra chrome.

```
[ All files ] [ ★ To review · 14 ] [ Photos by month ] [ Drafts ]  …  [● Modified  Save ▾]  [ + ]
```

- **A view stores:**
  - its scope: this folder / this folder and subfolders / everywhere indexed
  - its filters: the existing FilterPanel type/date/size filters, plus property predicates
  - sort, view mode, visible columns (detailed view columns from `knownListColumns` plus property columns), group-by, and an optional count badge
- **Filter builder.** Extend `FilterPanel` with a **Property** row: [property ▾] [operator ▾] [value]. The operator list depends on the type:
  - text: contains / is / is empty
  - date: before / after / within N days / is empty
  - status: is / is not
  - rating: ≥ / ≤ / =
  - tags: has any / has all / has none
- **Modified state.** When the current state differs from the active view, a dot plus the word "Modified" appears (shape and text, not colour alone), with **Save** (update the view), **Save as new…** and **Revert** in its menu.
- **Keys:**
  - Alt+1…Alt+9 jump to views 1–9 in this scope (currently free)
  - Ctrl+Shift+S saves
  - a focused chip takes F2 (rename), Delete (remove, then an undo toast) and Alt+Left/Right (reorder)
- **Scope.** Views appear wherever they apply. A folder-scoped view shows only in its folder; a global view shows in every folder, after the folder's own views and a thin separator.

### 2.4 Pages (per-file Markdown)

- **Open:** **Ctrl+Shift+P**, the inspector's **Open page**, or **P** in Quick Preview.
- **Layout:** on a wide window the editor replaces the inspector dock and widens to 50 % of the window. On a narrow one it is a full overlay with a back affordance (Esc closes it, and focus returns to the file it came from).
- **Modes:** **Edit**, **Preview** and **Split**, chosen with Quill `Tabs` and switched with Ctrl+Shift+M. Preview reuses Quick Preview's Markdown path (`Text.MarkdownText` with `markdownBaseUrl`), so relative images resolve against the file's folder.
- **Editor:** monospace font, soft wrap, line-length cap of 80ch in preview. Minimal assists: list continuation on Enter, Tab/Shift+Tab indent, Ctrl+B/I/K for bold, italic and link (these are scoped to the editor, so the global Ctrl+B is unaffected). `[[name]]` links autocomplete files in the same scope and open them in the file view.
- **Saving:** automatic, debounced 500 ms. The status reads "Saving…" then "Saved 12:04" in `subtext` (it is not a toast). If the page changes on disk while open, a banner offers **Keep mine / Load theirs / Show diff**, and nothing is merged silently.
- **Empty state:** "No page for *report.pdf* yet. Start typing — it saves as you go." The editor is focused.

### 2.5 Board view (Ctrl+4)

- **Columns:** one per option of the group-by status property, plus **No status** first. The group-by property is picked from a header dropdown and remembered per folder and per view.
- **Cards** show the thumbnail or icon, the name, up to 3 tag chips plus "+N", the rating and an optional date. Cards are fixed height so scanning stays even.
- **Move a card:**
  - Drag a card to another column; that sets the property, as one undo step.
  - Keyboard: **Alt+Shift+Left/Right** moves the focused card to the next column.
  - Focus moves with **Left/Right** across columns and **Up/Down** within a column.
- **Within a column:** order follows the view's sort. Manual ordering is out of scope for v1, which keeps the data model simple.
- **Empty state:** with no status property in the schema, show "Group files by a status. Create one?" and a button that opens the + Property flow pre-set to Status.

### 2.6 Calendar view (Ctrl+5)

- A month grid keyed on one date property, picked from a header dropdown. Defaults: the first date property, else *modified*. **Week** view is optional and can follow later.
- Each day cell lists up to 3 file names plus "+N more". Enter on a day opens a day list in a popover; Space previews.
- **Keys:** arrows move by a day, PageUp/PageDown by a month, Home jumps to today, and **T** jumps to today when the grid is focused.
- Dropping files on a day sets the date (one undo step). Dragging a date that is **not editable**, such as *modified* or EXIF, shows a forbidden cursor and the tooltip "Modified date can't be changed here".
- **Visual roles:** today is `calendar_today` (ring plus bold number), weekends `calendar_weekend`, other months' days `muted` text. Today is shown by shape (ring) as well as colour.

### 2.7 Gallery view (Ctrl+6)

- A large-thumbnail grid built from `FileGridView` and its thumbnail provider. Thumbnail sizes: S / M / L (Ctrl+= / Ctrl+-).
- **Captions:** up to 2 property fields chosen in the view settings (for example rating plus "Shot on").
- **Space** opens Quick Preview, and arrows inside it go to the next item in **gallery order**.

### 2.8 Quick Preview additions

- **Info sidebar:** adds Tags, Rating and Status rows above the existing metadata, read-only.
- **Tabs** (Quill `Tabs`): **Preview | Page | Info**.
- **Fast keys while open:**
  - **0–5** set the rating
  - **T** opens the tag popover
  - **P** shows the Page tab
  - **I** opens the inspector focused on the file and closes the preview
- The fast keys are listed in the existing `ShortcutTip` footer and in the Keyboard Shortcuts dialog under a new **Knowledge** group.

---

## 3. Keyboard, focus and states

### 3.1 Shortcut map (checked against `ConfigManager` defaults)

These defaults are already taken: Ctrl+1/2/3, Ctrl+A/C/E/F/H/L/N/T/V/W/X/Z, Ctrl+, Ctrl+? Ctrl+Tab, Ctrl+Return, Ctrl+Shift+B/N/O/T/Z/Tab/Return, Ctrl+Alt+arrows/N/T, Alt+arrows/Home/Return, F2–F6, F9, Shift+F6, Shift+F10, Space, Delete.

| Action | Proposed | Scope |
|---|---|---|
| Toggle inspector | Ctrl+I | global |
| Add property | Ctrl+Shift+I | global (opens the inspector) |
| Tag selection | Ctrl+Shift+G | file view |
| Open page | Ctrl+Shift+P | global |
| Edit / preview / split | Ctrl+Shift+M | page editor |
| Board / calendar / gallery | Ctrl+4 / Ctrl+5 / Ctrl+6 | global, next to Ctrl+1–3 |
| Saved view 1–9 | Alt+1 … Alt+9 | global |
| Save view | Ctrl+Shift+S | global |
| Move card between columns | Alt+Shift+Left/Right | board |
| Rating 0–5 / tags / page / inspector | 0–5 / T / P / I | Quick Preview only |

All of them go into the `[shortcuts]` table, so they are rebindable, documented in `config.toml.sample` and listed in the shortcuts dialog.

### 3.2 Focus order

Toolbar → breadcrumb → **saved-views bar** → file view → **inspector** (top to bottom: header, tags, rating, status, properties, page, metadata) → status bar.
- F6 / Shift+F6 are already bound. Verify their action: if they cycle panes, **extend that cycle** to include the views bar and the inspector rather than adding a second region key.
- Inside the inspector, Tab walks rows and Enter edits a row. Esc leaves an editor, and a second Esc returns focus to the file view without closing the dock.
- Every new focusable item draws a 2 px `focus_ring` (fallback `accent`) driven by `activeFocus`. Overlays (tag popover, date popover, page overlay, confirm dialogs) close on Esc and **return focus to their opener**, so there are no keyboard traps.

### 3.3 Empty, loading and error states

| Situation | What shows | Roles |
|---|---|---|
| File with no properties | Under Properties: "No properties yet — press + or Ctrl+Shift+I" | `muted` text, `accent` button |
| No saved views | The bar stays hidden. The FilterPanel shows a "Save as view" button once a filter is active. | — |
| Board with no status property / calendar with no date property | Centred message plus a one-step create button | `subtext`, `accent` |
| View with 0 matches | "Nothing matches *To review*" plus **Clear filters** / **Edit view** | `subtext` |
| Indexing a large tree | A progress bar in the **status bar** ("Indexing 4,210 / 12,000"). Results stream in. Skeleton rows appear only if nothing renders within 400 ms. | `surface` skeleton, `accent` bar |
| Knowledge store locked or corrupt | Persistent banner over the views bar: "[!] Knowledge store is read-only — Open details". Editors are disabled and show the reason in a tooltip. | `warning` + icon + text |
| A write fails (disk full, permissions) | The value reverts, and a toast offers "Couldn't save rating — Retry" | `error` + icon |
| Remote, trash or archive path | The inspector sections show values (if known) read-only, with the note "Knowledge isn't stored for remote locations" | `muted` |
| File moved outside HyprFM (the link is lost) | Under Properties: "Notes from a missing file may belong here — Relink" (matched by hash or inode, §6) | `warning` + icon |

### 3.4 Motion (tiered for reduced motion)

Today `config.animationsEnabled = false` sets every duration to 0, so things jump into place instantly. The new surfaces follow tiers instead:

| Motion | Normal | Reduced |
|---|---|---|
| Inspector or page dock opening | Translate X by 24 px plus fade, `animDuration`, `animEasingEnter` | Fade only, ≤150 ms |
| Board card drop settling into its column | Translate to the slot, `animDurationFast` | No travel: crossfade at the slot |
| Card being dragged | Follows the pointer (direct manipulation) | Same (this one is essential) |
| Calendar month change | Slide 1 cell height plus fade | Crossfade ≤150 ms |
| Tag chip added or removed | Scale 0.92→1 plus fade, 120 ms | Fade 100 ms |
| Rating hover preview | Colour change, `animDurationFast` | Same (a colour change is safe) |
| Focus ring, selection tint, theme recolour | Colour animation (existing `Behavior`s) | Same |
| "Saving…" / index progress | Indeterminate bar | Same (essential feedback) |

- Only `opacity` and `Translate`/`Scale` animate, never width, height or anchors.
- Every duration comes from `Theme.animDuration*`. Durations stay ≤300 ms for panels and ≤150 ms for small elements.
- **Reduced-motion switch:** see NEEDS-USER 5 (a separate `reduce_motion` key versus reusing `animations_enabled`).

### 3.5 Accessibility checklist

- `Accessible.role` and `Accessible.name` on every custom control. Examples:
  - tag chip: Button, name "Tag work. Press Delete to remove"
  - rating: Slider role with value text "3 of 5"
  - board card: name, status and tags
  - calendar day: date plus file count
- Status, tag, today and modified states always carry text or a shape as well as colour.
- Contrast: label text against its fill ≥ 4.5:1 and outlines against `base` ≥ 3:1, checked by a test over every bundled theme (§4.5).
- Hit targets ≥ `compactControlSize`, which is 28 px times the UI scale.
- Fonts use `Theme.font*` (points), and layouts must tolerate the system font set to Large: chips wrap, cards elide with a tooltip, and the inspector scrolls.

---

## 4. Theme contract

### 4.1 What exists today

- **Roles:** `[colors]` has 12 roles: `base mantle crust surface overlay text subtext muted accent success warning error`, plus a `[terminal] palette` of exactly 16 colours (all or none).
- **Loading and lookup:** `ThemeLoader::applyThemeFile` loads **any** valid colour key under `[colors]` into `m_colors`. However, `color(name)` falls back to `s_defaults` (Catppuccin Mocha hex) and then to **`#ff00ff`**.
  - So a new role read with `color("x")` and no fallback turns **magenta** on every theme that lacks it.
  - Putting Mocha hex in `s_defaults` would give the **wrong** colour on light themes.
- **Fallback rule:** new roles get their fallbacks **in QML, derived from the 12 base roles**, never as fixed hex.
- **pywal** (`theme = "pywal"`) builds the ramp by mixing background towards foreground and maps accent/success/warning/error to color4/2/3/1.
- **Live reload:** a file watcher plus a directory watcher (which survives rename-over saves) → `themeChanged` → `Theme.qml` bindings with colour `Behavior`s.
- **Light/dark:** the `light_theme` / `dark_theme` pair is chosen by the portal `color-scheme` (or GTK/KDE files) when `theme` is unset.
- **Quill:** components follow `QuillThemeBinding.qml`, which pre-composites `surface1` and `surface2` so they are opaque.

### 4.2 Mapping new surfaces to existing roles

| Surface | Background | Text / foreground | Lines / accents |
|---|---|---|---|
| Inspector dock | `mantle` (matches the sidebar side panels) | key `subtext`, value `text`, empty `muted` | Section dividers `overlay` at 1 px. Header `base`. |
| Saved-views bar | `base` | chip `subtext`; active chip `text` | Active chip: `accent` underline, 2 px plus a bold label (shape cue). Modified dot `accent` plus text. |
| Filter builder rows | `surface` | `text` | Operator dropdown uses the Quill `Dropdown` |
| Page editor | `base`; gutter `mantle` | `text`; Markdown syntax marks `muted` | Selection is `accent` at 30 % alpha composited over `base` (opaque, like `surface1`) |
| Page preview | `base` | headings `text`, body `text`, links `accent` (underlined) | Code blocks `mantle`. Quote bar `overlay`. |
| Board columns | `mantle` | column title `subtext` + count `muted` | — |
| Board card | `surface` | `text` | Selected: `accent` 18 % fill + `accent` 1 px border, the same recipe as `FileDetailedView` selection. Drop target: `accent` 35 % border. |
| Calendar | `base`; weekend `mantle` | day numbers `subtext`; other month `muted` | Today: `accent` ring + bold. Grid lines `overlay`. |
| Gallery captions | `base` | `text` / `subtext` | — |
| Banners | `surface` | `text` | Read-only banner: `warning` icon + left bar. Errors: `error` icon. Never decorative. |

Semantic discipline: `warning`, `error` and `success` mean faults or outcomes only. Ratings, tags and statuses **never** borrow them by default, otherwise a "Done" status would look like a git success marker and a red tag like an error.

### 4.3 New roles (optional in a theme, always with a derived fallback)

Flat `snake_case` keys under `[colors]`, which the loader already accepts. Plus one new palette table, parallel to `[terminal]`.

```toml
[colors]
# knowledge layer — all optional; omitted keys derive from the 12 base roles
tag_fill        = "#…"   # chip background
tag_text        = "#…"
rating          = "#…"   # filled rating glyphs
focus_ring      = "#…"
selection       = "#…"   # editor selection / card selection fill
calendar_today  = "#…"
calendar_weekend= "#…"
board_column    = "#…"
board_card      = "#…"
editor_bg       = "#…"
code_bg         = "#…"
link            = "#…"

[labels]
# 8 colours for tag / status options; all 8 or none (like [terminal] palette)
palette = ["#…", "#…", "#…", "#…", "#…", "#…", "#…", "#…"]
```

Fallbacks, computed in `Theme.qml`. "mix(a,b,t)" is the same opaque blend `QuillThemeBinding` uses for `surface1`.

| Role | Fallback |
|---|---|
| `tag_fill` | `mix(base, labelColour, 0.18)` per chip (the slot colour tints the fill) |
| `tag_text` | `text`, or `base` if `text` on the fill is < 4.5:1 (picked at runtime by WCAG luminance) |
| `rating` | `accent` (not `warning`, see §4.2) |
| `focus_ring` | `accent` |
| `selection` | `mix(base, accent, 0.30)` |
| `calendar_today` | `accent` |
| `calendar_weekend` | `mantle` |
| `board_column` | `mantle` |
| `board_card` | `surface` |
| `editor_bg` | `base` |
| `code_bg` | `mantle` |
| `link` | `accent` |
| `[labels] palette` | 1) `[terminal] palette` ANSI 1–6 then 9–10 (red, green, yellow, blue, magenta, cyan, bright red, bright green). Every bundled theme and pywal provide these. 2) Without a terminal palette: `accent`, `success`, `subtext`, then `accent` rotated in hue by +45°, +90°, +135°, +180° and +225° in OKLCH, with lightness fixed to that of `accent`. |

Implementation notes for the plan (UX constraints, not code):
- **Exposure.** Expose `ThemeLoader::hasColor(name)` (or a `QVariantMap colors`) and a `labelPalette` list, the same way `terminalPalette` is exposed. `Theme.qml` then declares each role as `theme.hasColor("x") ? theme.color("x") : <fallback>`, so it **never reaches the magenta path**.
- **Animation.** Every new role gets the same `Behavior on … { ColorAnimation }` as the base roles, so a live reload or a dark/light flip recolours smoothly, and instantly when animations are off.
- **Quill.** New Quill components (chip input, rating, date field, calendar grid, card) bind only to `Q.Theme`. Extend `QuillThemeBinding` with the new roles (`tagFill`, `rating`, `focusRing`, `selection`, `labelPalette`). Avoid `on…`-prefixed property names: QML reads them as signal handlers.
- **Stored colours.** Tag and status colours are stored as a **slot index (0–7)**, never as hex. A theme switch therefore recolours every tag, and user data never holds colours that clash with the theme.

### 4.4 Light/dark, pywal, Matugen, live reload

- **Light/dark pairs.** Every fallback is relative to `base` and `text`, so it inverts correctly with `light_theme`/`dark_theme`. The bundled light themes (catppuccin-latte, gruvbox-light, rose-pine-dawn) must pass the contrast test in §4.5. A theme may override any role per file, and the pair is simply two TOML files.
- **pywal.** No change needed. Base roles come from the existing mix, labels come from color1–6 and 9–10 through the terminal palette, and everything else is derived.
- **Matugen.** Ship a template (docs and `dist/`) that writes `~/.config/hyprfm/themes/matugen.toml`, then set `theme = "matugen"`. The existing directory watcher hot-reloads it on every wallpaper change. Suggested mapping:
  - `base` ← `surface`
  - `mantle` ← `surface_container_low`
  - `crust` ← `surface_container_lowest`
  - `surface` ← `surface_container`
  - `overlay` ← `surface_container_high`
  - `text` ← `on_surface`
  - `subtext` ← `on_surface_variant`
  - `muted` ← `outline`
  - `accent` ← `primary`
  - `success` ← `tertiary`
  - `error` ← `error`
  - `warning` ← a fixed amber blended toward `primary`
  - `[labels]` ← `primary, secondary, tertiary, error, primary_container, secondary_container, tertiary_container, error_container`
  - `selection` ← `primary_container`
- **No hardcoded hex.** No new QML file may contain a colour literal. Only the theme files, `s_defaults` (unchanged) and the Matugen template carry hex.

### 4.5 Theme acceptance test (for the implementer)

A check that loads every `themes/*.toml` (plus a synthetic pywal JSON and a theme with only `[colors]`), resolves every new role with its fallback, and asserts:
1. No role resolves to `#ff00ff`.
2. Label text on each label fill is ≥ 4.5:1.
3. `focus_ring`, `rating` and the board card border against their background are ≥ 3:1.
4. The 8 label slots are pairwise distinguishable under deuteranopia simulation (ΔE ≥ 15), or the chips keep a text label, which they always do.

---

## 5. Risks

1. **`Main.qml` is 4,736 lines**, and `FileMillerView` is 2,248. Wiring a views bar, an inspector and three modes into it raises the risk of regressions. New surfaces should be separate files loaded through `Loader` and gated on the mode.
2. **Performance on large folders.** Property columns and view filters need knowledge joined into the model (a proxy role or index), not looked up per delegate. The board and calendar must stream results.
3. **Losing the link between a file and its data** when files are moved by other tools, synced, or live on filesystems without xattr support (exFAT, some FUSE and cloud mounts). The relink UX (§3.3) depends on the storage decision.
4. **Magenta fallback.** Any role read through `color(name)` without a QML fallback breaks every third-party theme. The acceptance test catches this.
5. **Label contrast on light themes**, for example yellow on latte. The runtime picks the label text colour and the test enforces contrast.
6. **Shortcut collisions** with user-rebound keys. Detect conflicts on load and show them in the shortcuts dialog. Never silently steal a key.
7. **Undo coverage.** Bulk property, board and calendar edits must go through `UndoManager` as single steps, or "drag 40 cards" becomes 40 undos.
8. **File picker portal** (`FilePicker.qml`). Knowledge should be **read-only** there (show tags, allow no edits) so it doesn't affect other apps' dialogs.
9. **Quill gaps.** There is no chip input, date field, rating or calendar grid. Four new components sit on the critical path and each needs accessibility and theme bindings.

## 6. NEEDS-USER decisions

1. **Where the knowledge lives.**
   - (a) A central SQLite store in `~/.local/share/hyprfm/`. It survives every filesystem, and relink uses inode, size and partial hash.
   - (b) Extended attributes (`user.xdg.tags`, compatible with other tools). Data travels with the file but is lost on exFAT and some cloud mounts.
   - (c) Sidecar `.hyprfm/` folders. They are portable and can be tracked in Git, but clutter folders.
   - *Recommended:* (a), with tags also mirrored to `user.xdg.tags` where supported.
2. **Where Pages are stored.** Inside the store (invisible, always attached), or as `name.ext.md` next to the file (visible and portable, editable in any editor). *Recommended:* the store, plus an "Export page next to file" action.
3. **Schema scope.** One global property schema, or per-folder schemas that inherit from global ("collections"). *Recommended:* per-folder with inheritance, so the Photos folder's "Shot on" doesn't appear on source code.
4. **How tag and status colours are chosen.** The user picks from the 8 theme label slots (stored as an index), or they are assigned automatically by hashing the name. *Recommended:* automatic by hash, editable to any slot. Raw hex is never allowed.
5. **Reduced motion.** Add a separate `reduce_motion` key (tiered as in §3.4; it could also follow GNOME's `enable-animations` through the portal or gsettings), or keep the single `animations_enabled` switch, where off means everything is instant. *Recommended:* a separate key, because "instant" makes the board and calendar jump.
