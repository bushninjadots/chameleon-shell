# Chameleon full audit: UX/UI, code, visual consistency · 2026-12-08

**Read-only.** Nothing has been changed yet; this is the list to choose fixes from.
Done together in herdr: Claude (t5w) coordinated, ran the live visual pass and reviewed the reactor; Codex (t5p)
reviewed code in services, components, bars, islands and overview; opencode (t5q) reviewed UX/UI consistency in
settings, hub, bento, launcher, panels, connections, wallpaper, music, relay, pet, stash and herdr. Each agent then
cross-checked Claude's visual findings against the code. Full write-ups with code quotes: `claude.md`, `codex.md`,
`opencode.md` in this folder. Screenshots: `shots/` (they show your own screen and wallpapers, so they stay local).

## In numbers

| | P0 broken | P1 wrong / risky | P2 inconsistent | P3 polish | total |
|---|---|---|---|---|---|
| Codex (code) | 0 | 11 | 10 | 0 | 21 |
| opencode (UX/UI) | 0 | 2 | 9 | 15 | 26 |
| Claude (visual + reactor) | 0 | 4 | 8 | 8 | 20 |
| **all** | **0** | **17** | **27** | **23** | **67** |

No crashes and no startup blockers. The problems are risky behaviour, wrong state shown to you, and a shell whose
surfaces were built at different times and no longer look or behave alike.

## What's wrong, in plain words

1. **Panels act on keys you didn't mean for them.** The power menu opens with Lock selected and Space fires it,
   so typing while it opens locks the PC (this happened twice during the audit). Launcher does the same with text.
   Stash does the opposite: it grabs the keyboard but nothing inside listens, so Esc does nothing until you click.
2. **Panels pile up.** Nothing closes the previous panel, so the power menu stayed open under six others.
3. **Some screens show stale or wrong state.** Privacy keeps showing old mic/camera state when a refresh fails;
   the wallpaper is recorded as applied before it is; a preset silently switches your wallpaper picker back;
   updates show "0" while still checking; notifications say "nothing yet" when DND is holding them.
4. **Two privacy/security items.** Google Lens uploads your screen crop to a third-party host (Uguu) before
   Google, without saying so; the lock screen can get stuck if you press Esc and retry quickly.
5. **Music plumbing has real bugs.** The MPD helper can hand a result to the wrong callback and stall the queue,
   flips "offline" every 10 s when the library is quiet, and lyric clicks can't seek (wrong field name).
6. **Every surface has its own look.** Four title styles, five close-button styles, ten label components, seven
   button components, three clock formats in two languages, chips with hit areas under the 24 px rule, help text at 9 px.

## Recommended fix waves

**Wave 1: safety and broken behaviour (all small)**
| id | what | effort |
|---|---|---|
| V-1 | Power menu: no armed action on open, 350 ms key grace, confirm suspend | S |
| V-4 + O-STASH-1 | One shared "keyboard overlay" helper: grace period on open, focus claimed, Esc + outside click close | S |
| V-3 | Reactor on the Top layer while pinned/open (it opens *under* windows now) | S |
| C-MEDIA-3 | Lyrics: read `t` not `time`; guard seek against NaN | S |
| C-MEDIA-2 | MPD idle timeout no longer looks like "offline" | S |
| C-WALL-3 | Presets keep your wallpaper picker choice | S |
| C-BAR-1 | Dot visualiser binding loop | S |
| C-OVERVIEW-1 | Canvas overview keeps selection by workspace id | S |
| O-UPD-1 | Upgrade can't be launched twice | S |
| O-PRIV-1, O-PRIV-2 | Privacy shows failures, marks stale rows, ON uses nominal colour | S |
| C-LENS-1 | Lens: say the image goes to a third-party host, or use the clipboard route | S |
| C-LOCK-1 | Lock screen: stay "cancelling" until PAM has finished before accepting a retry | M |

