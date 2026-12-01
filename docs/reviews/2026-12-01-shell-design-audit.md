# Shell design audit — end-4, Caelestia, Ryoku, and Chameleon

Date: 2026-12-01 · Scope: visual design systems and settings/configuration UX of three Quickshell-based
desktop shells, reviewed against Chameleon's live SYS.CFG. Evidence notes for each shell are in
`docs/reviews/notes/`.

Method: source-level inspection of the actual repositories (tokens, components, settings code, docs) plus a
live inspection of Chameleon. No screenshots exist in the end-4 / Caelestia / Ryoku clones, so visual claims
come from tokens and component code, not pixels; Chameleon was inspected running. Measurements are counts over
the checked-out QML and may drift by a few percent with upstream changes.

| Shell | Source inspected |
|---|---|
| end-4 / dots-hyprland (`illogical-impulse`) | `dots/.config/quickshell/ii`, commit `21733c3` |
| Caelestia (`caelestia-dots/shell`) | full clone, `main` |
| Ryoku (`Ryoku-dev/ryoku`) | `ryoku/hub`, `iris/settings`, `stage/modules/settings`, `ui/` |
| Chameleon | this repo, running under Hyprland |

---

## 1. Verdict

| | Visual identity | Settings as a product | Best idea to take |
|---|---|---|---|
| **Caelestia** | **A** — SDF blob sheet, panels that physically stretch, M3 expressive motion | **C−** — real app, but ~25% of schema, dead search, no reset, stub pages | Typed config engine: codecs, unknown-key quarantine, atomic writes |
| **Ryoku** | **A−** — paper-and-ink editorial language; three dialects by contract | **A−** — schema-as-data, global search that lands, draft/save/reset/diff | The Hub: rows as data + one renderer + search-jump |
| **end-4** | **B** — coherent Material You, borrowed, no own signature | **C** — 173 controls, ~60% exposed, no search/reset/validation | Immediacy + honesty: live apply, config-file FAB, cost/privacy tooltips |
| **Chameleon** | **B+** — most *parametric* chassis, strongest semantic colour; 8px type hurts | **B** — best safety of all four, worst discovery | — (keep auto-revert; fix findability) |

---

## 2. Visual language, shell by shell

**end-4 — Material You done calmly.** 100 % wallpaper-derived M3: 69 roles + ANSI + a 77-role semantic layer.
40 px bar, 26 px workspace cells, radius 8/12/17/23/30, 1 px strokes, one shared shadow recipe, MD3 Expressive
curves at 200–650 ms. Identity comes from shape play (36 material shapes: cookie clock, password characters
rendered as random shapes), not ornament. Tasteful and instantly legible — but it could be any well-made
Material desktop. No reduced-motion, zero `Accessible.*`, 10 px minimum type.

**Caelestia — the most original.** Signature is structural: an SDF blob engine merges the screen frame, bar and
open drawer into one continuous surface, and panels stretch with a spring (max 35 %) while their content is
matrix-transformed. Nine-step radii, Google Sans Flex with a rounded axis, 32→11 px type, 350–650 ms spatial
motion, 60 px rail, 430 px panels. Genuinely "fluid, morphing". Cost: no reduced-motion, no contrast checks,
and the visual promise runs far ahead of the settings app.

**Ryoku — a design system with a point of view.** Paper `#000`, bone ink in four ≥4.5:1 tiers, emphasis by
inversion rather than colour, 6 px radius, hairlines instead of shadows, Fraunces titles + Space Grotesk +
mono only for config-literal values, eight role-based sizes (9–34 px), four motion tokens all zeroed by
reduce-motion. Looks like a well-set page, not a dashboard. Risk: three dialects — Hub (paper/ink), Shima
(squircles/glass), style-owned bars (Kairos 34 px island → 380×150 hover) — coherent by contract, not by
components.

