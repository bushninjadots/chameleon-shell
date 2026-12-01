# System Control Center (3-Bay Cockpit Slab) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Upgrade Chameleon's `BentoControlCenter` into a center-notch morphed **3-Bay Cockpit Slab** containing editable profile/banner, clock & month calendar, MPRIS media + 32-bin visualizer, persistent scratchpad notes, quick system controls + in-place drill-downs, and drag-and-drop card layout.

**Architecture:** `services/ControlCenterService.qml` owns persisted layout (`control-center.json`), scratchpad notes (`notes.json`), and `tools/pick-image.sh` (`zenity`/`kdialog`) without touching `ShellState.qml` (already `349/350` lines). Pure layout/calendar math lives in `modules/bento/ControlCenterLayout.js`. Six modular card QML components render inside scrollable `BentoBay` columns hosted by a GPU-morphed `AdaptiveContainer` in `modules/BentoControlCenter.qml`.

**Tech Stack:** Qt 6 / QML (`Quickshell 0.3`, `QtQuick.Layouts`, `Quickshell.Io`, `Quickshell.Hyprland`), `.pragma library` JS, bash (`zenity`/`kdialog`), Node.js test scripts (`node tools/control-center-check.mjs`).

**Spec:** [2026-12-01-system-control-center-design.md](../specs/2026-12-01-system-control-center-design.md)

## Global Constraints

- Work strictly inside `.worktrees/control-center-3bay` (branch `feat/control-center-3bay`); do not merge, push, or disturb live `chameleon.service`.
- File ceilings (`ARCHITECTURE.md`): `services/*.qml <= 350`, `modules/*.qml <= 350`, `components/*.qml <= 250`, `DynamicBar.qml <= 720`.
- Zero `sh -c` in QML; external image picker runs via `tools/pick-image.sh` argument array.
- Zero hardcoded hex colors outside `services/Theme.qml`; zero literal `font.pixelSize` numbers (`Theme.sizeXs..sizeXl` & `Theme.sizeRead` only); durations via `Theme.animMs()`.
- Semantic colors: `Theme.signal` = focus/selection/active notch/slider fill; `Theme.nominal` = healthy/ON; `Theme.warning` + `HazardBar` + `[!]` = faults only.
- Zero card soup: bays divide with `1px` `Theme.hairline` rules inside one `AdaptiveContainer` chassis; pinned notes use a leading pin glyph/dot instead of a colored side bar down a rounded card.
- GPU-composited motion only (`scale`, `Translate`, `opacity` — never animate `width`/`height`/margins); instant under `Theme.reducedMotion`; zero timers, `cava`, `SystemStats`, `MprisService`, `BrightnessService`, `NetDemand`, or `Light` demand while closed.
- Preserve `BentoControlCenter` QA hooks (`glassChassis`, `pageItem(n)`, `home`, `BentoLogic.js`, `tools/bento-check.mjs`).

## Review Focus

1. **Corrupt or partial `control-center.json`:** Duplicate card IDs, unknown IDs, or `<3` bays must normalize cleanly without dropping or duplicating any of the 6 cards (`normalizeLayout`).
2. **Empty-bay drop recovery & scrolled bay hit-testing:** Moving all cards out of a bay must leave a full-height drop zone so a card can be dragged back in, and dropping into a scrolled bay must account for `contentY`.
3. **Hidden `controls` card + external `NET`/`VOL` open:** Opening `wifi`/`bt`/`audio` from bar clicks or IPC when `controls` is hidden must fall back to Bay 03 (`findCardBay(...) === 2`) instead of failing silently.
4. **Calendar month & leap-year boundaries:** `monthGrid(2024, 1)` (Feb leap year, 29 days) and `monthGrid(2026, 11)` (Dec 2026, Tue Dec 1) must align Monday-first columns accurately without timezone off-by-one shifts.
5. **Note typing vs panel single-key shortcuts:** While a `NotesCard` `TextInput` has focus, pressing `w`, `b`, `a`, `e`, `1`–`4`, or `Space` must type into the note instead of switching views or toggling toggles; `Esc` blurs the input first.

---

### Task 1: Pure layout/calendar logic, image picker, and `ControlCenterService`

**Files:**
- Create: `modules/bento/ControlCenterLayout.js`
- Create: `tools/pick-image.sh`
- Create: `services/ControlCenterService.qml`
- Test: `tools/control-center-check.mjs`

**Interfaces:**
- Produces `ControlCenterLayout`: `ALL_CARDS`, `DEFAULT_BAYS`, `CARD_META`, `normalizeLayout(rawBays, rawHidden)`, `moveCard(bays, hidden, cardId, targetBay, targetIndex)`, `moveCardByDelta(bays, hidden, cardId, dBay, dSlot)`, `hideCard(bays, hidden, cardId)`, `showCard(bays, hidden, cardId, targetBay)`, `findCardBay(bays, cardId)`, `clampSlabWidth(barWidth)`, `monthGrid(year, monthIndex, todayDate)`, `sortNotes(notes)`.
- Produces `ControlCenterService` singleton: `bays`, `hidden`, `avatarPath`, `bannerPath`, `syncBannerWithWallpaper`, `notes`, `pickingImage`, `pickError`, `userLabel`, `effectiveAvatarUrl`, `effectiveBannerUrl`, `moveCard(...)`, `moveCardByDelta(...)`, `hideCard(...)`, `showCard(...)`, `resetLayout()`, `setSyncBanner(on)`, `setAvatarPath(path)`, `setBannerPath(path)`, `pickImage(kind)`, `addNote(text)`, `updateNote(id, text)`, `toggleNotePin(id)`, `toggleNoteDone(id)`, `deleteNote(id)`.