**Wave 2: correctness of the media / wallpaper services (medium)**
C-MEDIA-1 MPD runner owns one immutable request at a time · C-WALL-1 publish wallpaper only after the backend
accepts it · C-WALL-2 Skwd backend probe + result bridge · C-WALL-4 Wallhaven serialized saves and search
generations · C-MEDIA-4 lyrics: don't cache network failures · C-MEDIA-5 paused seek updates the lyric line ·
C-LENS-2 delete Lens temp screenshots · C-LENS-3 Lens picks the top window under the pointer ·
C-MEDIA-6 page the MPD library without pulling the whole catalogue each time · C-BAR-4 paused streams stop spectrum
sampling · C-BAR-2 focus leaves a control before it stops being focusable · R-4 art-cache misses expire.

**Wave 3: one design system across surfaces (the consistency pass)**
V-2 modal manager (one overlay at a time) · O-UX-1 shared `ChamLabel` / `ChamButton` / `SoloMenu` · V-5 one
`PanelHeader` (eyebrow + title + close) · V-7 one close affordance + Esc hint · V-6 one clock/date policy ·
O-CFG-1 help copy ≥ 11 px · O-CFG-2 24 px hit areas · V-8 truncated labels · V-10 + O-DAY-1 honest empty/loading states (DND in the live drawer) · C-MIXER-1 named mixer controls ·
O-DAY-3/4 drawer tabs and keyboard scrolling · O-DECK-1/2/3 deck empty state, hit areas, labels ·
V-9 hub contrast · C-BAR-3 mute isn't a fault colour · O-CONN-1 Bluetooth labels + keyboard Forget ·
O-WIFI-1 Wi-Fi scroll trap · O-TELEM-1 real network error in telemetry · O-COPY-1 one word per setting.

**Wave 4: polish, upgrades, structure**
V-11 + O-DASH-1 + O-NOTIF-1 product calls: one overview (a third, unmounted dashboard exists), one notification
drawer (two exist, chosen by bar skin) · V-12 clearer toggle states · V-13 stray desktop glyph ·
V-14 launcher layout · R-1..R-6 reactor polish · O-LAUNCH-1/2, O-WALL-T1, O-HERDR-1, O-BENTO-1 ·
C-ARCH-1 + O-ARCH-1 split the over-ceiling files (CanvasOverview 900, DynamicBar 728, NetworkService 497,
Launcher 483, WallpaperService 359, BarPopoutStage 368, LauncherWindow 354, BentoControlCenter 354).

## Every finding

