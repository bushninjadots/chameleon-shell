# HyprFM local knowledge layer — architecture plan

**Scope:** planning for the 0.7.1 source in this clone. Add a local, plugin-free knowledge layer for file properties, tags, ratings, saved views, per-file Markdown Pages, and board/calendar/gallery layouts. The feature has no network or remote-storage path. This document proposes extension points and implementation order; it does not change application code.

## Existing architecture and extension points

HyprFM is a Qt 6/C++17 + Qt Quick/QML application. `src/main.cpp` constructs process-wide services and exposes them as root QML context properties, then creates per-window models and context properties. `src/CMakeLists.txt` lists C++ sources and compiled QML files explicitly. Tests are Qt Test executables registered with CTest in `tests/CMakeLists.txt`.

| Area | Current owner / behavior | Knowledge-layer extension |
|---|---|---|
| Directory data | `src/models/filesystemmodel.{h,cpp}` is a `QAbstractListModel`; it exposes path, size, type, timestamps, MIME, permissions and preview capability roles. Its row details are lazy, scans are asynchronous, and `fileProperties(path)` is the existing properties entry point. | Keep filesystem enumeration authoritative. Add a separate knowledge model/query model keyed by local path; join knowledge roles only for visible rows or selected files. Do not make each directory scan hash every file or synchronously query SQLite in `data()`. |
| Search and filtering | `SearchService` + `SearchResultsModel` + `SearchProxyModel` implement name/content-like search/filtering (`src/services/searchservice.*`, `src/models/searchresultsmodel.*`, `src/models/searchproxymodel.*`). | Add a typed saved-view query format and a `KnowledgeQueryModel` (or a narrow proxy) for metadata/tag criteria. Reuse filesystem rows when browsing a directory; use a knowledge result model for collection-wide board/calendar/gallery results. Keep view query compilation out of QML. |
| Existing metadata | `src/services/metadataextractor.{h,cpp}` extracts image EXIF, audio tags, video, and PDF information; support is dependency-sensitive. `PreviewService` already uses it. `FileSystemModel::fileProperties()` supplies base, remote, and trash properties. | Reuse this extractor as an import/read-only source. Persist only user-authored values and explicitly opted-in snapshots; do not overwrite user fields with rescans. Run extractors off the UI thread and never make metadata extraction a prerequisite for opening a file. |
| Existing user data | `ConfigManager` owns TOML app preferences/bookmarks; `BookmarkModel` is in-memory and persisted through `ConfigManager`. `RecentFilesModel` persists recents separately. `TabModel`/`SessionState` own tabs and per-session zoom. | Keep knowledge data out of `config.toml`, `recents.json`, and session state. Give it its own versioned SQLite database under the XDG data directory. |
| Navigation/UI | `src/qml/Main.qml` is the large application window and owns dialogs/actions; `src/qml/components/Sidebar.qml` exposes quick access/bookmarks; `src/qml/views/FileViewContainer.qml` lazy-loads grid, detailed, and Miller views. `QuickPreview.qml` and the existing properties dialog cover preview and file properties. | Add a Knowledge entry point and dedicated QML components/views. Put query/view state in C++ models/services. Use existing file activation, selection, preview, sidebar, and properties entry points; avoid growing `Main.qml` with the board/calendar/page trees. |
| QML/C++ boundary | Shared services are context properties (`config`, `theme`, `metadataExtractor`, `fileOps`, etc.); per-window file/search/tab models are attached to a child `QQmlContext`. | A process-wide `KnowledgeService` owns the DB lifecycle and mutations. Per-window `KnowledgeQueryModel` instances own query results and paging. Expose both through explicit context properties in `main.cpp`; preserve the current process-shared/per-window ownership split. |
| Theme | `ThemeLoader` reads `[colors]` in TOML and emits `themeChanged`; `Theme.qml` forwards named properties and applies existing animations. Built-in and user theme directories are discovered in `main.cpp`. `ThemeLoader` resets to `s_defaults` before applying each file, so newly added semantic roles can have defaults for old/partial themes. | Add semantic knowledge roles to `ThemeLoader` properties/defaults and `Theme.qml`. Existing TOMLs remain valid because absent roles resolve to defaults. Add optional entries under each theme's existing `[colors]` table; no new theme format or plugin mechanism. |
| Build/package | CMake currently finds Qt Core/Gui/Qml/Quick/QuickControls2/DBus/Svg/Network/Concurrent, not QtSql. `src/CMakeLists.txt` enumerates sources and QML resources. The AppImage script deploys Qt plugins and shared libraries. | Select SQLite integration explicitly, add the database dependency to CMake and packaging, and verify the QSQLITE driver is in the produced AppImage if QtSql is selected. The user's installed 0.7.1 AppImage cannot load source-clone changes; each release gate must build and smoke-test a new AppImage. |

