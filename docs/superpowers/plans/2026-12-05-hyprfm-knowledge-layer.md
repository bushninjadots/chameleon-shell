# HyprFM Knowledge Layer Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add a local, plugin-free Phials-like knowledge layer to the Qt6/QML HyprFM file manager: tags, ratings, typed properties, saved views, per-file Markdown Pages, and board/calendar/gallery views, fully themeable through HyprFM's TOML themes.

**Architecture:** A modular monolith inside the existing HyprFM process. A process-wide `KnowledgeService` owns a versioned SQLite store on a serialized worker thread; per-window `KnowledgeQueryModel` instances serve queries and saved views; the existing filesystem models stay authoritative for directory enumeration. UI is split into separate QML components/views, not grown inside the 4.7k-line `Main.qml`. No plugin registry, daemon, remote access or second persistence stack.

**Tech Stack:** Qt 6.9, C++17, Qt Quick/QML, Quill component library, QtSql/SQLite (QSQLITE), Qt Test/CTest, TOML themes, CMake/Ninja, AppImage/Flatpak/AUR packaging.

**Specs:**
- `docs/hyprfm/2026-12-05-knowledge-ux.md` (IA, interaction, theme contract)
- `docs/hyprfm/2026-12-05-knowledge-arch.md` (codebase audit, schema, integration)

## Global Constraints

- Fork `soyeb-jim285/hyprfm` at `21dcdc3` (0.7.1 line); MIT. Do not modify the user's installed 0.7.1 AppImage; build a new package.
- **No plugins, no remote access, no network.** Local paths only. Remote/trash/archive paths are read-only for knowledge.
- **Themeable by construction:** no colour literals in new QML. Every new role resolves through `Theme.*`; new TOML roles are optional with QML fallbacks derived from the 12 base roles. `ThemeLoader::color()` must never be read without a `hasColor()` guard (its final fallback is `#ff00ff`).
- Theme changes must live-reload with no restart, and light/dark and pywal themes must pass contrast checks.
- Keyboard-first; every new shortcut is rebindable via `[shortcuts]` and listed in the shortcuts dialog.
- SQLite: `PRAGMA foreign_keys=ON`, WAL, bounded `busy_timeout`, one serialized writer connection on its own thread, parameterized SQL only.
- No startup crawl, no whole-tree hashing, no synchronous DB/hash/extractor work in QML handlers, model `data()` or delegates.
- Fail soft: if the DB cannot open, the file manager still runs and the knowledge UI shows a read-only/disabled state.
- Existing picker semantics and existing file operations must not change.
- Register every new C++/QML file in `src/CMakeLists.txt` (and QML in `qt_add_qml_module`); add each test to `tests/CMakeLists.txt`.
- Follow existing style: 4-space indent, Quill components, `Theme` tokens, Qt Test naming.

## Decisions (resolved)

1. **Storage:** central SQLite at `QStandardPaths::AppDataLocation/knowledge.sqlite`, plus best-effort mirroring of tags to `user.xdg.tags` where the filesystem supports xattrs. SQLite is authoritative.
2. **Pages:** stored in the DB as `pages.body_markdown`, with an explicit **Export page next to file** action. No sidecar clutter in normal use.
3. **Schema scope:** one global property schema in v1, with a reserved `property_definitions.scope_key` column (`''` = global). Per-folder collections/inheritance is a follow-up once the global flow is proven.
4. **Tag/status colours:** stored as a label slot index 0–7, assigned by name hash, editable to any slot. Never store raw hex.
5. **Reduced motion:** a separate `reduce_motion` config key; `animations_enabled = false` keeps its current "everything instant" meaning.

## Review Focus