**Chameleon — most parametric, least forgiving.** Identity is the geometry itself: islands/pill/notch/dock/
frameless/bezel, chamfer vs fillet, hazard decals, semantic accents (signal/nominal/warning) the M3 shells do
not have. That is a real, ownable position. The weakness is scale: a 24–30 px bar with an 8/9/11/12 px type
ladder is beautiful at a glance and hard in a settings panel — Caelestia stops at 11, end-4 at 10, Ryoku at 9
for micro. Our settings use 8 px 51 times.

---

## 3. Settings UX — eight tests

| | Findability | IA | Disclosure | Row help | State/reset | Safety | Write model | A11y/keyboard |
|---|---|---|---|---|---|---|---|---|
| **Ryoku** | **A** global fuzzy + synonyms + typo, jumps & flashes the row | B+ three models, justified by object | A one Advanced gate; capability rows dropped, not dead | **A** label+desc+example; Iris: locked/note, reset dot, magnetic default | B reset means "saved" in rows, "factory" in footer | **A** draft→save, diff, revert, undo | A− daemon sole writer, validates, migrates | B (Iris 58 `Accessible.*`, Hub 2) |
| **Chameleon** | **D** 209 controls, 5 tabs, no search | B− tabs by object, but HYPR is a 54-control vendor dump | B collapsible cards, presets | B 26 descriptions for 31 cards; 17 hints for 209 controls | **D** no per-option default/modified/reset | **A+ 10 s auto-revert + keep/revert** | B+ 200 ms debounce, schema validation, JSON | B− focusable controls, Esc; 8 px type |
| **end-4** | F no search over 173 controls | C feature-first, duplicates (bar position on 2 pages) | C accordions only | C 33 tooltips (~19 %), excellent where they exist | F no reset/undo/modified | D no guards | C debounce set to 0 → writes per keystroke | F (0 Accessible, no focus ring) |
| **Caelestia** | **F search box is dead** | B 11 pages, 2-level stack | B | B per-row help, merged cards | D reset exists in C++ but not UI | D instant apply, no undo/auto-revert | **A** schema/codecs, quarantine unknown keys, atomic+retry | D |

The instructive case is **Ryoku's Hub**:

- A setting is data. 284 keys / 295 rows in 24 schema files render through one page component; layout,
  search, defaults, reset and diff come free. Our customizer hard-codes every row in QML.
- Search is the real answer to hundreds of options: every label, description, key and option value is
  indexed; a hit switches tab, scrolls and flashes the row. Ours has nothing.
- Rows explain themselves: label, 1–2 line description, optional worked example, unit, clamped range, `↺`
  only when modified; Iris adds `locked()` + `note()` so a disabled control says why.
- Safety is staged: draft/committed/factory stores, dirty heartbeat, "PREVIEWING · NOT SAVED", a diff in each
  file's own syntax, destructive actions that name the consequence.

None of the three has our best pattern: the **10-second auto-revert with KEEP/REVERT**. Caelestia and end-4
have no undo; Ryoku has staged saves but no timed safety net.

---

## 4. Chameleon against them

**Better than all three**

- In-context editing. SYS.CFG floats over the live desktop; you see the bar change while tuning. Ryoku's Hub
  is a full page, Caelestia a window, end-4 a separate app. For geometry, ours is the right call.
- Safety. 10 s auto-revert + SAFE RESET + `resetSafe` IPC. Nobody else has this.
- Semantic colour. `signal` / `nominal` / `warning` carry meaning; M3 shells use `primary` for everything.
- Geometry as the product. 11 presets, morphing shapes, per-bar overrides.

**Worse than the best**

- Discovery. 209 interactive controls, 31 cards, zero search.
- State. No modified dot, no per-row default, no per-row reset; the only reset is all-or-nothing.
- Type floor. 8 px in a 416 px panel is below the minimum the other shells chose (9–11 px).
- IA drift. HYPR (54 controls: gaps, blur, layout, workspace overrides, border colours) is a compositor dump
  inside a shell customizer.
- One setting reads as two: `GeometryTab.qml` splits the single `border` enum across two unlabeled chip rows
  (hairline/bevel/brackets/stepped and accent/glow/dashed/none), so it looks like two settings.

---

## 5. What to do — workstreams