| id | sev | area | finding | fix | eff |
|---|---|---|---|---|---|
| V-1 | P1 | Power menu | Opens with Lock armed and exclusive focus; Space/Enter fires at once; Lock/Suspend unconfirmed | No armed tile, key grace, confirm suspend | S |
| V-2 | P1 | All overlays | No mutual exclusion; power menu lingered under 6 panels | `Ui.openModal(name)` closes the others | M |
| V-3 | P1 | Reactor | Bottom layer: pinned dial and shelf sit under windows | Top while pinned/open | S |
| V-4 | P1 | Launcher, clip | Swallow typing the instant they open | Suppress typeahead only for IPC/non-hotkey opens (a grace period would eat intended typing) | S |
| C-MEDIA-1 | P1 | MpdService | Callback can be swapped mid-delivery; exception skips the pump | One in-flight job, snapshot cb, finally-pump | M |
| C-MEDIA-2 | P1 | mpd.py idle | 10 s socket timeout on idle = "offline" flap | Long idle read, distinct exit codes | S |
| C-MEDIA-3 | P1 | Lyrics | Parser emits `t`, player reads `time` → NaN seek, no progress | Use `t`, guard seek | S |
| C-WALL-1 | P1 | WallpaperService | `current` set before the renderer accepts | Pending vs committed state | M |
| C-WALL-2 | P1 | Skwd picker | Fails silently when absent; its picks bypass Chameleon | Probe + bridge + native fallback | M |
| C-WALL-3 | P1 | Presets | Applying a preset resets `wallpaperPicker`/`wallpaperStyle` | Preserve both keys | S |
| C-WALL-4 | P1 | Wallhaven | Rapid filter changes lose saves / show old responses | Serialize + generation ids | M |
| C-BAR-1 | P1 | Dot visualiser | Visibility ↔ settling binding loop (journal ×3) | Upstream demand flag | S |
| C-OVERVIEW-1 | P1 | Canvas overview | Selection is an index; model change retargets Enter | Select by workspace id | S |
| C-LENS-1 | P1 | Lens | Crop uploaded to Uguu before Google, undisclosed; Enter triggers it | Clipboard route or explicit notice | S |
| C-LOCK-1 | P1 | Lock screen | Cancel clears busy before PAM settles; fast retry can stick | Explicit cancelling state | M |
| O-STASH-1 | P1 | Stash | Exclusive keyboard, nothing focused, Esc dead, no outside close | Focus + grab/scrim | S |
| O-PRIV-1 | P1 | Privacy | Failed refresh/toggle hidden; stale mic/cam rows shown | Stale flag + `[!]` banner | S |
| V-5 | P2 | All panels | Four title styles | `PanelHeader` | M |
| V-6 | P2 | Clocks | 12 h / 24 h / fixed patterns; Spanish vs English dates | One clock + locale policy | S |
| V-7 | P2 | All panels | Five close styles, most panels no Esc hint | Header close + hint bar | S |
| V-8 | P2 | Edit dock, SYS.CFG | Edit dock chips elide (fixed 560 px row); SYS.CFG subtitle elides; "Drop to Cham" is unclear copy, not truncation | Wrapping Flow; changed-count badge; "Feed Cham" | S |
| V-9 | P2 | Control centre | Background text reads through the panel | Higher surface alpha / blur | S |
| V-10 | P2 | Notif, updates, switcher | Live drawer ignores DND; updates show 0 while checking; switcher fixed 410 px | Honest states, size to content | S |
| V-11 | P2 | Overview | Two different workspace overviews | Choose one | M |
| R-1 | P2 | Reactor shelf | Search shelf jumps full → fit | Keep last height while loading | S |
| C-MEDIA-4 | P2 | Lyrics fetch | Network failures cached as "no lyrics" for a day | Cache only real misses | M |
| C-MEDIA-5 | P2 | Lyrics | Paused seek leaves stale line | Recompute on seek | S |
| C-MEDIA-6 | P2 | mpd.py songs | Every page pulls the whole library | Cached index / server paging | M |
| C-BAR-2 | P2 | Bar focus | 53 Qt warnings: focus eligibility removed while focused | Move focus first | M |
| C-BAR-3 | P2 | Activity pill | Mute painted as a fault (warning) | Muted role | S |
| C-BAR-4 | P2 | AudioService | Paused stream keeps spectrum sampling | Running-stream demand | M |
| C-ARCH-1 | P2 | Structure | 5 files over ceilings (CanvasOverview 900) | Split along responsibilities | L |
| O-PRIV-2 | P2 | Privacy | ON state uses `Theme.signal` | `Theme.nominal` | S |
| O-CFG-1 | P2 | SYS.CFG | Help copy at 9 px | ≥ `Theme.sizeMd`; settle `sizeRead` | S |
| O-CFG-2 | P2 | Chips | 33 chips 17–21 px hit area (rule: 24) | 24 px hit, same visual | S |
| O-UPD-1 | P2 | Updates | Upgrade can double-launch | Bind `upgradePending` | S |
| O-CONN-1 | P2 | Bluetooth | Unlabelled actions; Forget mouse-only | Labels + focusable Forget | S |
| O-WIFI-1 | P2 | Wi-Fi list | Inner scroll traps the wheel | Grow to content | S |
| O-TELEM-1 | P2 | Telemetry | `lastError` hard-coded "" | Pass the real error | S |
| O-UX-1 | P2 | Primitives | 10 labels, 7 buttons, 3 copied menus | Shared primitives | M |
| C-LENS-2 | P2 | Lens | Full-screen temp PNGs never deleted | Per-job file ownership | M |
| C-LENS-3 | P2 | Lens | Click picks first matching rect, not the top window | Use stacking order | M |
| C-MIXER-1 | P2 | Mixer | Per-app mute/volume have no accessible names | Name from app | S |
| O-DAY-1 | P2 | Notification drawer (live) | No DND notice/toggle; "No notifications yet" under DND | DND bar + copy | S |
| V-12 | P3 | SYS.CFG toggles | ON/OFF hard to tell at a glance (wiring is correct) | Stronger ON fill | S |
| V-13 | P3 | Desktop | Stray bracket glyph at left edge | Find owner | S |
| V-14 | P3 | Launcher | Input, results, tabs, hints scattered | Anchor results to input | M |
| R-2 | P3 | Reactor | ⚙ and record switch float apart | One pill | S |
| R-3 | P3 | Reactor | Two tab cards stretch across the bar | Cap card width | S |
| R-4 | P3 | Art cache | `.none` never expires (also cached in QML) | TTL / db-change | S |
| R-5 | P3 | Art | New music needs art-prefetch by hand | Run on db change | M |
| R-6 | P3 | Titles | "1038 - Sonne - Caliban" raw title | Parse old naming in mpd.py | S |
| O-LAUNCH-1 | P3 | Lens | No image error state | Error branch | S |
| O-WALL-T1 | P3 | Wallhaven thumbs | Failed thumbnail = blank card | Unavailable state | S |
| O-HERDR-1 | P3 | Herdr card | Hover never released; tail poll continues | Release or pin | S |
| O-LAUNCH-2 | P3 | Clipboard | × delete loses focus | Refocus search | S |
| O-ARCH-1 | P3 | Structure | Launcher 483, LauncherWindow 354, Bento 354 | Split | M |
| O-COPY-1 | P3 | Copy | FLOAT FRAME/FLOATING, GRID/PINS, Top visible/Top bar | One word each | S |
| O-DAY-2 | P3 | Notification drawer | 63 px display title + bare icon close, one-off header | PanelHeader | S |
| O-DAY-3 | P3 | Notification drawer | Filter chips are buttons, not tabs with a selected state | Tab role + selected | S |
| O-DAY-4 | P3 | Notification drawers | History can't be scrolled/walked by keyboard | Keys + focus | S |
| O-NOTIF-1 | P3 | Notifications | Two drawers chosen by skin, different features | One drawer, skin styling | M |
| O-DASH-1 | P3 | Dashboard | 698-line unmounted prototype, a third overview | Mount or delete | M |
| O-DECK-1 | P3 | Command deck | Blank blade when nothing matches | "No matches" row | S |
| O-DECK-2 | P3 | Command deck | 18–20 px hit targets | 24 px hit | S |
| O-DECK-3 | P3 | Command deck | Three more inline label copies | Shared label | S |
| O-BENTO-1 | P3 | Bento seam | Bevel uses bar height, not chassis | Use body height | S |