### Suggested dependency direction

```mermaid
flowchart LR
  QML[Knowledge pages and view components] --> Models[KnowledgeQueryModel / PageModel]
  Models --> Service[KnowledgeService API]
  Service --> Worker[Serialized SQLite worker]
  Worker --> DB[(XDG data: knowledge.sqlite)]
  Service --> FS[FileSystemModel / FileOperations signals]
  QML --> Theme[Theme.qml]
  Theme --> Loader[ThemeLoader + TOML]
  Meta[MetadataExtractor] --> Service
```

Keep this a modular monolith: knowledge is a service/model domain inside the existing process, with no plugin registry, daemon, cloud dependency, or second persistence stack.

## Persistence design

Database path: `QStandardPaths::writableLocation(QStandardPaths::AppDataLocation)/knowledge.sqlite` (confirm this resolves to the intended `~/.local/share/hyprfm` location for the packaged app and existing organization/application IDs). Create the parent directory with private user permissions. Enable `PRAGMA foreign_keys=ON`, WAL, a bounded `busy_timeout`, and schema versioning. Use one serialized writer connection on a dedicated worker thread; all connection creation/use/destruction stays on that thread. Do not share a `QSqlDatabase` connection across threads. WAL allows readers while the worker commits, but still has one SQLite writer and may have another HyprFM process open the DB; handle `SQLITE_BUSY` as a surfaced, retryable operation result.

Use SQLite with parameterized statements and explicit transactions. QtSql is the least code if the `QSQLITE` driver is packaged; otherwise use the system/bundled SQLite C library behind the same store boundary. The current CMake has no QtSql component, so dependency/plugin packaging is a real implementation task, not an existing capability.

### Proposed schema (initial migration)