- **External moves and duplicate content:** identity is normalized path first, `file_id` second; a hash is a relink hint only, never a unique identity. Never auto-merge two distinct paths with the same bytes.
- **Large folders / 10k–100k rows:** no per-delegate SQL, no per-row QObject, bounded pages and lazy previews. Query plans and memory must be measured, not assumed.
- **Theme fallback:** a new role on an old theme must derive from base roles, not turn magenta, and must pass 4.5:1 label / 3:1 ring contrast on light themes.
- **Bulk edits:** multi-selection property/rating/tag changes and board drags are one `UndoManager` step, not N steps.
- **Page conflicts:** a page changed on disk while open must offer Keep mine / Load theirs / Show diff, never silently merge.
- **DB busy / two instances:** a second HyprFM instance or a long query must surface a retryable error, not freeze or corrupt.
- **Read-only contexts:** picker, remote, trash and archive browsing must show knowledge read-only and write nothing.

---

## File Structure

**New C++**
- `src/services/knowledgestore.h/.cpp` — SQLite schema, migrations, typed CRUD, queries.
- `src/services/knowledgeservice.h/.cpp` — QML-facing async facade, worker thread, request IDs.
- `src/models/knowledgequerymodel.h/.cpp` — per-window query results, roles, pagination.
- `src/models/savedviewsmodel.h/.cpp` — saved-view list + CRUD.
- `tests/tst_knowledgestore.cpp`, `tst_knowledgeservice.cpp`, `tst_knowledgequery.cpp`, `tst_knowledgequerymodel.cpp`, `tst_knowledgeviews.cpp`.

**New QML**
- `src/qml/knowledge/KnowledgeHome.qml`, `SavedViewsBar.qml`, `KnowledgeQueryEditor.qml`, `KnowledgeFilePane.qml`, `KnowledgeBoardView.qml`, `KnowledgeCalendarView.qml`, `KnowledgeGalleryView.qml`, `PageEditor.qml`.
- `src/qml/components/TagChipInput.qml`, `RatingControl.qml`, `PropertyRow.qml`, `DateField.qml`, `KnowledgeBanner.qml`.

**Modified**
- `src/services/themeloader.h/.cpp`, `src/qml/theme/Theme.qml`, `src/qml/components/QuillThemeBinding.qml`, `themes/*.toml`, `dist/` Matugen template.
- `src/models/filesystemmodel.h/.cpp`, `src/models/searchproxymodel.*` (query integration), `src/services/configmanager.*` (shortcuts/reduce_motion).
- `src/qml/Main.qml`, `Sidebar.qml`, `FilterPanel.qml`, `QuickPreview.qml`, `views/FileViewContainer.qml`, `views/FileDetailedView.qml`.
- `src/main.cpp`, `src/CMakeLists.txt`, `CMakeLists.txt`, `tests/CMakeLists.txt`, AppImage/Flatpak packaging.

---

## Task 0: Fork and baseline

**Files:** none (repository setup).

- [ ] **Step 1: Fork/clone with submodules**

```bash
git clone --recurse-submodules https://github.com/soyeb-jim285/hyprfm.git ~/Projects/hyprfm
cd ~/Projects/hyprfm
git checkout 21dcdc3
git switch -c feat/knowledge-layer
```

- [ ] **Step 1b: Copy the two specs into the fork**

```bash
mkdir -p docs/knowledge-layer
cp /home/bender/.config/quickshell/chameleon/docs/hyprfm/2026-12-05-knowledge-ux.md docs/knowledge-layer/
cp /home/bender/.config/quickshell/chameleon/docs/hyprfm/2026-12-05-knowledge-arch.md docs/knowledge-layer/
```

- [ ] **Step 2: Baseline build and tests**

```bash
cmake -B build -G Ninja -DCMAKE_BUILD_TYPE=Debug -DBUILD_TESTS=ON
cmake --build build --parallel
ctest --test-dir build --output-on-failure
```

Expected: build succeeds; baseline tests pass (record the count and any known skips).

- [ ] **Step 3: Commit the empty branch point**

```bash
git commit --allow-empty -m "chore: start knowledge-layer branch from 21dcdc3"
```

---

## Task 1: Theme roles and loader exposure (do first — every UI task depends on it)

**Files:**
- Modify: `src/services/themeloader.h`, `src/services/themeloader.cpp`
- Modify: `src/qml/theme/Theme.qml`
- Modify: `src/qml/components/QuillThemeBinding.qml`
- Modify: `themes/*.toml`
- Create: `dist/matugen-hyprfm.toml`
- Test: `tests/tst_themeloader.cpp`

