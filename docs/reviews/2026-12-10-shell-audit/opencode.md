# Shell audit — opencode (t66) — visual · UI/UX · a11y

**Date:** 2026-12-10 · **Scope:** hub, bento/control centre, launcher, notifications (toasts + history), island popups,
customizer/editor, overview, music.
**Lens:** rendered-design quality (contrast, hierarchy, density, hit areas, state colour), keyboard/pointer behaviour,
assistive-technology exposure, motion discipline. Operate mode per `PRODUCT.md`.
**Method:** read-only source + token analysis against `DESIGN.md`, `PRODUCT.md`, `ARCHITECTURE.md`, `CLAUDE.md`; contrast
maths through `services/theme/Contrast.js`; geometry read from the QML. **No code, state, service, git or overlay
changes were made.**

## Capture status (important)

Fresh QA screenshots were not possible in this session: the assigned surfaces are `PanelWindow` / `PopupWindow` layer-shell
hosts, and a QA copy under `QT_QPA_PLATFORM=offscreen` has no compositor to map or composite them (Quickshell exits
without a Wayland display). The 2026-12-08 shots are copied into `shots/` as `baseline-*` **reference only** — they are
not evidence for this round.

**Capture plan for the fix phase (owner: whoever has the display):** run a QA copy on the live session only with
Claude's go-ahead, open each surface through the QA copy's own IPC socket (never the live one), and `grim` the output
per surface. Required shots: launcher (apps + clip), hub, bento home + edit, notifications (toast + history), island
popouts (net/player/battery), overview, music (now playing / lyrics / queue), customizer (geometry + theme + auto-revert).
The findings below are all verifiable from the cited lines and tokens without a screenshot.

**Counts: P0 0 · P1 2 · P2 5 · P3 2**

---

### LAUNCH-1  [P1]  Launcher bypasses the adaptive scrim floor, so text contrast collapses on bright wallpapers
- **Area / file:** `modules/launcher/InkformStage.qml:47` (backdrop alpha), `:151` (search placeholder), `:167` `:214`
  (`Theme.muted` labels); contrast source `services/Theme.qml:91,98` (`hudScrimAlpha` 0.70, `glassFloor` 0.742).
- **Severity:** P1 · **Kind:** a11y / visual
- **Evidence:** the overlay paints `Qt.rgba(base, max(0.14, min(0.42, glassFloor * 0.52)))` — at the default tokens that is
  **α 0.386**, while the background-adaptive HUD floor is **α 0.70**. Over a white wallpaper the panel resolves to
  ≈`#A3A3A3`; `Theme.textSecondary` (white at its floored alpha) lands at ≈`#D6D6D6` → **≈1.6:1**, and full `Theme.text`
  is **≈2.4:1**. Both are far below 4.5:1. The 0.42 cap also means the launcher never uses the token designed for this
  exact situation (`hudScrim`), unlike the drawers it floats over.
- **Fix:** drive the backdrop from `Theme.hudScrim` (or `glassFloor` without the 0.52 factor), and switch text roles to the
  adaptive pair (`hudMuted`/hud text) when `WallpaperService.bgLuminance` is high. Keep the 0.14 minimum only for the
  no-blur path. Files: `modules/launcher/InkformStage.qml`, optionally a small `overlayInk` helper in `Theme.qml`.
  **Effort S**

### NOTIF-1  [P1]  Notification action buttons are 16–18 px tall
- **Area / file:** `modules/notif/NotifToasts.qml:193` (`height: 18`), `modules/notif/NotifHistory.qml:281` (`height: 16`).
- **Severity:** P1 · **Kind:** a11y
- **Evidence:** the toast's action chip is an 18 px rectangle wrapping a `PanelAction` that fills it; history action chips
  are 16 px. Both are below the 24×24 minimum in `DESIGN.md` §3 rule 3, and these are the *time-critical* targets
  (answer/reply/open) inside a card that auto-dismisses in 5 s (8 s critical). A near-miss dismisses the notification
  instead of acting on it.