Goal: **every setting is findable in under 10 seconds, understandable without reading the source, and
reversible without fear.**

### A. Discovery

**A1. Settings search (Ctrl+K), jump-and-flash** — L, 2–3 days

- Add `modules/customizer/SettingsIndex.js`: flat `{tab, cardTitle, label, keywords, anchorId}` entries.
- Each `CustomizerCard` registers its `y` via `mapToItem(content, 0, 0)`.
- Search row under the header; fuzzy score over label + card + description; Enter jumps to the tab, sets
  `flick.contentY`, flashes the card border (~1.2 s, `GlintPulse`).
- Empty query = current tab. Esc clears. Ctrl+K focuses from anywhere.
- Accept: 20 known settings reachable in ≤2 keystrokes after Ctrl+K; no dead ends; advanced rows indexed.

**A2. One line of "what/why" per control** — M, 1–2 days. Move explanations to the row (or a 500 ms tooltip);
add units. Index them in A1.

**A3. Type floor in settings** — S, half a day. Add `Theme.sizeRead = 10`, `Theme.sizeReadLg = 12`; replace
the 51 `Theme.sizeXs` uses in `modules/customizer`; card titles 12, row labels 10, badges 9.

### B. State, reset, safety

**B1. Modified state + per-row reset + default shown** — L, 2–3 days. `ShellState.defaultOf(file, path)`
resolving factory slices through the same 3-tier inheritance; `isModified`, `resetOne`; row gets a 2 px signal
edge and `↺` on hover with "default: 8px"; header shows `N CHANGED` + REVERT. One meaning: factory default.

**B2. Dependent controls tell the truth** — S, half a day. Master off disables children and says why; fix the
duplicate border picker.

**B3. Diff before the auto-revert toast** — M, 1 day. Reuse the risky-change snapshot; show what changed
("12 values · 4 geometry, 8 bar") in the toast.

### C. Structure

**C1. One Advanced gate** — M, 1–2 days. Persist `advanced`; hides HYPR raw knobs, rare geometry, niche
decals; search still finds them.

**C2. Split HYPR into WINDOWS + HYPRLAND** — M, 1 day. Plain labels and units for gaps/rounding/border/blur/
opacity/animation; layouts, workspace overrides, VRR, colours behind Advanced.

**C3. Presets as the front door** — M, 1 day. Promote five presets with a one-line "what changes"; keep the
rest collapsed.

### D. Finish

**D1. Accessibility pass** — M, 1–2 days: `Accessible.*` on every control, visible focus, contrast check,
keyboard-only walk-through.

**D2. Config escape hatch** — S: OPEN CONFIG, export/import JSON, `"version": 1` + migration hook.

**D3. First-run** — M: three-card tour (preset → wallpaper palette → SYS.CFG), shown once.

### Sequencing

| Wave | Contents | Effort |
|---|---|---|
| **0** | B2 bug fixes, A3 type floor, C3 five presets | ~1 day |
| **1** | A1 search + A2 descriptions | 4–5 days |
| **2** | B1 modified/reset, C1 advanced, C2 split | 4–5 days |
| **3** | B3 diff, D1 a11y, D2 escape hatch, D3 tour | 3 days |

### Metrics

- Findability: 20 seeded settings, median ≤10 s, 100 % success.
- Explainability: 100 % of controls have label + one-line help; 0 unit-less sliders.
- Reversibility: 100 % of state-backed controls have `↺` and a modified indicator.
- Density: default view ≤120 visible controls.
- A11y: 100 % keyboard-operable; no text below 9 px in settings.

### Not doing

- A full schema-as-data engine at 209 controls (revisit above ~300).
- A second settings app/window; the in-context panel is the advantage.
- Ryoku's three reset vocabularies or Caelestia's dead search.
- Widening the panel past the 430 px rule; fix legibility with type and hierarchy.

---

## 6. Settings window (added after this audit)

