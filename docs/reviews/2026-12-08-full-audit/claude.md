# Claude (t5w): live visual pass, cross-surface consistency, reactor review

Evidence: `shots/` (grim of the running shell, 2026-12-08 16:28, eDP-1 1920×1080, current Matugen theme). The shots show
the user's own screen and wallpapers: **keep them local, never publish.** Surfaces were opened with `qs ipc`.
The sweep was stopped after the power-menu incident below. Not covered: light themes / other presets, multi-monitor,
hover states of most panels.

## Incident during the audit
Opening the power menu on the live session (`qs ipc call chameleon power`) while the user was typing in a terminal
**locked the session twice** (journal: `hypr-usb-guard lock`, unlock, lock). Root cause is V-1 below.

---

### V-1  [P1]  Power menu acts on the user's typing: Space/Enter on the pre-selected LOCK tile fires at once
- where: modules/PowerMenu.qml:117 (`WlrKeyboardFocus.Exclusive`), :146-148 (Return/Enter/Space → `activate(currentIndex)`),
  currentIndex starts at 0 = lock; lock and suspend need no confirmation. state: just opened.
- what: the overlay steals the keyboard the instant it opens, so a word typed elsewhere ("…approvals so i dont…") hits
  Space → LOCK. Letters H/J/K/L move the selection, so the next Space can land on any tile. Reboot/shutdown have a
  confirm step, lock/suspend do not. Shots 06-power, 07-privacy.
- why: a stray keypress locks or suspends the machine (suspend loses unsaved network sessions).
- fix: ignore key activation for ~350 ms after open; start with no tile armed (first arrow/letter selects, second
  confirms); require a confirm for suspend too; show the [L]/[Z]… letters as direct shortcuts only after a selection. (S)

### V-2  [P1]  Overlays don't close each other: the power menu stayed up under six other surfaces
- where: services/Ui.qml (no mutual exclusion / `closeOthers`); each panel owns its own `xOpen` flag.
- what: after the power menu opened, setups, updates, switcher, stash, edit mode, reactor and SYS.CFG all opened **on top
  of it** and it stayed visible behind them (shots 08–18). Several keyboard-exclusive layers can be up at once and
  focus goes to whichever mapped last.
- why: stacked modals, focus confusion, the dangerous menu lingers half-hidden.
- fix: one `Ui.openModal(name)` that closes the other modal surfaces (power, launcher, settings, switcher, setups,
  updates, notifications, hub); keep non-modal islands exempt. (M)