**Interfaces:**
- Produce: `Q_INVOKABLE bool ThemeLoader::hasColor(const QString &name) const`
- Produce: `Q_INVOKABLE QColor ThemeLoader::color(const QString &name) const` (make the existing lookup callable from QML)
- Produce: `Q_PROPERTY(QVariantList labelPalette READ labelPalette NOTIFY themeChanged)` (all 8 or empty)
- Produce in `Theme.qml`: `labelFill(slot)`, `labelText(slot)`, `rating`, `focusRing`, `selection`, `calendarToday`, `calendarWeekend`, `boardColumn`, `boardCard`, `editorBg`, `codeBg`, `link`, `labelPalette`
- Consumes: existing `themeChanged`, `terminalPalette`, base 12 roles.

- [ ] **Step 1: Write the failing loader tests**

Add to `tests/tst_themeloader.cpp`:
- a full TOML with every new role + 8 `[labels]` entries → each `hasColor()` true and `color()` matches;
- a partial TOML with only `base` → every new role `hasColor()` false;
- an invalid colour value → ignored, no crash;
- `[labels]` with 7 entries → `labelPalette` empty (all-or-none);
- atomic file replacement (write temp, rename) → `themeChanged` emitted and new values visible.

Run: `ctest --test-dir build -R tst_themeloader --output-on-failure`
Expected: FAIL (new properties/methods missing).

- [ ] **Step 2: Implement loader exposure**

In `themeloader.h/.cpp`:
- make `color()` `Q_INVOKABLE`;
- add `hasColor(name)` (checks `m_colors` after defaults, but returns false for keys that only exist in `s_defaults` unless the active theme declared them);
- parse optional `[labels].palette` as exactly 8 valid colours, else clear;
- expose `labelPalette` with `themeChanged`.
Do **not** add Mocha hex for the new roles to `s_defaults`: old themes would get dark-theme colours on light themes.

- [ ] **Step 3: Add `Theme.qml` roles with derived fallbacks**

For each role:
```qml
readonly property color rating: theme.hasColor("rating") ? theme.color("rating") : Theme.accent
function labelFill(slot) {
    const c = Theme.labelPalette.length === 8 ? Theme.labelPalette[slot % 8] : Theme.accent
    return theme.hasColor("tag_fill") ? theme.color("tag_fill") : mix(Theme.base, c, 0.18)
}
function labelText(slot) {
    if (theme.hasColor("tag_text")) return theme.color("tag_text")
    return contrastPick(Theme.text, Theme.base, Theme.labelFill(slot))   // WCAG luminance
}
```
Use the fallback table in the UX spec §4.3: `rating` = `accent`, `focus_ring` = `accent`, `selection` = `mix(base, accent, 0.30)`, `calendar_today` = `accent`, `calendar_weekend` = `mantle`, `board_column` = `mantle`, `board_card` = `surface`, `editor_bg` = `base`, `code_bg` = `mantle`, `link` = `accent`.
Add a `Behavior on <role> { ColorAnimation { duration: Theme.animDurationSlow; ... } }` for each new role.
Add `labelPalette` fallback: theme `[labels]` if present, else terminal ANSI `1,2,3,4,5,6,9,10`, else 8 OKLCH-derived slots from `accent`.

- [ ] **Step 4: Extend Quill and bundled themes**

- Add the new semantic names to `QuillThemeBinding.qml` (`tagFill`, `tagText`, `rating`, `focusRing`, `selection`, `labelPalette`).
- Add optional `[colors]` keys and a `[labels]` palette to each `themes/*.toml` (Catppuccin, Dracula, Gruvbox, Monokai, Nord, Rose Pine family). Every value must pass contrast.
- Add `dist/matugen-hyprfm.toml` with the M3 mapping from the UX spec §4.4.

- [ ] **Step 5: Add the theme acceptance test**