```sql
PRAGMA user_version = 1;

CREATE TABLE files (
  file_id TEXT PRIMARY KEY,                 -- generated UUID; stable across rename when relinked
  path_key TEXT NOT NULL UNIQUE,             -- normalized local absolute path / file URL identity
  path TEXT NOT NULL,                        -- display/IO path (may retain user's path spelling)
  content_sha256 TEXT,                       -- nullable, computed asynchronously/on demand
  size_bytes INTEGER,
  mtime_ms INTEGER,
  mime_type TEXT,
  rating INTEGER CHECK (rating BETWEEN 0 AND 5), -- 0 means unrated
  missing_since_ms INTEGER,
  created_ms INTEGER NOT NULL,
  updated_ms INTEGER NOT NULL
);
CREATE INDEX files_content_hash ON files(content_sha256) WHERE content_sha256 IS NOT NULL;

CREATE TABLE property_definitions (
  property_id TEXT PRIMARY KEY,
  key TEXT NOT NULL UNIQUE,                  -- stable machine key, never a translated label
  label TEXT NOT NULL,
  value_type TEXT NOT NULL CHECK (value_type IN ('text','number','boolean','date','enum')),
  options_json TEXT NOT NULL DEFAULT '[]',
  searchable INTEGER NOT NULL DEFAULT 1,
  created_ms INTEGER NOT NULL,
  updated_ms INTEGER NOT NULL
);
CREATE TABLE file_values (
  file_id TEXT NOT NULL REFERENCES files(file_id) ON DELETE CASCADE,
  property_id TEXT NOT NULL REFERENCES property_definitions(property_id) ON DELETE CASCADE,
  value_text TEXT,
  value_number REAL,
  value_boolean INTEGER CHECK (value_boolean IN (0,1)),
  value_date TEXT,                           -- ISO-8601 local date; timezone policy explicit for datetimes
  updated_ms INTEGER NOT NULL,
  PRIMARY KEY(file_id, property_id),
  CHECK ((value_text IS NOT NULL) + (value_number IS NOT NULL) +
         (value_boolean IS NOT NULL) + (value_date IS NOT NULL) = 1)
);
CREATE INDEX file_values_text ON file_values(property_id, value_text);
CREATE INDEX file_values_number ON file_values(property_id, value_number);
CREATE INDEX file_values_date ON file_values(property_id, value_date);

CREATE TABLE tags (
  tag_id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  name_key TEXT NOT NULL UNIQUE,              -- normalized/case-folded for uniqueness/search
  created_ms INTEGER NOT NULL
);
CREATE TABLE file_tags (
  file_id TEXT NOT NULL REFERENCES files(file_id) ON DELETE CASCADE,
  tag_id TEXT NOT NULL REFERENCES tags(tag_id) ON DELETE CASCADE,
  created_ms INTEGER NOT NULL,
  PRIMARY KEY(file_id, tag_id)
);
CREATE INDEX file_tags_tag_file ON file_tags(tag_id, file_id);

CREATE TABLE pages (
  page_id TEXT PRIMARY KEY,
  file_id TEXT NOT NULL REFERENCES files(file_id) ON DELETE CASCADE,
  title TEXT NOT NULL,
  body_markdown TEXT NOT NULL DEFAULT '',
  sort_order INTEGER NOT NULL DEFAULT 0,
  created_ms INTEGER NOT NULL,
  updated_ms INTEGER NOT NULL
);
CREATE INDEX pages_file_order ON pages(file_id, sort_order, updated_ms);

CREATE TABLE saved_views (
  view_id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  view_type TEXT NOT NULL CHECK (view_type IN ('list','board','calendar','gallery')),
  query_json TEXT NOT NULL,                   -- validated, versioned filter AST; never raw SQL
  presentation_json TEXT NOT NULL DEFAULT '{}', -- sort, grouping, date field, visible properties
  sort_order INTEGER NOT NULL DEFAULT 0,
  created_ms INTEGER NOT NULL,
  updated_ms INTEGER NOT NULL
);
```

The `CHECK` arithmetic relies on SQLite treating booleans as integers; implementation should test NULL semantics carefully and preferably enforce the exactly-one-value invariant in the store's typed write API as well. If a custom property needs multi-values, model that as a deliberate schema extension rather than overloading the scalar row.

### Identity, hashes, moves, and deletion

- Treat the normalized absolute local path (`path_key`) as the primary lookup key. Store `content_sha256` as a version/relink hint, **not** as a unique identity: two distinct files can have identical bytes. Keep a generated `file_id` so tags, properties, and Pages survive a known rename/move.
- Hash only on an explicit identity/relink workflow or for selected files; compute in chunks off-thread. Cache by size + high-resolution mtime, then recompute when either changes. For very large files, expose “hash pending/unavailable” rather than blocking browsing. Do not hash the entire tree at startup.
- Connect the knowledge service to successful local file move/rename results (`FileOperations::pathsChanged`/operation completion; confirm exact old/new mapping semantics before implementation). Update `path_key` transactionally when the operation supplies a mapping. If a move is performed outside HyprFM, detect a missing old path and offer/manual-scan relinking by matching content hash; never silently merge identical-hash files.
- Mark files missing instead of deleting their data on a directory scan. Prune only through an explicit cleanup action. Trash and remote URI properties are outside the first release; the current filesystem model has separate remote/trash property paths.
- Keep per-file Pages as Markdown text in `pages.body_markdown` for atomic DB transactions and simple backup. This avoids sidecar collision/path renames. Add explicit Markdown import/export later if needed; attachment storage is a separate decision and should remain local-only.