SYS.CFG is a layer-shell panel. It can now be moved by its header and resized from its right edge, bottom edge
or bottom-right corner. Position and size persist in `~/.local/state/chameleon/settings-window.json`; `⌖`
resets position *and* size (size auto-fits content when unset). The window stays an always-on-top overlay
instead of becoming a decorated toplevel: a fixed full-screen layer holds the chassis, which moves/resizes
inside it, so there is no compositor feedback jitter.

## 7. Implemented after the audit

**Discovery**
- **Ctrl+K search** over a runtime registry (`modules/customizer/SettingsIndex.js`): every card, slider and
  toggle registers itself, so the index cannot drift. Results fuzzy-match labels and card/keyword substrings;
  a hit switches tab, opens a collapsed card, scrolls to the row and flashes the card border for ~1.1 s.
  Empty query closes; Esc clears; Up/Down walk results; Enter jumps. `cfg find <q>` opens SYS.CFG with a query.
- **Type floor**: `Theme.sizeRead` (10 px) and all 51 customizer `sizeXs` uses moved to it.
- **First run**: a dismissible three-line tips card (Ctrl+K, ADV, move/HOME, undo), remembered in
  `~/.local/state/chameleon/settings-window.json`.

**State & safety**
- **Per-row reset**: sliders, toggles and pickers learn the state path they own the first time they are changed
  in the GUI (`services/settings/Touched.js` attributes the `ShellState.set` made during their signal), then show
  a small `↺` when the value differs from the factory default; it writes the default back, or deletes a bar
  override so the row inherits the global value. Hyprland-only rows and segmented chips are covered by the
  domain resets instead.
- **Changed count** in the header (`N CHANGED`, factory diff over theme + geometry + layout).
- **Domain resets** in the footer: `↺ THEME`, `↺ SHAPE`, `↺ LAYOUT`, each behind the existing 10 s auto-revert;
  the toast now names the value count ("Reset geometry · 14 VALUES").
- **Config escape hatch**: `CONFIG` opens the state folder; state files now carry `"version": 1` and the parser
  warns when a file is newer than the shell (migration hook in place).

**Structure**
- **One Advanced gate** (`ADV` in the header, persisted): hides raw Hyprland cards and niche geometry.
  Search still reaches them and flips the gate on when a hidden card is the target.
- **HYPR tab renamed WINDOWS** and split by the gate: gaps/rounding/border/blur/opacity/animation stay basic;
  layout engine, scrolling, dwindle/master, advanced borders and workspace overrides are advanced.
- **Presets front door**: five presets in a 3-column grid with one-line hints; the rest under *More presets*.
- **Border** is one 4×2 block over the single `border` enum; colour and size disable when `NONE`.

**Window**
- SYS.CFG is movable by its `::` header and resizable from the right edge, bottom edge and bottom-right corner
  (320–560 wide, 160 px+ tall; height auto-fits until resized). `x/y/w/h` persist; `HOME` resets both.

**Accessibility**
- Sliders, toggles and chips already exposed roles/names/keyboard; added `Accessible` names to the search field,
  its clear button and result rows, and kept focus on Ctrl+K.

### Not done / deliberate compromises

- Per-row `↺` covers sliders, toggles and pickers; segmented chips and Hyprland-only rows have no row reset
  (domain resets cover them). A row changed outside the GUI shows its `↺` after the next GUI change learns its
  path.
- **Per-control help** relies on the 26 card descriptions, labels and units rather than a tooltip on all 209
  controls; the search index makes those descriptions searchable.
- Move/resize are pointer-only (no keyboard nudge); `HOME` and the persisted position cover recovery.
- The first-run tips are three lines, not a multi-step tour.

## 8. Sources

- `docs/reviews/notes/end4.md` — end-4 visual system + settings UX (173 controls / 289 options, 8 pages).
- `docs/reviews/notes/caelestia.md` — Caelestia visual system + Nexus (11 pages, ~100 of 371 properties).
- `docs/reviews/notes/ryoku.md` — Ryoku tokens, Hub, Iris, Stage (284 keys / 295 rows, global search).
- Chameleon: `modules/RuntimeCustomizer.qml`, `modules/customizer/*`, `services/ShellState.qml`,
  `services/Theme.qml`, live screenshot.
