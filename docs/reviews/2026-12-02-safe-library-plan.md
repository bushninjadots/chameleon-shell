# Safe library companion — plan (2026-12-02)

Goal: a safe, legal e-book companion for Chameleon. **No shadow libraries, no
scraping, no credentials, no `sh -c`.** It indexes what you own, finds free
public-domain books, and links out to legal loans/stores for new releases.

## Scope

### Local library
- Index `~/Books` (configurable) for EPUB, PDF, MOBI, AZW3, FB2, CBZ.
- Extract title/author/cover from EPUB OPF; fall back to file name.
- Cache a JSON index in `~/.local/share/chameleon/library/` and refresh on demand.
- Open a book in Foliate, Readest or Calibre using Process argument arrays.
- Optional: read-later/open-with chooser.

### Public-domain search
- Project Gutenberg via Gutendex (`https://gutendex.com/books?search=…`).
- Standard Ebooks OPDS (`https://standardebooks.org/opds`).
- Open Library search (`https://openlibrary.org/search.json?q=…`).
- Internet Archive metadata/search, linking to its controlled lending page.
- Download only public-domain files from the source’s own HTTPS URL.

### New releases (legal only)
- Deep links for a local library card: Libby, Hoopla, CloudLibrary.
- Store/subscription links: Kindle, Google Play Books, Kobo, Bookshop.org,
  Everand, Perlego, O’Reilly.
- The app must not download copyrighted files from unauthorized sources.

## Architecture

- `modules/library/LibraryPanel.qml` — overlay/panel, search, grid/list, filters,
  local vs online tabs, empty/error/loading states.
- `modules/library/LibraryCard.qml` — cover, title, author, source badge, action.
- `services/LibraryService.qml` — local index, HTTPS requests, domain whitelist,
  open-in-reader actions, cached results.
- `tools/library-scan.py` — EPUB metadata/cover extraction, no network.
- `tools/library-check.mjs` — parser, whitelist, URL validation, offscreen QML.
- IPC: `chameleon library` opens the panel; `library search <q>` optional.

## Safety contract

- HTTPS only; allowlist: `gutendex.com`, `standardebooks.org`,
  `openlibrary.org`, `archive.org`, `books.google.com`, `libbyapp.com`,
  `hoopla digital`, `cloudLibrary`, `amazon.com`, `play.google.com`, `kobo.com`,
  `bookshop.org`, `everand.com`, `perlego.com`, `oreilly.com`.
- No `sh -c`; no shell strings; Process argument arrays only.
- No account credentials, cookies or tokens stored.
- No arbitrary URL download; only public-domain file URLs from allowlisted hosts.
- Reject non-HTTPS, path traversal and unknown hosts.
- No scraping HTML; use documented JSON/OPDS endpoints.

## UI direction

- Reuse Theme, AdaptiveContainer, HudFrame and BarPopoutStage; keep the compact
  JetBrains Mono hierarchy.
- A search-first panel: query, source chips, cover grid, local/online toggle.
- On a book: Open, Details, “Borrow on Libby/Hoopla”, “Buy”.
- Keyboard: `/` focus search, arrows move, Enter opens, Esc closes; accessible
  names and 24px targets.

## Tests / acceptance

- `library-check.mjs`: EPUB/OPF parse, index merge, URL/domain whitelist,
  non-HTTPS rejection, empty/error states.
- Offscreen QML: panel opens, search field focuses, results render, open-in-reader
  action called with an argument array.
- No QML warnings, no `sh -c`, no hardcoded hex, files within ARCHITECTURE
  ceilings.
- Manual: local books index, Gutenberg/Standard Ebooks metadata, Libby/Hoopla
  link opens in browser.

## Legal/ethical boundary

Public-domain and openly licensed books only for downloads. New copyrighted
books are reached through the user’s library card or a store/subscription; the
companion never bypasses paywalls or DRM.