### Migrations and saved-view safety

Use sequential, idempotent migrations in a dedicated `KnowledgeStore::migrate()` transaction, tracked with `PRAGMA user_version` (or a `schema_migrations` table; do not maintain both). For each migration test a fresh DB and each supported prior version. Roll back on any DDL/data-conversion error and leave the prior DB usable. Back up before a future destructive migration. `query_json` is a small versioned AST such as `{version:1, all:[{field:"tag",op:"has",value:"reference"}]}`; validate field/operator/type combinations, bind every value, and compile to a fixed SQL fragment set. Never deserialize user data as SQL or interpolate names/values into SQL.

## C++ interfaces and signals

Introduce focused backend classes; keep SQL out of QML and avoid turning `FileSystemModel` into a persistence owner.

- `src/services/knowledgestore.{h,cpp}`: DB open/close, migrations, typed CRUD, transactions, error/result values. Worker-thread-affine SQLite connection. Operations for file upsert/relink/missing, property definitions/values, tags, rating, pages, saved views, and query execution. All SQL is parameterized.
- `src/services/knowledgeservice.{h,cpp}`: QObject/QML-facing facade, process-wide; accepts request IDs and emits `operationFinished(id, ok, error)`, `fileKnowledgeChanged(pathKey)`, `savedViewsChanged()`, `propertyDefinitionsChanged()`, `databaseReadyChanged()`, `databaseErrorChanged()`. Queue work to the store worker and marshal results back to the GUI thread. Do not block QML handlers.
- `src/models/knowledgequerymodel.{h,cpp}`: per-window `QAbstractListModel` for a validated query/view. Roles include `fileId`, `path`, `name`, `mimeType`, `rating`, `tags`, group/date values, page count, and preview URL. Properties/signals: `query`/`queryChanged`, `viewType`/`viewTypeChanged`, `loading`/`loadingChanged`, `error`/`errorChanged`, `count`/`countChanged`; async `refresh()` and `loadMore()` with a generation token so stale results cannot replace a newer query. `data()` reads only its row cache.
- `src/models/pagedmodel` or a small `PageModel`: only if a file can have enough pages for a list; otherwise return that selected file's page collection as a `QVariantList` and keep one-page editing in a dedicated component.
- `src/services/metadataextractor.*`: keep as the extractor; call it from an explicit “read/import metadata” job. Move or wrap blocking `QProcess::waitForFinished` extraction away from the GUI thread before wiring extraction to bulk queries.
- `src/services/fileoperations.h`: `pathsChanged(const QStringList &paths)` and `operationFinished(...)` exist, but the inspected signal alone does not establish a reliable old-to-new mapping. Add a structured path mapping signal only after checking every copy/move/rename/trash/undo path. Never infer a rename from unordered path lists.

Register sources in `src/CMakeLists.txt`; expose the shared service beside `metadataExtractor` in `src/main.cpp`. Create one query model per window beside each existing `FileSystemModel`/search model and expose it in that window's `QQmlContext`. Add QML files to `qt_add_qml_module`'s `QML_FILES` list. Keep the four existing filesystem models independent; knowledge UI must not change picker semantics.

## QML and feature map