- **Fix:** keep the 18/16 px visuals but give `PanelAction` a 24 px minimum hit rect (negative margins or a transparent
  24 px delegate), as the customizer cards already do. **Effort S**

### LAUNCH-2  [P2]  The default launcher is a full-screen 680–1160 px surface, not the compact one the product describes
- **Area / file:** `modules/Launcher.qml:24` (`launcherStyle` defaults to `"inkform"`), `modules/launcher/InkformLauncherWindow.qml:18`
  (anchors fill the screen), `modules/launcher/InkformStage.qml:53` (`min(1160, max(680, width-72))`); contrast:
  `modules/launcher/LauncherWindow.qml:20` (`implicitWidth: 460`) and its own header comment “≤ 460px”.
- **Severity:** P2 · **Kind:** ux / visual
- **Evidence:** the shipping default is a screen-covering modal with a 680 px floor; the classic 460 px launcher is now
  reachable only via `launcherStyle: "classic"`. `PRODUCT.md` describes the launcher journey as a compact panel and the
  panel ceiling elsewhere is 430. A 680 px floor also does not fit a 1280 px screen with margins, and the stage is centred,
  so search results are far from the pointer.
- **Fix:** make the intent explicit. Either (a) update `PRODUCT.md`/the comment and keep Inkform as the “arrival” surface,
  adding a `launcherStyle` control in SYS.CFG, or (b) cap the stage to the panel ceiling on small screens and offer compact
  as the default. **Effort S**

### LAUNCH-3  [P2]  Launcher smart actions are 20 px tall
- **Area / file:** `modules/launcher/LauncherSmartActions.qml:28` (`width: 30 + lbl.implicitWidth; height: 20`).
- **Severity:** P2 · **Kind:** a11y
- **Evidence:** SHOT / LENS / SONG are three icon+label triggers at 20 px height with a full-size `PanelAction`; below the
  24 px floor, and they sit at the end of the search row where a miss types into the query.
- **Fix:** 24 px hit area with the same 20 px visual (vertical negative margin on the action). **Effort S**

### HUB-1  [P2]  Note save errors render at 9 px, below the reading floor
- **Area / file:** `modules/hub/HubNotes.qml:93-99` (status line with `font.pixelSize: Theme.sizeSm` = 9).
- **Severity:** P2 · **Kind:** visual / a11y
- **Evidence:** `DESIGN.md` assigns 9 px to compact bar labels, drawer rows and badges; the note status line is the only
  place a save failure (`[!] …`) appears, and it is the smallest text in the panel. A fault message the user must read
  should not be sized as a badge value. The hub's other 9 px uses (timecodes, album meta) are metadata and are correct.
- **Fix:** render error/status copy at `Theme.sizeMd` (11) and keep 9 px for pure metadata; document `sizeRead` as the
  secondary-copy step in `Theme.qml`/`DESIGN.md` if 10 px stays. **Effort S**

### OVERVIEW-1  [P2]  The overview's primary workspace number is painted in the “disabled/passive” colour
- **Area / file:** `modules/overview/canvas/CanvasCard.qml:127-128` (number colour `Theme.muted` at rest) with the card's
  action at `:103-106`.
- **Severity:** P2 · **Kind:** visual
- **Evidence:** `DESIGN.md` scopes `Theme.muted` to “passive vernier ticks, structural dividers, disabled states only —
  never low-contrast interactive copy”. The workspace number is the card's primary identifier and the card is a
  focusable/clickable target; at rest it is the muted token while hover/selection jumps to `Theme.signal`. That makes the
  default state read as disabled and spends the selection colour on the label rather than the card.
- **Fix:** use `Theme.textSecondary` (or `Theme.text`) at rest and keep `Theme.signal` for the selection frame, not the
  numeral. **Effort S**

