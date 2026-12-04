# New surfaces: keep / merge / remove, and settings IA audit

**Tree**: 1cc7a91 chore(zen): sync the live matugen palette + uncommitted round-2 wave 1 · **Task**: CHAM-R2-CLAUDE (lane expanded to the whole SYS.CFG panel) · **Date**: 2026-12-05
**Mode**: impeccable Operate (task completion, scanability and consistency come before expression), aligned to PRODUCT.md (keyboard-first power user, instant runtime customisation, 10 s auto-revert) and DESIGN.md.
**Phase 1 = audit only.** No code changed for this document. Verdicts: **KEEP** · **MERGE** (into what) · **MOVE** (same feature, better home) · **REMOVE** · **NEEDS-USER** (a product decision; nothing removed until answered).

---

## 1. Inventory and verdicts: new pen surfaces

| Item | What it is | Verdict | Why |
|---|---|---|---|
| Control Hub (modules/hub) + panels (wifi, bt, audio, music, system) | Full-screen control centre; the only control surface while a themed bar replaces the classic bar (Bento lives inside the classic bar) | **KEEP** | Without it the themed looks have no Wi-Fi, mixer or Bento shortcuts. **NEEDS-USER (later)**: Hub and Bento show the same services in two layouts. Keep both for now, since each belongs to its bar family. |
| Daybreak bar + Faultline bar (modules/daybreak) | Two of the 8 looks; every edge; follows penBar | **KEEP** | Core of the Daybreak Desk and Faultline looks. |
| Daybreak inbox / Faultline rail | Notification drawer for those looks; NotifHistory steps aside | **KEEP**, **MERGE** read state | Second notification centre with its own in-memory read state (chameleon-x3j). The Hub badge counts all notifications as "unread" (round2-claude #21). Read state should live in NotificationService so every surface agrees. |
| Relay bar + holo cards (modules/relay) | Overcast Relay console | **KEEP** | Every readout now opens a real panel. |
| Relay desk HUD (RelayDesk) | Dot-matrix clock, dial, readouts on the desktop | **KEEP**, **MERGE** setting | Two separate desktop-widget toggles (Desk HUD, Desk clock & widgets) are mutually exclusive in practice. Make one "Desktop widgets: off / plain / relay" choice. |
| Desk widgets (modules/desk) | Plain clock, date, telemetry on the wallpaper | **KEEP**, **MERGE** setting | As above. |
| Cyber rail (modules/cyber) + telemetry deck + event log | Neon Noir bar | **KEEP** | Deck pull-down overlaps the Hub System panel but is part of the look. |
| CRT overlay | Full-screen scanline shader, Cyber skin only | **KEEP** (opt-in) | Off unless the Cyber skin is on. Its slider shows 0 while drawing 0.55 (round2-claude #12). |
| Corner Reactor (modules/reactor) | Music dial in a screen corner | **KEEP** | Opt-in. The Alt+M hint is already removed; the dial isn't keyboard-reachable until pinned (investigation target). |
| Procedural wallpapers (7 styles) + wall-*.frag | Seeded shader wallpapers | **KEEP** | Each look's background. Picking an image now turns them off. |
| Faultline pointer lens + ripple, window imprint | Wallpaper reacts to the pointer, events and window positions | **KEEP** | Gated on visible, faultline-only and reduced motion. |
| Workspace index switcher, workspace peek | Alternative Super+W switcher; hover peek on Daybreak/Faultline | **KEEP** | |
| `layout.skin` | none / cyber / relay / daybreak / faultline, separate from bar style | **MERGE** into bar style | In practice the skin always matches the bar style. Two pickers with the same five names are the most confusing control in the panel. Proposal: the skin follows the bar style; an Advanced "mix skin" override keeps today's freedom. |
| `layout.penBar` (edge, thickness, inset, length) | Themed bar geometry | **KEEP**, **MOVE** | Belongs in BAR next to the style that uses it, not in LOOK > Themed shell. |
| Presets: 18 files in two galleries | Home "Presets" (10 classic) and LOOK "Looks" (8 pen) | **MERGE** | Two preset systems in two tabs, applied the same way. One "Looks" gallery grouped as Everyday / Cockpit / Themed. **NEEDS-USER**: near-duplicates are classic-island, rounded-islands, minimal-islands, glass-pills, whisper-minimal; brutalist vs signal-brutal; cyber-cockpit, tactical-cockpit, hud-max vs neon-noir. I recommend keeping all 18 for now and only regrouping. |
| PenEventsCard (test events) | Fires real notifications, volume and workspace events | **MOVE** to an Advanced "Lab" section | A test tool, not a setting; today it is the 11th card of LOOK. Its CORNER REACTOR toggle duplicates the Themed shell toggle: **REMOVE that one row**. |
| PenTokensCard (tokens JSON) | Raw state editor with apply and auto-revert | **MOVE** to Lab | Power tool, not a setting. |
| PenMotionCard (spring graph) | 8 motion presets with a live graph | **MERGE** with Theme > Motion | Two "motion preset" pickers in the same tab (Theme MOTION PRESET and Motion // spring). One Motion card: preset picker + graph + reduced motion. |
| PenWallCard (procedural wallpaper params) | Style, seed, hue, bands… | **MERGE** with Home > Wallpaper | The wallpaper lives in three places (Home Wallpaper, Pen procedural, LookRow palette). One Wallpaper card: Image (picker) or Procedural (style + params). |
| Reactor IPC `reactor` | Pins the dial | **KEEP** | No Hyprland bind exists; documented as IPC only. |

**Nothing is proposed for outright removal** except the duplicate CORNER REACTOR row in PenEventsCard. Every other change is a merge or a move.

---

## 2. Settings IA audit (SYS.CFG)

### Current structure

Header: ":: SYS.CFG", a subtitle "ISLANDS · BOTTOM OFF · N CHANGED", chips ADVANCED · HOME · EDIT · ✕, the tab row, and a search field (Ctrl+K).

| Tab | Cards, in order | Notes |
|---|---|---|
| HOME | First-run tips · Presets · Wallpaper · Quick switches (pet, blur, screen frame, window frames, visualiser, reduced motion, top bar) · More | Quick switches duplicate rows in other tabs, which is intended and stated. |
| BAR | Top bar (shape, height, gaps, reserve, appearance) · Bottom bar · Bar modules (ModuleListCard, 330 lines) · Clock · Auto-hide + Notch motion · Corners · Shell borders · Notches | Corners, borders and notches are shell-wide shape (they also shape panels and the bezel), not bar settings. |
| LOOK | Colours · Panel readability · Colour fine-tuning · Motion · Glass & blur · Visualiser · Bar dot visualiser · Looks · Themed shell · Procedural wallpaper · Motion // spring · Events · Tokens JSON | **13 cards**, the longest tab. Two motion pickers, two visualiser cards, two preset galleries across tabs, and dev tools at the end. |
| WINDOWS (Advanced only) | Screen frame · Window frames · Window layout actions · Scrolling layout · Dwindle and master · Window effects · Advanced effects | Hidden until ADVANCED is pressed, although Home and the bar's layout module link into it. |

### Problems found (severity · evidence)

1. **P1 · dead controls.** While a themed bar is active (barStyle ≠ classic), the whole BAR tab (shape, height, gaps, modules, auto-hide, notch motion) edits the hidden classic bar. Nothing on screen changes, and nothing says why. The themed bar's own geometry sits in LOOK > Themed shell.
2. **P1 · the header misreports state.** The subtitle reads "${bars.top.shape} · BOTTOM ${mode}" even when a Cyber, Relay, Daybreak or Faultline bar is what's on screen.
3. **P1 · the same thing in two places.** Motion preset (Theme vs Pen spring); presets (Home vs Looks); wallpaper (Home vs Procedural vs LookRow palette); visualiser (Visualiser vs Bar dot visualiser, two cards with the same name stem); skin vs bar style (same five names); desk widgets (two toggles); corner reactor (Themed shell toggle and an Events button).
4. **P2 · naming collisions.** The HOME chip resets the panel position, while HOME is also the first tab. "ADVANCED" both reveals a whole tab and expands cards. CLOSE [ESC] in the footer duplicates ✕.
5. **P2 · jargon in the tab and card names.** "Themed shell", "SKIN", "penBar", ":: LIVE DRAG", "Tokens JSON" and "Events" next to "Colours". Labels should name the user's task (what changes on screen), not the implementation.
6. **P2 · a hidden tab people are sent to.** WINDOWS is hidden in simple mode, but HomeTab "FRAMES + WINDOWS" and LayoutModule open it and silently switch ADVANCED on.
7. **P2 · commands mixed with settings.** HyprTab's COL+ / COL− / PROMOTE / SWAP buttons are one-off window actions, not preferences.
8. **P2 · tab length.** LOOK needs about 8 screens of scrolling at the default panel height; search (Ctrl+K) is the only fast path.

### Proposed structure (organised around user tasks)

Five tabs, always visible. ADVANCED only expands the advanced rows inside cards; it never hides a tab.

| Tab | Task it answers | Contents |
|---|---|---|
| **HOME** | "Make it look like X, quickly" | **Looks** (one gallery: all 18 presets, grouped Everyday / Cockpit / Themed, preview + keep) · **Wallpaper** (Image: open picker · Procedural: style + seed/hue/… · Generate colours from it) · **Quick switches** (as today) |
| **BAR** | "Change my bar" | **Bar style** first (Classic · Cyber rail · Relay · Daybreak · Faultline). Then only the cards for the active style: *Classic* → Top bar, Bottom bar, Modules, Auto-hide, Notch motion; *themed* → Edge, Thickness, Gap, Length (penBar) and a short line saying modules are fixed by the style. Always: Clock, Workspace switcher (Overview / Index). |
| **LOOK** | "Change colours, shape and motion" | Colours (palette, scheme, readability, fine-tune) · Shape (corners, shell borders, notches; moved from BAR) · Glass & blur · **Motion** (one card: preset + spring graph + reduced motion) · Audio visualisers (spectrum + bar dots in one card) · Skin override (Advanced: only when mixing a skin with another bar style) |
| **DESKTOP** (new) | "What lives on the desktop" | Desktop widgets (Off / Plain / Relay HUD, plus position) · Corner reactor (on, corner, size) · Desk pet · CRT overlay (Cyber) · Window imprint / pointer effects note (Faultline) |
| **WINDOWS** | "How windows look and tile" | Screen frame · Window frames · Window effects (gaps, rounding, border, blur, shadow, dim, animations, VRR) · Layouts (scrolling, dwindle/master settings) |
| (Advanced) **LAB** | "Test and power tools" | Test events (minus the duplicate reactor row) · Tokens JSON · Window layout actions (COL+/PROMOTE/…), unless the user prefers them only in the command deck (**NEEDS-USER**) |

Header: keep ":: SYS.CFG". The subtitle names what is on screen ("FAULTLINE · TOP 76 PX · 3 CHANGED"). Rename the HOME chip to "RESET POSITION" (an icon with a tooltip). Drop the footer CLOSE [ESC]; ✕ and Esc stay.

### Migration note

- **State:** no state keys change in the IA refactor; it only moves controls. The skin merge keeps `layout.skin` (Classic/none follows the style); old configs load unchanged.
- **Tab names:** `Ui.settingsTab` keeps every old alias (`modules`, `geometry`, `theme`, `hud`, `frames`, `hypr`, `hyprland`) and adds `desktop` and `lab`; `pen` maps to `look`. `cfg open <tab>` and LayoutModule's "windows" keep working.
- **Search (SettingsIndex):** entries are registered by tab and card at load, so moved controls re-index themselves. tools/settings-search checks need their expected tab names updated.
- **Auto-revert:** unchanged; every moved control keeps its `ctx.risky` path.
- **Waves (Phase 2, after review):**
  1. BAR shows only the active style's cards, plus the header subtitle fix. This fixes P1 #1 and #2; small, testable.
  2. Merge the Motion pickers and the visualiser cards; Shape moves to LOOK.
  3. One Looks gallery and one Wallpaper card on HOME.
  4. The DESKTOP tab (desktop widget style choice, reactor, pet, CRT); LAB as an Advanced tab.
  5. WINDOWS always visible; ADVANCED becomes per-card; chip renames.

  Each wave: qmlformat, line ceilings, a11y names and Tab order, contrast, reduced motion, tools/*-check.mjs plus offscreen panel smoke.

## 3. Decisions needed from the user (NEEDS-USER)

1. Retire any near-duplicate presets (list in section 1), or keep all 18 and only regroup? *Recommendation: keep and regroup.*
2. Skin: follow the bar style automatically, with an Advanced override? *Recommendation: yes.*
3. Window layout actions (COL+/PROMOTE/…): keep in settings (LAB), or move to the command deck only?
4. Colour roles: the themed skins use Theme.signal / Theme.nominal as decorative accents (round2-claude #26). Add per-skin decorative tokens, or document an exception for themed skins?
5. Hub vs Bento long term: two control centres, one per bar family (today), or one surface that adapts?


---

## 4. Reconciled structure (folds in docs/reviews/2026-12-05-settings-ia-opencode.md; supersedes the §2 proposal)

The two reviews agree on the core: task-based tabs, ADVANCED inline (never hides a tab), no "More" card, one source of truth per setting, task-language copy, and moving cards without rewriting their internals. Where they differ, the choice below keeps **five tabs** (six chips do not fit 416 px with readable labels) and uses opencode's **section chips** (one section at a time) instead of one long scroll.

| Tab (id) | Section chips | Contents (source cards) |
|---|---|---|
| **HOME** (`home`) | — (one short page) | First-run tips · **Looks**: one gallery of all 18 presets grouped Everyday / Cockpit / Themed (SettingsPresets + PenLooksCard) · current-look summary · **Wallpaper** entry (picker + "procedural: STYLE ›" jump) · 4–6 quick switches, each writing the same key as its canonical control and jumping to it on long press · Edit bar. **More card removed.** |
| **BAR** (`bar`) | SURFACE · APPEARANCE · MODULES · CLOCK | **SURFACE**: bar style (Classic, Cyber rail, Relay, Daybreak, Faultline) + workspace switcher. **APPEARANCE** shows only what the active style uses: *Classic* → top/bottom bar switcher, shape, height, gaps, background, outline, notches, auto-hide, notch motion; *themed* → edge, thickness, gap, length (penBar) plus one line: "Modules are fixed by this style." **MODULES**: ModuleListCard (classic only; for themed styles it shows that line, not dead controls). **CLOCK**: ClockCard. |
| **STYLE** (`style`; `look` and `pen` map here) | COLOUR · SHAPE · GLASS · MOTION · DESKTOP | **COLOUR**: palette/scheme, readability, fine-tuning, wallpaper palette (PenLookRow). **SHAPE**: corners + shell borders (shell-wide, from GeometryTab). **GLASS**: glass & blur, prism, label density, hazard, plus one **Audio visualiser** card (spectrum + bar dots; duplicate switch removed). **MOTION**: one card (preset picker + spring graph + reduced motion; Theme MOTION PRESET and PenMotionCard merged). **DESKTOP**: procedural wallpaper parameters (PenWallCard), desktop widgets (Off / Plain / Relay HUD + position), corner reactor (on, corner, size), desk pet, CRT (Cyber), skin override (ADVANCED). |
| **WINDOWS** (`windows`; `frames`, `hypr`, `hyprland`, `hud` map here) | FRAME · LAYOUT · EFFECTS | **FRAME**: screen frame (labelled "Screen frame (around the whole screen)") + window frames. **LAYOUT**: scrolling, dwindle/master settings. **EFFECTS**: gaps, rounding, border, blur, shadow, dim, animations, VRR (+ advanced rows inline). Always visible. |
| **SYSTEM** (`system`; new) | RESET · TOOLS · ABOUT | **RESET**: theme / shape / layout / safe reset, each with scope + "10 s to undo" wording (moved from the footer). **TOOLS**: test events (PenEventsCard minus the duplicate CORNER REACTOR row), tokens JSON, window layout actions (COL+/PROMOTE/…), config folder. **ABOUT**: tips, version, diagnostics. |

Header: ":: SYS.CFG"; the subtitle names what is on screen ("FAULTLINE · TOP 76 PX · 3 CHANGED"); chips ADVANCED (inline rows) · EDIT · ✕; the HOME chip is renamed "RESET POSITION" and moves to the header drag-handle tooltip/menu. The footer CLOSE [ESC] goes away.

### Item-level reconciliation

| Item | opencode | this review | Decision |
|---|---|---|---|
| Geometry (corners, borders, notches) | BAR › GEOMETRY | LOOK › Shape | Split: notches → BAR › APPEARANCE (classic bar only); corners + shell borders → STYLE › SHAPE (they also shape panels and the bezel). |
| Pen looks/skins | STYLE › PEN | merge into HOME Looks + BAR style | Looks → HOME gallery; bar style → BAR › SURFACE; skin → STYLE › DESKTOP (ADVANCED override). No separate "PEN" section, since that is an implementation name. |
| Visualiser | keep under GLASS, remove the duplicate switch | merge two cards | One Audio visualiser card under STYLE › GLASS. |
| Resets / config | SYSTEM | footer | SYSTEM › RESET. |
| Events + tokens JSON | (not covered) | LAB | SYSTEM › TOOLS. |
| Desk HUD / Reactor | NEEDS-USER | KEEP | KEEP (opt-in, off by default, used by the Relay and Faultline looks); one Desktop widgets choice. |
| Cyber / Relay / Daybreak / Faultline as separate looks vs presets | NEEDS-USER | KEEP as bar styles + looks | They are both: a bar style (BAR › SURFACE) and a preset that sets it (HOME Looks). Stays NEEDS-USER only if the user wants fewer looks. |
| Dashboard / WorkspacePeek | NEEDS-USER | — | WorkspacePeek is now hosted by the Daybreak/Faultline bars (ffe7272). DashboardOverlay is still unhosted; not in the pen lane → NEEDS-USER. |
| HudFrame footer dead props | REMOVE | — | components/ lane (opencode). |

### Final NEEDS-USER list (merged)

1. Presets: keep all 18 and regroup (recommended), or retire near-duplicates (§1 list)?
2. Skin follows the bar style automatically, with an ADVANCED override (recommended)?
3. Window layout actions: SYSTEM › TOOLS (recommended), or only in the command deck?
4. Colour roles in the themed skins (round2-claude #26): per-skin decorative tokens, or a documented exception?
5. Hub vs Bento long term: one control centre per bar family (today), or one adaptive surface?
6. DashboardOverlay: host it or delete it?
7. Fewer looks? Keep all four themed styles (recommended) or fold some into presets only.

### Phase 2 waves (unchanged order, renamed)

1. BAR › SURFACE + active-style-only APPEARANCE/MODULES + header subtitle (fixes the two P1s).
2. Section-chip navigation component + STYLE tab (COLOUR/SHAPE/GLASS/MOTION/DESKTOP), merging motion + visualiser; `look`/`pen` aliases.
3. HOME: one Looks gallery, wallpaper entry, More removed, quick switches write canonical keys.
4. WINDOWS always visible with FRAME/LAYOUT/EFFECTS; ADVANCED inline everywhere.
5. SYSTEM tab (RESET/TOOLS/ABOUT); footer removed; header chip rename; search results grouped by tab + section.

Each wave: qmlformat, line ceilings, Tab/Shift+Tab/Ctrl+K/Esc keyboard pass at 416 and 560 px, contrast, reduced motion, tools/*-check.mjs + an offscreen panel smoke.