| File | Planned role |
|---|---|
| `src/qml/Main.qml` | Add a Knowledge navigation action/page host and selected-file route. Keep detailed board/calendar/editor components out of this already-large root. |
| `src/qml/components/Sidebar.qml` | Add a collapsible Knowledge section with All files/saved views and tag navigation. Persist only navigation preferences through `ConfigManager`, not metadata records. |
| New `src/qml/knowledge/KnowledgeHome.qml` | Saved-view picker, create/edit view flow, empty/error/loading states. |
| New `KnowledgeBoardView.qml` | Group cards by a selected enum/text property; drag/drop writes through the service and reports failures. |
| New `KnowledgeCalendarView.qml` | Month/week navigation over a selected date property; define timezone/all-day semantics before coding. |
| New `KnowledgeGalleryView.qml` | Reuse the existing thumbnail/PDF preview providers; request previews only for visible cards. |
| New `KnowledgeFilePane.qml` | Tags, rating, custom properties, extracted metadata with provenance, page list/editor. Reuse `QuickPreview` and existing properties dialog behavior where appropriate. |
| New `KnowledgeQueryEditor.qml` | Typed filter builder (AND/OR groups, field/operator/value), no user SQL. |
| `src/qml/theme/Theme.qml` | Add semantic color aliases; components consume these tokens, not raw hex values. |
| `src/qml/Quill/*` | Reuse for the Markdown page editor only if Quill supports the required Markdown source fidelity. Otherwise use a dedicated editor/preview path; do not silently make an HTML-only editor the source of truth. |

The existing Properties dialog in `Main.qml` already displays filesystem/EXIF/audio/video/PDF fields. Treat knowledge values as a separate editable section and keep system properties read-only. Add a “Knowledge”/“Page” action without replacing the current properties action or file picker.

## Performance and correctness plan

1. **UI-thread budget:** DB open/migration may happen once during startup but should be bounded and report a nonfatal disabled state if the DB cannot open. Bulk queries, hash reads, and extractors run in workers. No synchronous query/hash/extractor call from QML `onClicked`, model `data()`, or a view delegate.
2. **Bounded results:** saved views page results (e.g. 100–250 rows per batch), sort with indexed columns, and lazy-load more. Board/calendar group queries should aggregate in SQL and cap displayed cards/events. Gallery asks preview providers only for visible items.
3. **Incremental work:** Do not crawl roots on startup. Index/update a file on user interaction, explicit “add folder to library,” or successful known file operation. Debounce watcher bursts. Use generation IDs/cancellation for query and scan results.
4. **Database:** WAL, foreign keys, busy timeout, short transactions, and indexes aligned with shipped query operators. Measure `EXPLAIN QUERY PLAN` for common tag/property/date queries against synthetic 10k/100k file data before expanding indexing. Keep FTS optional and local; only add after deciding which fields/pages are indexed and documenting rebuild cost.
5. **Memory:** Keep query model rows lean; store tag/property summaries only for returned rows. Avoid one QObject per file/property/tag. Cache stable property definitions and invalidate by signals.
6. **Observability:** Track operation duration, rows, DB busy/error class and cancellation in debug logs; never log page contents or sensitive property values. Add a developer-only benchmark fixture instead of timing-based unit-test assertions.

## Theme integration

The existing contract is explicit: `ThemeLoader` exposes named `Q_PROPERTY(QColor ... NOTIFY themeChanged)` values from `s_defaults`; `Theme.qml` aliases `theme.*`; each TOML has `[colors]`; and `ThemeLoader` watches both the selected file and parent directory so atomic replacement re-arms the watcher. Keep that contract.

Proposed semantic roles (names to align with final UX):

- `knowledgeSurface` — page/editor/card background; fallback to `surface`.
- `knowledgeRaised` — selected card/popover background; fallback to `overlay`.
- `knowledgeBorder` — dividers and neutral card outline; fallback to `overlay`.
- `tagBackground` / `tagText` — neutral tag defaults derived from `accent` and `base` with readable contrast.
- `rating` — star/highlight color; fallback to `warning` or `accent` after contrast review.
- `calendarToday` — current-date marker; fallback to `accent`.
- `boardColumn` — neutral column header; fallback to `surface`.

For each new role: add a named default to `ThemeLoader::s_defaults`, a `Q_PROPERTY` + accessor in `themeloader.h`, a `Theme.qml` alias, and optionally a matching key in every `themes/*.toml [colors]`. Existing user themes that lack the new keys remain valid because each load begins from the defaults. Provide the example theme with all semantic names. Keep the theme roles semantic rather than adding separate colors for every component state. Verify light themes and contrast, not only Nord/Catppuccin dark themes.