Add a test/helper that loads every bundled TOML + a synthetic pywal JSON + a minimal TOML, resolves every new role, and asserts:
1. no role is `#ff00ff`;
2. label text on its fill ≥ 4.5:1;
3. `focus_ring`, `rating`, board card border ≥ 3:1;
4. 8 label slots exist (or the documented fallback).

Run: `ctest --test-dir build -R tst_themeloader --output-on-failure`
Expected: PASS.

- [ ] **Step 6: Commit**

```bash
git add src/services/themeloader.* src/qml/theme/Theme.qml src/qml/components/QuillThemeBinding.qml themes dist tests/tst_themeloader.cpp
git commit -m "feat(theme): expose semantic knowledge roles with derived fallbacks"
```

---

## Task 2: KnowledgeStore and SQLite foundation

**Files:**
- Modify: `CMakeLists.txt` (add `Qt6::Sql`), `src/CMakeLists.txt`
- Create: `src/services/knowledgestore.h/.cpp`
- Create: `tests/tst_knowledgestore.cpp`
- Modify: `tests/CMakeLists.txt`

**Interfaces:**
- `explicit KnowledgeStore(const QString &dbPath, QObject *parent = nullptr)`
- `bool open(QString *error)`, `int userVersion() const`, `bool migrate(QString *error)`
- `QString fileIdForPath(const QString &path, QString *error)`
- `bool upsertFile(const QString &path, qint64 size, qint64 mtimeMs, const QString &mime, QString *error)`
- `bool relinkFile(const QString &oldPath, const QString &newPath, QString *error)`
- `bool setRating(const QString &fileId, int rating, QString *error)`
- `bool setTag(const QString &fileId, const QString &tag, int colorSlot, QString *error)` / `removeTag`
- `bool setTagColor(const QString &tagId, int colorSlot, QString *error)`
- `bool defineProperty(const QString &key, const QString &label, const QString &type, const QVariantList &options, QString *error)`
- `bool setValue(const QString &fileId, const QString &propertyKey, const QVariant &value, QString *error)`
- `QVariantMap knowledgeForPath(const QString &path, QString *error)`
- `bool savePage(const QString &fileId, const QString &markdown, QString *error)` / `QString pageForFile(...)`
- `bool saveView(const QVariantMap &view, QString *error)` / `QVariantList savedViews(...)`
- `QVariantList query(const QVariantMap &ast, int limit, int offset, QString *error)`

- [ ] **Step 1: Write failing store tests**

`tests/tst_knowledgestore.cpp` (temporary dir DB) must cover:
- fresh DB → `userVersion() == 1`, all tables exist;
- migration from a v0 DB rolls forward; forced migration error leaves the prior DB usable;
- foreign keys on; deleting a file cascades values/tags/pages;
- rating 0–5 accepted, 6 rejected;
- tag name uniqueness is case-folded;
- exactly-one-value property CHECK;
- Markdown round-trip (UTF-8, newlines, large text);
- duplicate content hash at two paths keeps two `file_id`s;
- `relinkFile` keeps the same `file_id` and updates `path_key`;
- missing file is marked, not deleted;
- second connection busy behavior returns a retryable error.

Run: `ctest --test-dir build -R tst_knowledgestore --output-on-failure`
Expected: FAIL (class missing).

- [ ] **Step 2: Add the schema and migrations**

Use the SQL from the architecture spec (`files`, `property_definitions`, `file_values`, `tags`, `file_tags`, `pages`, `saved_views`) plus `PRAGMA user_version=1`, WAL, foreign keys, busy timeout. Add `scope_key TEXT NOT NULL DEFAULT ''` to `property_definitions` (reserved for per-folder later). Add `color_slot INTEGER NOT NULL DEFAULT 0 CHECK (color_slot BETWEEN 0 AND 7)` to `tags`; enum option entries in `property_definitions.options_json` are `{value, label, slot}`.
Implement `migrate()` as sequential idempotent steps in one transaction; support a fresh DB and v0→v1; roll back on error.
Add `Qt6::Sql` to CMake and the QSQLITE plugin to packaging.

- [ ] **Step 3: Implement typed CRUD and lookup**