## Systemic patterns (all three agreed)

- **No shared overlay contract**: focus, Esc, outside click, stacking and key grace are re-done per panel (V-1, V-2, V-4, O-STASH-1).
- **Process wrappers lack ownership**: per-job identity, cancellation, and distinct success / empty / error outcomes (C-MEDIA-1/2/4, C-WALL-4, O-PRIV-1).
- **Optimistic state**: the UI shows what was asked, not what happened (C-WALL-1/2, O-PRIV-1, V-10).
- **Primitive drift**: same job, many components, different sizes and a11y (O-UX-1, O-CFG-2, V-5, V-7).
- **Settling values feeding their own conditions**: binding loops and focus warnings (C-BAR-1, C-BAR-2).

## Not covered

Light themes and other presets, multi-monitor, most hover states, performance measurement (CPU/GPU), and
surfaces that would act on the system if opened (capture, record, lens, song-id). The live sweep stopped after the
power-menu lock.

## Process notes

- The first scope table missed modules/daybreak, notif, dashboard, deck, lens, mixer and lock/ (a counting error);
  a second pass covered them (14 findings above).
- Cross-checks corrected Claude's visual notes: the live notification drawer is Daybreak, not NotifHistory; the
  wallpaper-meta and Stash "truncations" were not truncations; the launcher should keep accepting typing.

- During the live sweep the power menu locked the session twice (V-1). Live checks of keyboard-grabbing surfaces
  should run only in an isolated QA copy from now on.
- Codex confirmed V-1, V-2, V-3, V-6 and R-4 in code and showed V-12 is visual only (downgraded to P3);
  opencode confirmed V-5, V-7, V-10 and parts of V-4/V-8.