### CFG-3  [P2]  Auto-revert KEEP CHANGES / REVERT are 22 px tall
- **Area / file:** `modules/customizer/AutoRevertToast.qml:43-44` (`CustomizerChoice … height: 22`).
- **Severity:** P2 · **Kind:** a11y
- **Evidence:** this is the safety net for a live layout mutation with a 10 s countdown (`PRODUCT.md` “never strand the
  user”). The two recovery targets are 22 px, below the 24 px rule, and a miss during the countdown reverts the user's
  change. The toast is also the one UI where a misclick is unrecoverable.
- **Fix:** 24 px hit area (visual can stay 22) and confirm Enter = KEEP / Esc = REVERT is wired, so the safety path does
  not depend on pointer precision. **Effort S**

### MUSIC-1  [P3]  A few decorative music transitions ignore `Theme.reducedMotion`
- **Area / file:** `modules/music/AlbumDisc.qml:42` (1200 ms rotation behaviour), `modules/music/TabRail.qml:51,55`
  (400 ms slide), `modules/music/PlaylistsView.qml:88-89` (250 ms translate + fade).
- **Severity:** P3 · **Kind:** a11y
- **Evidence:** `MusicStage.qml:105-110`, `LyricsView.qml:24-25` and `NowPlaying.qml:26` correctly gate on
  `Theme.reducedMotion`/`live`; the hover/press transitions above do not. Reduced motion is applied inconsistently inside
  the same surface, so a user who enables it still gets sliding tabs and a rotating disc on hover.
- **Fix:** `Behavior … enabled: !Theme.reducedMotion` (or duration 0) on those four; keep the visual state changes.
  **Effort S**

### BENTO-1  [P3]  Layout-card focus target exposes instructions it cannot perform
- **Area / file:** `modules/bento/BentoBay.qml:192-194` (`activeFocusOnTab`, `Accessible.role: Accessible.Pane`,
  `Accessible.name: "Layout card X, Alt+Arrows to move, Delete to hide"`), keys at `:195`.
- **Severity:** P3 · **Kind:** a11y
- **Evidence:** the card is keyboard-focusable and the keys work, but the accessible role is a passive pane and the
  instructions live in the *name*. Screen readers announce a pane called “Layout card … Alt+Arrows to move, Delete to
  hide”; there is no action to invoke and the name changes with the data. The hide button is a separate `PanelAction`.
- **Fix:** keep the keys, move the instructions to `Accessible.description`, give the item `Accessible.Button`/ListItem
  semantics with `onPressAction` (hide or open the card), and keep the name to the card title. **Effort S**

---

## Checked, no new findings

- **Notifications:** countdown pauses on hover, focus and reply; critical 8 s vs 5 s; DND suppresses toasts; reduced
  motion respected; empty/loading states present. Only the hit areas (NOTIF-1) are an issue.
- **Island popouts:** `panelW` 320–360 (within 430), `focus: true`, Escape closes and returns keys to the bar module,
  keyboard-opened popouts restore focus. No issue found.
- **Bento edit mode:** cards are focusable, Alt+Arrows move, Delete hides, hide is labelled; labels use 8 px only for
  meta. Only the role/name issue (BENTO-1).
- **Hub:** claims exclusive focus on open, `forceActiveFocus` + `focusView`, Escape closes, responsive 1/2/3 columns,
  toggles are 40 px with checkable accessibility. No structural issue found.
- **Music:** 44 px accessible icon buttons with focus rings, tab rail supports Left/Right, lyrics/visualiser are gated.
  Only the decorative transitions (MUSIC-1).
- **Launcher:** focus is claimed and restored, Escape clears then closes, Alt+Enter web, Ctrl+Tab clip mode, rows are
  labelled. Only the overlay contrast and sizing above.

## Ambitions vs. the brief

The panels are, on the whole, carefully built: explicit focus ownership, accessible names on the primary actions, reduced
motion in the expensive visualisers, and no literal hex or font sizes in scope. The gaps are concentrated in **overlay
contrast over the wallpaper** (the one place the token system is bypassed) and **compact hit areas on transient, urgent
controls** — both cheap, high-value fixes.