- Normalize path keys (absolute, canonical, no trailing slash; keep display path separately).
- `upsertFile` inserts or updates path/size/mtime/mime and `updated_ms`; never deletes knowledge.
- `knowledgeForPath` returns `{rating, tags:[...], values:{key:value}, pageCount, missing}`.
- `setValue` validates the property type before writing; parameterized SQL only.
- `query(ast, limit, offset)` compiles only the fixed operators/fields; bind every value; return rows + total.

- [ ] **Step 4: Run the tests**

Run: `ctest --test-dir build -R tst_knowledgestore --output-on-failure`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add CMakeLists.txt src/CMakeLists.txt src/services/knowledgestore.* tests/tst_knowledgestore.cpp tests/CMakeLists.txt
git commit -m "feat(store): versioned SQLite knowledge store"
```

---

## Task 3: KnowledgeService (worker, request IDs, fail-soft)

**Files:**
- Create: `src/services/knowledgeservice.h/.cpp`
- Modify: `src/main.cpp` (context property `knowledge`)
- Create: `tests/tst_knowledgeservice.cpp`
- Modify: `tests/CMakeLists.txt`

**Interfaces:**
- `Q_PROPERTY(bool ready ...)`, `Q_PROPERTY(QString error ...)`
- Signals: `fileKnowledgeChanged(QString pathKey)`, `savedViewsChanged()`, `propertyDefinitionsChanged()`, `databaseReadyChanged()`, `databaseErrorChanged()`
- `Q_INVOKABLE int setRating(QString path, int rating)` etc.; each returns a request id and emits `operationFinished(int id, bool ok, QString error)`.
- `Q_INVOKABLE void requestKnowledge(QStringList paths)` → `knowledgeBatchReady(QVariantList rows)` for the filesystem model cache.

- [ ] **Step 1: Failing service tests**

Cover: worker thread affinity; request ids are unique and results carry the right id; a slow request cannot consume another's result; DB open failure leaves `ready=false` and the app alive; errors are delivered on the GUI thread.

- [ ] **Step 2: Implement the worker facade**

One dedicated `QThread` with the store connection created/used/destroyed on it. Queue requests with IDs; marshal results to the GUI thread via signals. `requestKnowledge` batches paths and returns summaries. Never block the GUI.

- [ ] **Step 3: Register in `main.cpp` and test**

`shared->setContextProperty("knowledge", knowledge);` beside `metadataExtractor`.
Run: `ctest --test-dir build -R tst_knowledgeservice --output-on-failure`
Expected: PASS.

- [ ] **Step 4: Commit**

```bash
git add src/services/knowledgeservice.* src/main.cpp tests/tst_knowledgeservice.cpp tests/CMakeLists.txt
git commit -m "feat(service): async knowledge facade on a serialized worker"
```

---

## Task 4: File model knowledge cache and columns

**Files:**
- Modify: `src/models/filesystemmodel.h/.cpp`
- Modify: `src/qml/views/FileDetailedView.qml`
- Modify: `src/services/configmanager.h/.cpp` (column keys)
- Test: `tests/tst_filesystemmodel.cpp` (create if absent), `tests/tst_detailedview.cpp`

**Interfaces:**
- `void setKnowledgeService(KnowledgeService *service)`
- New roles: `KnowledgeSummaryRole` (QVariantMap), `RatingRole` (int), `TagsRole` (QStringList), `PageCountRole` (int)
- `Q_INVOKABLE void refreshKnowledgeForVisibleRows()`
- Column config accepts `rating`, `tags`, `pages`, and `prop:<key>`.

- [ ] **Step 1: Failing model tests**

Assert: roles return cached values; `knowledgeBatchReady` updates only matching rows and emits `dataChanged`; no SQL in `data()`; stale batch ignored by generation; sorting by rating works; a hidden folder row is not queried until visible.

- [ ] **Step 2: Implement the cache**

On `setRootPath`/visible range, request a batch for local paths only (skip `remote://`, `trash://`, archives). Store a lean per-row summary; merge in `data()`. On `fileKnowledgeChanged`, update the matching row.
Add column definitions in `FileDetailedView`: `rating`, `tags`, `pages`, and `prop:<key>` (delegate reads `model.knowledge[<key>]`).
Persist selected columns via `ConfigManager`.