Live reload is already supported for the selected TOML file, including atomic replacement via watching the containing directory; the config `themeChanged` property notification is the binding invalidation path. Extend `tst_themeloader` to verify explicit custom values, partial-theme fallback, invalid values falling back, and atomic replacement updates the new `Theme.qml`-visible properties without restart. The 0.7.1 AppImage will require rebuilding before these aliases/roles are available to the user.

## CTest additions and gates

Add focused Qt Test targets in `tests/CMakeLists.txt`, matching current project style (each target links only its required Qt modules and source files).

| Target / gate | Required coverage |
|---|---|
| `tst_knowledgestore` | Fresh DB schema; migration from each supported prior version; rollback on forced migration error; foreign keys; concurrent/open-busy behavior; typed property constraints; tag uniqueness; rating range; Markdown round-trip; delete/relink transaction; duplicate content hash at distinct paths; path rename preserves `file_id`; malformed/future schema safely disables knowledge without damaging data. |
| `tst_knowledgequery` | Valid AST compilation, all supported operators/types, SQL injection strings are bound as values, invalid field/operator rejected, stable ordering/pagination, tag/property/date grouping, duplicate path/hash behavior. |
| `tst_knowledgeservice` | Worker thread affinity, request IDs, success/error signals on GUI thread, cancellation/generation behavior, DB error is nonfatal, one operation cannot consume another request's result. |
| `tst_knowledgequerymodel` | Correct role names/values, reset/insert notifications, async stale-result suppression, refresh/load-more, property/tag updates invalidate affected rows. |
| `tst_knowledgeviews` (QML harness) | Sidebar route, saved view selection, board drag writes, calendar date selection/timezone edges, gallery lazy previews, empty/loading/error states, keyboard navigation and selection. |
| Extend `tst_themeloader` | New roles from a full TOML, old/partial TOML fallback, invalid color fallback, light/dark theme values, file replacement/live reload, `themeChanged` count. |
| Existing regression gates | `tst_filesystemmodel`, `tst_detailedview`, `tst_millerview`, `tst_viewcontextmenu`, `tst_previewservice`, `tst_mainwindow`, `tst_themeloader`; full `ctest --output-on-failure`; packaged AppImage smoke test from `scripts/build-appimage-local.sh`. |

Run build + tests in a fresh build directory after adding QtSql/SQLite and new resource files. For performance claims, capture a baseline first; report query timings and memory for 10k/100k synthetic records separately from correctness tests.

## Risks and open decisions

1. **Identity after external moves:** path is the reliable local key, but outside moves cannot be mapped with certainty. Hash relinking can confuse duplicate files. Keep the user in control; never auto-merge by hash.
2. **Hashing cost:** hashing large/video files can dominate I/O. Lazy/background hashing, cancellation, progress, and explicit limits are needed; it must not block first render or directory navigation.
3. **Concurrent process instances:** SQLite handles multiple processes but has a single writer. WAL/busy timeout and queued retry UI need tests; avoid long-running read transactions.
4. **Metadata provenance:** embedded metadata may be extracted repeatedly or become stale. Decide which imported fields are snapshots, which values remain live/read-only, and how conflicts with user-authored values are shown.
5. **Deletion/privacy:** decide retention behavior, cleanup UX, database backup/export, and whether pages contain sensitive information. Do not delete knowledge automatically when the underlying file disappears.
6. **Query semantics:** define tag case-folding, property cardinality/type conversion, empty values, timezone/date-only behavior, rating scale, board grouping for missing values, and saved-view compatibility/versioning before shipping.
7. **Markdown editing:** Quill is an existing QML submodule, but its source fidelity/Markdown support must be verified before choosing it. Decide autosave cadence, conflict behavior for simultaneous windows, and attachment handling.
8. **Packaging:** SQLite or the Qt SQL driver must be present in the AppImage and Flatpak/AUR paths. Runtime should fail soft if the store cannot open. The user’s current 0.7.1 AppImage will not gain this feature until a new package is installed.
9. **Schema lifetime:** saved views and custom definitions need stable machine keys and forward-compatible migrations. Never use translated UI labels as persisted IDs.
10. **Accessibility/scale:** board/calendar/gallery need keyboard equivalents; 100k-file result sets need pagination and virtualization rather than delegate instantiation for every match.