### V-3  [P1]  Corner Reactor is on the Bottom layer: when pinned with Alt+M it opens *under* windows
- where: modules/reactor/CornerReactor.qml:29 `WlrLayer.Bottom` (the file's own header comment, line 8, says Top).
- what: in shot 15 the opened bar is ghosted behind the terminal; on a tiled desktop the dial and its shelf are covered.
- fix: Top layer while pinned/open/shelf-open, drop back to Bottom when idle (bind the layer to `content.pinned ||
  content.want`). (S)

### V-4  [P1]  Launcher and clipboard take typed text the moment they map
- where: Launcher (shots 01/02) shows the user's typing ("so i") in the query; same Exclusive-focus pattern as V-1.
- what: harmless here (a search), but the same hazard: any IPC/hotkey open mid-typing swallows keystrokes.
- fix: covered by the V-1 grace period applied to every Exclusive-focus surface via one shared helper. (S)

### V-5  [P2]  Four different panel-title styles
- Huge display sans: NOTIFICATIONS (shot 05), "Control centre" (03).
- Small bold sans: "Window switcher" (12), "Updates" (09).
- Mono uppercase eyebrow: `:: SYS.CFG`, `INKFORM // OVERVIEW`, `INKPLATE`, the lock screen's `AUTH // BENDER`.
- No title at all: setups (08), power (06), stash (13).
- fix: one `PanelHeader` component (eyebrow + title + close) with the DESIGN.md scale; pick the mono eyebrow +
  display title pairing the newer surfaces use. (M)

### V-6  [P2]  Clock and date formats and language differ between surfaces
- Bar: `04:28 PM` (12 h). Control centre: `16:28:21` + "martes, diciembre 8" (Spanish, from the system locale).
  Overview: `16:28:37` / "TUE 8 DEC". Lock: `04:28 PM` / "TUESDAY, DECEMBER 8". Calendar heading "diciembre 2026",
  weekday row "lun mar mié…".
- fix: one `Theme.clock24` + one locale source (Qt.locale() from a setting) used by every clock/date; the UI copy is
  English, so default dates to English unless the user picks otherwise. (S)

### V-7  [P2]  Close affordances differ everywhere
- Boxed ✕ (notifications), bare ✕ (hub, wallpaper), text "Close" button (stash), `ESC CLOSE` hint only (launcher),
  nothing visible (setups, power, switcher, updates).
- fix: the V-5 header carries the close; every overlay also lists Esc in a shared hint bar. (S)

### V-8  [P2]  Truncated labels
- Edit mode toolbar: "FLUSH ED…", "CENTER N…" (shot 14). Stash: button "Drop to Cham" (13).
  SYS.CFG subtitle "NOTCH · BOTTOM OFF · 43 CHA…" (18). Wallpaper info: "PRINT 1094 / 34931696 × 1131" runs two
  values together (10).
- fix: shorter copy or let the toolbar wrap; give the wallpaper meta a separator. (S)

### V-9  [P2]  Control centre panel is too transparent: the terminal text behind reads through the content
- shot 03: terminal lines are legible through the calendar, notes and quick settings.
- fix: raise the hub scrim/surface alpha (or blur when `Theme.blur`); keep text contrast ≥ 4.5:1 over any wallpaper. (S)

### V-10  [P2]  Empty / loading states that say the wrong thing
- Notifications drawer: "No notifications yet" while DND is on; it should say notifications are being held by DND,
  with a toggle (05).
- Updates: "Repo 0 · AUR 0" shown while still "Checking for updates…", and Refresh/Upgrade are enabled mid-check (09).
- Window switcher: a 300 px tall panel for two windows (12), the same fixed-height problem the music shelf had.
- fix: loading shows "—", buttons disabled while checking; DND copy; content-sized lists. (S)

### V-11  [P2]  Two different workspace overviews
- `chameleon workspaces` = full-screen node graph "INKFORM // OVERVIEW" (11); `overview toggle` = top strip of
  workspace cards (17). Different looks, overlapping job, different keys.
- fix: decide which is the overview; make the other a mode of it or remove it (product call). (M)

### V-12  [P2]  SYS.CFG quick-switch toggles read ambiguously
- shot 18: "Desk pet ON" shows a white knob on dark, "Blur OFF" shows a pink-filled track; the accent reads as "on" in
  other surfaces. Text says ON/OFF but colour points the other way.
- fix: ON = Theme.nominal fill, OFF = hairline outline, per CLAUDE.md colour roles. (S)

### V-13  [P3]  Stray artifacts on the desktop
- a small bracket glyph floats at the left edge (x≈0, y≈690, shot 00) and the idle reactor dial sits faintly over the
  bottom-left window content. Check FaultlineBorders / side rail handle.

### V-14  [P3]  Launcher layout is scattered
- input centred on the particle ring, results panel offset right, mode tabs bottom-left, key hints bottom-right (01):
  the eye travels across the whole screen. Anchor results under the input.

---

## Corner Reactor (code review of my own recent work)

### R-1  [P2]  Search shelf jumps from full height to fit after results arrive
- modules/reactor/ReactorShelf.qml `wantH`: paged+loading → 440, then a 2-result search shrinks to ~180.
- fix: keep the previous height while loading instead of 440. (S)

### R-2  [P3]  Dial buttons (⚙, record switch) float separately on the rim; group them in one pill (proposed earlier).

### R-3  [P3]  Bar tab cards spread to the full width with two items (UP NEXT with 2 songs leaves a big gap).
- fix: cap card width (~260 px) and left-align.

### R-4  [P3]  Art cache never re-checks a miss
- tools/mpd.py art_for writes `.none` forever; a song that later gets embedded art keeps the placeholder.
- fix: give `.none` a TTL (7 days, like cover-fetch) or key it on the file's mtime. (S)

### R-5  [P3]  New music needs `tools/art-prefetch.py` run by hand
- fix: run it from MpdService after an MPD `database` idle event, throttled, gated on the reactor/music being used. (M)

### R-6  [P3]  Untagged "1038 - Sonne - Caliban" shows the raw name as its title
- the old "N - Title - Artist" pattern is only parsed by art-prefetch.py, not by mpd.py `clean_file_title`. (S)

## Cross-surface matrix (from the shots)

| surface | title style | close | Esc hint | sized to content | keyboard grab on open |
|---|---|---|---|---|---|
| launcher / clip | none (input) | hint only | yes | yes | yes (swallowed typing) |
| control centre | huge sans | ✕ | no | n/a | — |
| music | none | — | no | n/a | — |
| notifications | huge sans caps | boxed ✕ | no | n/a | — |
| power | none | none | no | yes | **yes, acts on Space** |
| setups | none | none | no | yes | yes |
| updates | small sans | none | no | no (big empty) | — |
| wallpaper | mono eyebrow | ✕ | yes | n/a | yes |
| workspaces overview | mono eyebrow | hint | yes | n/a | yes |
| window switcher | small sans | none | no | no | yes |
| stash | none | "Close" text | no | yes | — |
| edit mode | mono label | DONE | no | — | — |
| SYS.CFG | mono eyebrow | ✕ | yes | n/a | — |
| reactor | none | ✕ in shelf | Esc | yes | on demand |