- [ ] **Step 3: Run tests**

`ctest --test-dir build -R 'tst_filesystemmodel|tst_detailedview' --output-on-failure`
Expected: PASS.

- [ ] **Step 4: Commit**

```bash
git add src/models/filesystemmodel.* src/qml/views/FileDetailedView.qml src/services/configmanager.* tests
git commit -m "feat(model): join knowledge summaries into file rows"
```

---

## Task 5: Inspector, tags, rating, properties

**Files:**
- Create: `src/qml/knowledge/KnowledgeFilePane.qml`, `src/qml/components/TagChipInput.qml`, `RatingControl.qml`, `PropertyRow.qml`, `DateField.qml`
- Modify: `src/qml/Main.qml`, `src/qml/components/QuillThemeBinding.qml`
- Test: `tests/tst_knowledgeviews.cpp` (new)

**Interfaces:**
- `KnowledgeFilePane` properties: `paths: string[]`, `summary: var`, `readOnly: bool`
- Signals: `editRequested(path, field, value)`, `openPage(path)`
- All edits call `knowledge.*`; one undo step per bulk edit.

- [ ] **Step 1: Failing QML harness tests**

Cover: open inspector for one/many files; mixed values; edit rating/tag/status/text/date; one undo step for 12 files; Esc focus return; a11y names; no hardcoded colours; read-only in picker/remote/trash.

- [ ] **Step 2: Build the components**

- `TagChipInput`: type/filter/Enter add, Backspace remove, Left/Right chips, slot dot + label text, fill via `Theme.labelFill(slot)` and text via `Theme.labelText(slot)`; the slot is stored as an index, never a colour.
- `RatingControl`: 5 glyphs, text "3 of 5", 0–5 keys.
- `PropertyRow`: typed editors; Enter commit, Esc revert; Shift+Enter multiline text.
- `DateField`: locale/ISO/today/+3d, calendar popover, arrow keys.
- `KnowledgeFilePane`: sections header/tags/rating/status/properties/page/metadata/file info; Quill Collapsible; `Theme.tagFill`/`rating`/`focusRing` etc.
- Wire Ctrl+I and Ctrl+Shift+I; dock/overlay at <720 px; persist width in session.

- [ ] **Step 3: Run tests and commit**

`ctest --test-dir build -R tst_knowledgeviews --output-on-failure` → PASS.

```bash
git add src/qml/knowledge/KnowledgeFilePane.qml src/qml/components/TagChipInput.qml src/qml/components/RatingControl.qml src/qml/components/PropertyRow.qml src/qml/components/DateField.qml src/qml/Main.qml tests/tst_knowledgeviews.cpp tests/CMakeLists.txt
git commit -m "feat(ui): knowledge inspector with tags, rating and typed properties"
```

---

## Task 6: Pages

**Files:**
- Create: `src/qml/knowledge/PageEditor.qml`
- Modify: `src/qml/components/QuickPreview.qml`, `src/qml/Main.qml`
- Test: `tests/tst_knowledgeviews.cpp`

- [ ] **Step 1: Failing tests**

Markdown round-trip through the store; autosave debounce (500 ms) writes once; external file change shows the conflict banner; Esc returns focus; read-only for remote.

- [ ] **Step 2: Implement**

`PageEditor`: monospace, soft wrap, Edit/Preview/Split, Ctrl+Shift+M, list continuation, Tab indent, scoped Ctrl+B/I/K, `[[name]]` autocomplete; 500 ms autosave; status "Saving…"/"Saved hh:mm"; conflict banner Keep mine / Load theirs / Show diff; empty state.
Preview reuses QuickPreview's Markdown path (`Text.MarkdownText`, relative images).
Ctrl+Shift+P opens; QuickPreview Page tab.

- [ ] **Step 3: Run tests and commit**