## Phased task list with dependencies

| Phase | Deliverable | Depends on | Gate |
|---|---|---|---|
| 0. Product/data contracts | Decide local-library scope, canonical path rules, supported file types, tags/property cardinality/types, rating range, missing-file retention, date/timezone semantics, Markdown/attachment policy, AppData path. | None | Reviewed ADR/data contract; no source changes until identity and retention decisions are explicit. |
| 1. Persistence foundation | SQLite dependency and packaged driver; `KnowledgeStore`; versioned schema and transactions; DB path and fail-soft startup. | Phase 0 | `tst_knowledgestore` migration, rollback, CRUD, constraints, two-connection busy behavior; packaged smoke confirms driver. |
| 2. Service/API | `KnowledgeService`, serialized worker, typed async results/signals, error mapping, operation IDs. | Phase 1 | `tst_knowledgeservice`; thread-affinity and cancellation checks; app still starts if DB unavailable. |
| 3. File identity + metadata | Path registry, selected-file lazy hash, known move mapping, missing-file retention, extractor import/provenance. | Phase 2 | Duplicate-hash and relink tests; no startup crawl; metadata work off GUI thread; existing filesystem/preview tests pass. |
| 4. Tags, ratings, custom properties, Pages | CRUD APIs and local editor/pane; autosave and error handling; existing properties view integration. | Phases 2–3 | Store/model tests + QML harness; reopen DB retains data; no writes to the original file. |
| 5. Saved views/query model | Versioned AST validator/compiler, indexed filters, pagination, saved-view CRUD. | Phases 1–2 and field contracts from 0 | Query compiler tests, injection tests, stable pagination; `EXPLAIN QUERY PLAN` review on fixtures. |
| 6. Board/calendar/gallery | Separate virtualized QML presentations consuming `KnowledgeQueryModel`; move/card/date interactions. | Phases 4–5 | QML harness, keyboard/accessibility coverage, bounded delegate count, preview remains lazy. |
| 7. Theme roles | Extend `ThemeLoader`, `Theme.qml`, example and bundled TOMLs; live reload/fallback tests. | UI semantic palette chosen; can proceed parallel to 4–6 once tokens are agreed | `tst_themeloader` full/partial/invalid/atomic-replace cases; dark and light review. |
| 8. Release hardening | Full CTest, AppImage/Flatpak/AUR dependency checks, migration upgrade test, backup/export docs, 10k/100k query and memory benchmark. | Phases 1–7 | Fresh packaged install and existing 0.7.1 user-data upgrade; performance report and recovery path reviewed. |

## Source evidence consulted

- App version/build and explicit test setup: `CMakeLists.txt`, `src/CMakeLists.txt`, `tests/CMakeLists.txt`.
- Service/model construction and QML registration: `src/main.cpp` (shared services near ConfigManager/ThemeLoader construction; per-window filesystem/search models and contexts later in the file).
- File roles and property endpoint: `src/models/filesystemmodel.h` and `.cpp` (`fileProperties`, local/remote/trash branches).
- Metadata/preview boundary: `src/services/metadataextractor.h/.cpp`, `src/services/previewservice.*`, `src/qml/components/QuickPreview.qml`.
- Search and result models: `src/services/searchservice.*`, `src/models/searchresultsmodel.*`, `src/models/searchproxymodel.*`.
- Navigation and views: `src/qml/Main.qml`, `src/qml/components/Sidebar.qml`, `src/qml/views/FileViewContainer.qml`, `src/qml/views/FileGridView.qml`, `FileDetailedView.qml`, `FileMillerView.qml`.
- Theme and QML APIs: `src/services/themeloader.h/.cpp`, `src/qml/theme/Theme.qml`, `themes/*.toml`, `tests/tst_themeloader.cpp`.