- [ ] **Step 1:** Write `tools/control-center-check.mjs` with pure JS unit assertions (normalizing corrupt/duplicate layouts, moving cards across bays & into empty bays, `findCardBay` fallback to 2, `clampSlabWidth` at 1920 and 800, `monthGrid` for Dec 2026 and Feb 2024, `sortNotes`) + isolated offscreen `ControlCenterService` test (temp `HOME`, persistence roundtrip, mock `zenity`).
- [ ] **Step 2:** Run `node tools/control-center-check.mjs` and verify RED failure.
- [ ] **Step 3:** Implement `modules/bento/ControlCenterLayout.js`, `tools/pick-image.sh` (`chmod +x`), and `services/ControlCenterService.qml`.
- [ ] **Step 4:** Run `node tools/control-center-check.mjs` and `qt_qml_lint.py --summary --qmllint services/ControlCenterService.qml`; verify GREEN.
- [ ] **Step 5:** Commit Wave 1 inside `.worktrees/control-center-3bay`.

---

### Task 2: Six modular Control Center cards (`modules/bento/cards/*.qml`)

**Files:**
- Create: `modules/bento/cards/ProfileCard.qml` (<= 140L)
- Create: `modules/bento/cards/CalendarCard.qml` (<= 140L)
- Create: `modules/bento/cards/MediaCard.qml` (<= 120L)
- Create: `modules/bento/cards/NotesCard.qml` (<= 180L)
- Create: `modules/bento/cards/ControlsCard.qml` (<= 110L)
- Create: `modules/bento/cards/TelemetryCard.qml` (<= 90L)

**Interfaces:**
- Consumes `ControlCenterService`, `ControlCenterLayout`, `WallpaperService`, `ChronoService`, `MprisService`, `AudioService`, `BrightnessService`, `NetworkService`, `NotificationService`, `SystemStats`, `BentoLogic`, `ShellState`, `Theme`.
- Every card accepts `required property var panel` and optional `readonly property bool editLayout: panel.editLayout`.

- [ ] **Step 1:** Implement `ProfileCard.qml`, `CalendarCard.qml`, `MediaCard.qml`, `NotesCard.qml`, `ControlsCard.qml`, and `TelemetryCard.qml` using `Theme.*` tokens only, `Theme.sizeXs..sizeXl`/`sizeRead`, bounded `Image.sourceSize`, and strict visibility gating on timers and `SpectrumVis.wanted`.
- [ ] **Step 2:** Run `qt_qml_lint.py --summary --qmllint modules/bento/cards/*.qml` and `node tools/qml-comment-check.mjs`; resolve any warnings.
- [ ] **Step 3:** Commit Wave 2 inside `.worktrees/control-center-3bay`.

---

### Task 3: `BentoBay`, `BentoControlCenter` (notch morph + drag-drop), `BentoModule`, `DynamicBar`, and presets

**Files:**
- Create: `modules/bento/BentoBay.qml` (<= 220L)
- Modify: `modules/BentoControlCenter.qml` (<= 300L)
- Modify: `modules/bento/BentoHome.qml` (keep thin <= 60L alias compatibility or retire unused tiles cleanly)
- Modify: `modules/bar/BentoModule.qml` (<= 60L)
- Modify: `modules/DynamicBar.qml` (minimal diff)
- Modify: `services/state/LayoutState.qml` and `presets/*.json`
- Extend: `tools/control-center-check.mjs`

- [ ] **Step 1:** Implement `BentoBay.qml` (scrollable `Flickable` card host, edit-mode `::` handle + `−` hide + `Alt+Arrows`/`Delete`, dashed drop-slot indicators + empty-bay drop zone, and in-place `BentoPage` slide stack when `bayIndex === panel.drillBayIndex`).
- [ ] **Step 2:** Upgrade `BentoControlCenter.qml` (`820×392` 3-bay / `<920px` 2-col collapse, flush center-notch anchor, GPU `scale`/`Translate`/`opacity` morph open/close, `HyprlandFocusGrab` paused during `pickingImage`, drag-drop coordinator + floating ghost, `textFocusCount` guard on global keys, preserved QA hooks).
- [ ] **Step 3:** Polish `BentoModule.qml`, update `DynamicBar.qml` morph-out / center-anchor support if needed, and move `"bento"` to `bars.top.center` (`["bento", "clock"]`) with `moduleOverrides["top.center.bento"]` (`split: true, attach: "notch"`) across `LayoutState.qml` and `presets/*.json`.
- [ ] **Step 4:** Extend `tools/control-center-check.mjs` with an isolated offscreen Quickshell test mounting `BentoControlCenter` / `BentoBay` / cards and verifying refcounts (`0->1->0`), drill-down switching, drag-drop `moveCard`/`hideCard`/`showCard`, typing-focus guard, `<920px` collapse, and zero unexpected QML warnings.
- [ ] **Step 5:** Run `node tools/control-center-check.mjs`, `node tools/bento-check.mjs`, `node tools/audio-spectrum-check.mjs`, `node tools/qml-comment-check.mjs`, `node tools/state-check.mjs`.
- [ ] **Step 6:** Commit Wave 3 inside `.worktrees/control-center-3bay`.

---

### Task 4: Qt QML Review, ceiling audit, and Beads/Concord handoff

- [ ] **Step 1:** Run `qt_qml_lint.py --summary --qmllint --diff=main` and inline Phase 2 deep analysis (`A1–A7`); fix any findings `>= 60` confidence.
- [ ] **Step 2:** Verify `wc -l` on all modified/created files against `ARCHITECTURE.md` ceilings and re-run all test scripts after the final edit.
- [ ] **Step 3:** Commit review fixes, close Beads `chameleon-cnz.2`, and call Concord `finish_work` (`review_ready`). Do not merge or push without asking.