```bash
git add src/qml/knowledge/PageEditor.qml src/qml/components/QuickPreview.qml src/qml/Main.qml tests/tst_knowledgeviews.cpp
git commit -m "feat(pages): per-file markdown editor with autosave and conflicts"
```

---

## Task 7: Saved views and typed query model

**Files:**
- Create: `src/models/knowledgequerymodel.h/.cpp`, `src/models/savedviewsmodel.h/.cpp`
- Create: `src/qml/knowledge/SavedViewsBar.qml`, `src/qml/knowledge/KnowledgeQueryEditor.qml`
- Modify: `src/qml/components/FilterPanel.qml`, `src/qml/Main.qml`
- Tests: `tests/tst_knowledgequery.cpp`, `tests/tst_knowledgequerymodel.cpp`

- [ ] **Step 1: Failing query tests**

AST validation: valid/invalid field+operator; every operator per type; SQL-injection strings bound as values; stable ordering; pagination; tag/property/date grouping; duplicate path/hash.
Model tests: roles, reset/insert, stale-result suppression, refresh/load-more, row invalidation on `fileKnowledgeChanged`.

- [ ] **Step 2: Implement**

`KnowledgeQueryModel`: `query` QVariantMap, `viewType`, `loading`, `error`, `count`; async `refresh()/loadMore()` with a generation token; lean row cache.
`SavedViewsModel`: list + CRUD, scope (folder/all), presentation JSON.
`SavedViewsBar`: chips, modified dot + text, Save/Save as/Revert, Alt+1..9, Ctrl+Shift+S, F2/Delete/reorder.
`KnowledgeQueryEditor`: AND/OR groups, property/tag/date/rating rows; extend FilterPanel with a Property row; validate before save.
Compile AST in C++; never SQL from QML.

- [ ] **Step 3: Run tests and commit**

`ctest --test-dir build -R 'tst_knowledgequery|tst_knowledgequerymodel' --output-on-failure` → PASS.

```bash
git add src/models/knowledgequerymodel.* src/models/savedviewsmodel.* src/qml/knowledge/SavedViewsBar.qml src/qml/knowledge/KnowledgeQueryEditor.qml src/qml/components/FilterPanel.qml src/qml/Main.qml tests
git commit -m "feat(views): saved views and typed knowledge queries"
```

---

## Task 8: Board, calendar and gallery views

**Files:**
- Create: `src/qml/knowledge/KnowledgeBoardView.qml`, `KnowledgeCalendarView.qml`, `KnowledgeGalleryView.qml`
- Modify: `src/qml/views/FileViewContainer.qml`, `src/qml/Main.qml`
- Test: `tests/tst_knowledgeviews.cpp`

- [ ] **Step 1: Failing harness tests**

Board: group by status, No status first, fixed card height, drag writes one undo step, Alt+Shift+Left/Right, focus moves.
Calendar: month grid on a date property, today ring+text, weekends, +N, drop sets date, non-editable dates refuse.
Gallery: lazy previews only for visible cards, S/M/L, captions, Space/arrow order.
Empty/loading/error states; keyboard; a11y names; bounded delegates.

- [ ] **Step 2: Implement**

All three consume `KnowledgeQueryModel`; use separate files loaded by `FileViewContainer` (never grow `Main.qml`).
Board groups by enum/text property from the query; calendar uses date-only semantics; gallery reuses thumbnail/PDF providers.
Wire Ctrl+4/5/6; add all to the shortcuts dialog.

- [ ] **Step 3: Run tests and commit**

```bash
git add src/qml/knowledge/KnowledgeBoardView.qml src/qml/knowledge/KnowledgeCalendarView.qml src/qml/knowledge/KnowledgeGalleryView.qml src/qml/views/FileViewContainer.qml src/qml/Main.qml tests/tst_knowledgeviews.cpp
git commit -m "feat(views): board, calendar and gallery for knowledge"
```

---

## Task 9: Quick Preview, shortcuts, accessibility and docs

**Files:**
- Modify: `src/qml/components/QuickPreview.qml`, `src/services/configmanager.*`, `config.toml.sample`, `src/qml/Main.qml` (shortcut dialog), `docs/knowledge-layer.md` (new)
- Test: `tests/tst_knowledgeviews.cpp`, `tst_configmanager.cpp`

- [ ] **Step 1: Failing tests**

Quick Preview tabs Preview/Page/Info; keys 0–5/T/P/I; shortcuts registered and rebindable; conflicts detected; a11y names; `reduce_motion` key honored; docs exist.

- [ ] **Step 2: Implement**

Add the tabs and fast keys; list everything in the shortcuts dialog under Knowledge; add `reduce_motion` (default false) and tiered motion; add `[shortcuts]` defaults; update `config.toml.sample`; write `docs/knowledge-layer.md` (data model, storage, export, backup, troubleshooting).

- [ ] **Step 3: Run tests and commit**

```bash
git add src/qml/components/QuickPreview.qml src/services/configmanager.* config.toml.sample src/qml/Main.qml docs/knowledge-layer.md tests
git commit -m "feat(knowledge): quick-preview tabs, shortcuts and docs"
```

---

## Task 10: Packaging, migration and performance hardening

**Files:**
- Modify: `scripts/build-appimage-local.sh`, Flatpak manifest, `CMakeLists.txt`, `src/CMakeLists.txt`
- Test: `tests/tst_knowledgestore.cpp`, packaging smoke scripts

- [ ] **Step 1: Package the SQLite driver**

Ensure `QSQLITE` is deployed in the AppImage/Flatpak and the AUR/Nix recipes. Fail soft at runtime if absent: `knowledge.ready=false` with a visible reason, file manager still works.
Run the AppImage startup smoke (`scripts/build-appimage-local.sh`).

- [ ] **Step 2: Upgrade test**

Create a 0.7.1-style profile with no `knowledge.sqlite`; launch the new build; assert the DB is created, settings/bookmarks/recents untouched, and a second launch reuses it.
Add a v1→v2 synthetic migration test.

- [ ] **Step 3: Performance gate**

Generate 10k and 100k synthetic records; measure query latency, result paging, memory and `EXPLAIN QUERY PLAN` for tag/property/date queries. Record the numbers in the PR; do not assert time in unit tests.

- [ ] **Step 4: Full gate and commit**

```bash
cmake --build build --parallel
ctest --test-dir build --output-on-failure
git add CMakeLists.txt src/CMakeLists.txt scripts flatpak tests
git commit -m "chore(knowledge): package sqlite, migration and performance gates"
```

---

## Self-Review

- **Spec coverage:** UX §2.1–2.8 → Tasks 5–9; §3 keyboard/state → Tasks 5, 8, 9; §4 theme → Task 1; architecture schema/services/query → Tasks 2, 3, 7; packaging/risk → Task 10.
- **Type consistency:** `KnowledgeStore` methods in Task 2 are the only SQL surface; Task 3 wraps them with request IDs; Task 4/7 consume `knowledgeBatchReady`/`operationFinished`; no task renames a field or method.
- **Review focus:** each risk has an owning test — identity/relink (Task 2), large folders (Tasks 4, 7, 10), theme fallback (Task 1), bulk undo (Tasks 5, 8), page conflict (Task 6), DB busy (Task 2), read-only contexts (Tasks 5, 6).
- **Proportion:** this plan references the 30k UX and 29k architecture specs rather than restating their rationale; task steps carry only the decisions implementers cannot infer.

---

## Execution Handoff

Plan saved to `docs/superpowers/plans/2026-12-05-hyprfm-knowledge-layer.md`. Please review it and choose:

- **Subagent-driven** — one fresh implementer per task, a fresh reviewer before the next, then a whole-branch review. Best for this plan: the C++/QML tasks depend on each other's exact interfaces, and a shipped mistake in the store or theme contract is expensive.
- **Native** — implement every task in one session, then one fresh reviewer on the branch. Faster, but the 11 tasks span C++, QML, SQLite, themes and packaging.

Recommendation: **Subagent-driven**, because Tasks 2–7 share the store/service/model contracts and each needs an independent review. Does the plan capture what you want, and which approach should we use?
