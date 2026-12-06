# Dynamic Activity Pill — Chameleon Integration Spec Review

**Date:** 2026-12-06
**Scope:** Read-only architecture and UX review; no shell code changed.
**Reference:** [Yet Another Dynamic Island](https://github.com/psycocodes/yet-another-dynamic-island), especially [`Island.qml`](https://github.com/psycocodes/yet-another-dynamic-island/blob/main/Island.qml), [`Events.qml`](https://github.com/psycocodes/yet-another-dynamic-island/blob/main/Events.qml), and the [README](https://github.com/psycocodes/yet-another-dynamic-island/blob/main/README.md).

## Recommendation

Add an **opt-in Dynamic Activity Pill** as a presentation mode for existing Chameleon bar activity. Keep it off by default. When enabled, one compact capsule grows from the existing bar edge for a selected activity; it must never become a screen-width drawer or a second island overlay. Keep the existing modules, popouts, notification history, MPRIS controls, lyrics service, and notch text as the owners of their data and actions.

The upstream project's useful pattern is a single animated pill with a small set of mutually exclusive activity states, a click-through layer outside the visible pill, and a focused-monitor policy. Its pill changes its width, height, and shape to fit the current state. Chameleon should borrow the arbitration and presentation idea, not install a second shell or copy upstream implementation code. Its README and the checked source did not show a lyrics feature; Chameleon already has synced lyrics.

## What Chameleon already has

| Existing owner | Current behavior | Integration consequence |
|---|---|---|
| `modules/bar/IslandActivity.js:2-18` and `IslandActivitySource.qml:5-44` | A clock-adjacent activity label selects recording, brief charger events, Song ID listening, or timers. It is not a general activity queue. | Extend or feed this selection logic; do not make a second unrelated priority system in a module delegate. |
| `modules/bar/PlayerModule.qml:6-51` | The media island shows the active title, can show an EQ pill and elapsed time, and has an opt-in `pillLyrics` override. It opens the player popup on click. | Reuse MPRIS and lyrics sources. Avoid duplicating playback state or starting a second lyrics fetcher. |
| `modules/bar/NotchTicker.qml:6-26, 47-53, 103-110` | A notch can show song/notification text or opt-in live lyrics. It has a bounded line band and event hold behavior. | Make the pill and ticker mutually aware per event type, so the same event is not rendered twice. |
| `modules/DynamicBar.qml:222-245, 479-485` | Bar events already observe unread notifications, volume/mute changes, workspace changes, and MPRIS player changes; each bar owns a `BarPopoutStage`. | Reuse those event sources and the bar's existing popup arbitration rather than adding global polling. |
| `modules/island/BarPopoutStage.qml:50-64, 100-128, 153-199, 217-270, 315-345` | One stage routes named pages, bounds the actual page to its implicit width, anchors it to a module/notch, tracks pointer/pinned/busy state, and uses the existing spring reveal. | This is the preferred host and motion owner. Add a dedicated compact activity page/state to it; do not build a competing `PanelWindow`. |
| `modules/island/BarPopoutPage.qml:7-35` | Page width comes from body `panelW` (360px fallback), height from content, and the page is fused to the bar edge. | A short, bounded page can read as a pill. A full-size `PlayerBody` or a wide page would read as a drawer, so use a separate compact body. |
| `services/MprisService.qml:10-28, 52-80` and `modules/bento/cards/MediaCard.qml:197-249` | MPRIS state/actions are centralized; position polling is demand-gated. Media controls and synced lyrics already exist. | The pill should call the service actions and only hold `LyricsService` / spectrum demand while its content is actually enabled and visible. |
| `services/NotificationService.qml:15-38, 139-175` and `modules/notif/NotifToasts.qml:110-133` | Notifications have a bounded history, urgency, actions, toast-active state, DND, and a separate notification drawer. Hiding a toast does not remove its history entry. | Route notification presentation deliberately. Never treat showing a pill as dismissing the notification or erasing history. |
| `services/state/LayoutState.qml:8-42` and `modules/customizer/BarMotionCard.qml:105-258` | Persistent per-bar `reveal`, `notchMotion`, and `ticker` settings already live in layout state and bar motion settings. | Place the optional toggle beside bar motion/ticker settings, not in transient `Ui` state or the theme palette. |
| `services/state/StateValidator.js:74-96` and `services/state/StateHelpers.js:17-25` | State writes are validated and defaults are deep-merged with stored state. Container paths are explicitly shape-checked. | Add a typed `activityPill` object to defaults and validate its object/list/enum/boolean/number fields. Preserve old state by default merging. |

## Proposed user experience

### Closed and expanded states

1. **Off:** exact current behavior. Existing clock labels, player module, notch ticker, toasts, drawers, and popouts continue unchanged.
2. **Enabled, idle:** no new permanent bar content. Existing center module remains the visible anchor. The pill appears only for configured events or explicit activation.
3. **Event pill:** one narrow capsule (target width 280–400px, bounded by the current compact panel ceiling of 430px) grows from the selected center bar anchor. It uses the bar's fill, outline, edge seam, and current motion style. No header row, separate panel outline, full-width backdrop, or additional screen-wide hit area.
4. **Interactive pill:** clicking the activity capsule pins it. Media can expose play/pause, previous/next, progress, and a lyric line; a notification can open the existing notification drawer or expose the notification action affordance. A second click/close action or `Esc` closes it.

Use the existing compact typography and `Theme.*` tokens. Keep the bar's selected shape and density: islands, pill, notch, full, fused/tabs bezel, and bottom bar should not silently switch geometry. For a bottom bar, mirror the anchor and grow upward. For side rails, defer automatic activity until there is an explicit side-rail layout; keep their existing click popouts.

The pill must not close while the pointer is over it, while it has keyboard focus, while a control gesture is active, or while it is pinned. Crossing the small seam between bar and pill must count as continuous pointer presence. Reuse `BarPopoutStage` busy/pointer/pin tracking rather than adding a second close timer. This is especially important given the reported hover-close conflict in the current shell.

## Concrete plan: integrate the pill into the bar

### Bar ownership decision

The pill should be **bar-owned content inside the existing `DynamicBar` `PanelWindow`**, not a new top-level overlay and not a new permanent bar module. `DynamicBar.qml:21` already owns the Wayland bar surface; at `:485` it mounts the shared `BarPopoutStage` at the same bar bounds. That gives the feature the bar's screen, edge, fill, notch, input mask, and existing one-popup arbitration without changing the configured module arrays or causing a slot-width shift.

Use the existing center bar as the collapsed anchor, with this deterministic resolution:

1. Use the visible `clock` module in the center section when present.
2. Otherwise use the visible `player` module if it is in the center section.
3. Otherwise use the first visible center `Module` as the anchor, so the stage can use its existing `hostInfo()` geometry and popup identity. If the center section is empty or the bar is hidden, do not auto-open; leave the normal configured click targets available.

The expanded capsule is drawn by the existing stage and fused to the bar's inner edge. The stage's full-bar-sized root stays visually and interactively transparent outside its existing bounded `hitArea`; the capsule itself stays within the 430px panel limit. On top bars it grows down from the bar edge; on bottom bars it mirrors upward. In notch shape, resolve the center notch through the existing `notchFor` geometry and keep the notch seam continuous. In islands/pill/full shapes, center the capsule on the resolved anchor and clamp it clear of the bar ends. Do not expand the bar `PanelWindow` height, exclusive zone, module widths, or neighboring island positions to show the pill.

The closed state is just the current bar. There is no extra collapsed duplicate capsule. When an event arrives, the activity snapshot changes the content in place and the single compact capsule grows from the anchor. Manual click on a media or notification module continues to open that module's established page/drawer; a separate center-anchor click/keyboard action opens or pins the compact activity page. This preserves current controls while making the activity presentation optional.

### Runtime ownership and data flow

```mermaid
flowchart LR
    MPRIS[MprisService] --> Broker[Activity broker: snapshot + priority + target output]
    NOTIF[NotificationService] --> Broker
    VOLUME[AudioService / workspace events] --> Broker
    BROKER -->|one active event| STAGE[Existing BarPopoutStage]
    STAGE --> BODY[Compact ActivityPillBody]
    BODY --> ACTIONS[Existing MPRIS / notification actions]
    SETTINGS[SYS.CFG bar motion settings] --> BROKER
```

Keep event selection UI-neutral and separate from the bar layout. Preferred ownership is one small `services/ActivityService.qml` singleton that accepts event snapshots, coalesces duplicates, selects one target output and exposes the current activity. It may read existing services, but must not import `qs.modules` or own pixels. `DynamicBar` supplies its output identity and reads the broker state; it should not grow another notification/MPRIS dispatcher inline. Since each monitor has its own `DynamicBar`, only the selected target output may register/show the automatic activity route. Confirm the focused-output signal/API against the installed Quickshell/Hyprland version before implementing; do not guess an API name.

Add one `activity` route to the existing `BarPopoutStage` and let the existing stage own reveal, hit testing, pinning, `Ui.islandPopup` coordination, focus, and close. A manual page or Bento surface always wins; automatic events wait, coalesce, or update the ordinary bar indicator until the user-owned surface closes. The activity broker never directly toggles `Ui.islandPopup` and never starts another surface.

New presentation files should be focused: `modules/island/ActivityPillBody.qml` for the compact content and a small pure JS helper for event formatting/priority if needed. Add a compact chrome mode to the shared page only if that can avoid the generic title/header and keep the outline seamless. `BarPopoutStage.qml` is already 361 lines and `DynamicBar.qml` is already 726 lines, above the architecture ceilings (350 and 720 respectively); do not expand either monolith. Before adding route code, extract the smallest cohesive existing registry/host logic into a neighboring helper or component and keep the resulting owners within their ceilings. Do not extract unrelated code.

### Settings and compatibility wiring

Put the setting in **SYS.CFG → BAR → MOTION**, beside the existing `BarMotionCard` auto-hide, notch-motion, and notch-text cards (currently included by `modules/customizer/BarDecalsTab.qml:239`). The top/bottom selector applies to the selected bar. Keep the existing reveal and ticker settings independent; the pill's enabled event allowlist is its own presentation preference. If an event class is routed to the pill, the same class must be excluded from notch auto-presentation on that bar while the pill owns it. When the pill setting is off, no signal path or renderer should alter today's behavior.

State integration is narrowly scoped to `services/state/LayoutState.qml` defaults and `services/state/StateValidator.js` shape/type/enum validation, then the existing settings setter path. Update the state and settings checks for default-off, invalid settings, old files with no `activityPill` key, per-bar isolation, and preset round-trip. No transient open/hover/pinned state belongs in persisted JSON; it lives in the runtime activity/stage owner.

### Implementation sequence and file map

| Wave | Planned files | Deliverable and gate |
|---|---|---|
| 0. Contract + baseline | No edits; confirm current QML/API and clean before/after status | Record the bar variants, target-output API, pointer mask, notification/toast semantics, and baseline relevant checks. Preserve unrelated dirty files. |
| 1. Preference contract | `services/state/LayoutState.qml`, `services/state/StateValidator.js`, `modules/customizer/BarMotionCard.qml`, state/settings checks | Add default-off per-bar schema and accessible settings. Verify old state merges cleanly and bad values are rejected. No pill rendering yet. |
| 2. Activity broker | New `services/ActivityService.qml`, focused JS helper + pure check | Add event snapshot, identity, coalescing, priority, timeout, and single-output ownership. Verify queue/pin/disabled behavior with pure tests. No QML surface yet. |
| 3. Bar-stage route | New `modules/island/ActivityPillBody.qml`; minimal wiring in `DynamicBar.qml` and `BarPopoutStage.qml`; extract only the code needed to obey file ceilings | Route activity through the existing stage. Verify no second PanelWindow, no bar/module reflow, one active output, existing popup precedence, bounded hit mask, and seamless bar edge in each supported topology. |
| 4. Content and event routing | `ActivityPillBody.qml`, focused `NotchTicker.qml` integration, and notification toast integration only if notification routing is enabled | Add media/lyrics and notification summaries using existing services. Prove no duplicate ticker/toast/pill for one event and no history dismissal on timeout. |
| 5. Finish and live check | Changed QML + matching checks only | Run focused state/activity checks, `qt-qml-review`, QML parse/build, then live inspect top/bottom bars in islands/pill/notch/full, reduced motion, narrow width, and multiple monitors. Confirm click-through outside the capsule and no close while pointer/focus is inside. |

Wave 0 must first record the current dirty tree; this review already observed unrelated edits in `modules/WorkspaceOverview.qml`, `services/Hypr.qml`, `components/shaders/canvas-grid.*`, `modules/overview/canvas/`, and `tools/canvas-overview-check.mjs`. They are outside this plan and must not be overwritten while implementing it.

### Activity arbitration

One stage can show one activity at a time. Separate **urgent interruption** from **ongoing media** so routine updates do not repeatedly steal focus.

| Rank | Activity | Suggested presentation |
|---:|---|---|
| 1 | User-pinned page / explicit click | Never preempt. Automatic events queue or update a small badge until the user closes it. |
| 2 | Critical notification | May replace an unpinned transient pill; never dismiss it implicitly. Offer a route to the existing notification UI. |
| 3 | Playback start or track change | Show title/artist, artwork if available, transport, and optional current lyric. Coalesce rapid metadata changes to the latest track. |
| 4 | Normal notification | Show only when notification pill routing is enabled; avoid reopening for every update from the same app while one is already visible. |
| 5 | Volume/mute or workspace event | Brief, compact status; replace older event of the same kind rather than queueing every change. |
| 6 | Idle | Return to the ordinary bar; no periodic animation or polling. |

The upstream priority order includes active call/capture/voice/control states. Chameleon has different sources, so reuse the **single-owner priority pattern**, not its state names or assumptions.

### Notification and lyric coexistence

- The notification drawer and `NotificationService.notifications` remain the source of truth. A pill timeout may clear only `toastActive`; it must not call `dismiss()` or remove an entry.
- When notification pill routing is enabled, do not show the same incoming item in both the pill and floating toast. Recommended v1 rule: the pill takes over that item's toast presentation while it is active; history/unread state remains until the user's existing notification action changes it. DND remains authoritative.
- Lyrics remain opt-in. If the pill is configured to show lyrics, acquire `LyricsService.users` only while the compact lyrics view is visible (or while the existing explicit persistent ticker option is enabled). If lyrics are unavailable, show track metadata without an error-shaped empty panel.
- The existing `notchMotion.ticker` remains a valid alternate presentation. For a selected event class, presentation ownership is `activity pill > notch ticker > reveal peek`; lower-priority presenters skip that event while the pill owns it. When the pill is disabled, existing ticker and reveal behavior resumes unchanged. Do not have two surfaces auto-open/show the same notification, song-change, or lyric event.
- Spectrum rendering is optional and playback-gated. It is active only while the pill is visible and playing, and follows `Theme.reducedMotion` and the existing audio-service demand contract.

## Settings proposal

Add **BAR → MOTION → Dynamic activity pill** beside `BarMotionCard`'s current Auto-hide, Notch motion, and Notch text cards. `BarDecalsTab.qml:239` already places `BarMotionCard` in the classic bar editor. Scope the setting per bar (`top` / `bottom`) using the existing bar selector. The existing settings search should index the toggle and sub-options through the standard settings controls.

Recommended v1 settings:

| Setting | Default | Meaning |
|---|---|---|
| `activityPill.enabled` | `false` | Master opt-in; false preserves current shell behavior. |
| `activityPill.events` | `["music"]` | Explicit allowlist, initially `music`, `notifications`, `volume`, `workspace`. Enabling the master switch therefore has a useful but non-interruptive default. Do not infer enabled events from `notchMotion.peekOnEvents`. |
| `activityPill.lyrics` | `false` | Permit a live lyric line in the pill; independent from `notchMotion.ticker.lyrics` and `PlayerModule.pillLyrics`. |
| `activityPill.holdMs` | `3000` | Idle timeout for transient non-media status; clamp to a finite safe range. |

Store under `layout.bars.<barId>.activityPill`. Defaults should be off for both top and bottom bars. State migration must not rewrite unrelated settings or presets. Validate the container as an object, `events` as an allowed string list, `enabled`/`lyrics` as booleans, and `holdMs` as a finite bounded integer. If the user changes the setting, persist through `ShellState` as a bar layout setting; do not put durable preferences in `Ui.qml`.

## Integration boundary and implementation shape

**Preferred:** add an activity page to `BarPopoutStage` and give that page an explicit compact-presentation mode. Keep the stage's existing bar anchor, `current/currentItem`, `Ui.islandPopup` coordination, spring, Theme fill/stroke, pointer tracking, focus handling, and hitbox mask. The root stage can remain bar-sized because it already does; its painted panel and pointer hitbox must remain tightly bounded to the capsule.

Keep arbitration in the proposed UI-neutral `services/ActivityService.qml`; keep `modules/island/ActivityPillBody.qml` as the view. A small pure JS helper may hold deterministic priority/coalescing rules. `BarPopoutStage` remains the only component that decides which popout owns the screen. Do not add a service that imports UI, a second full-screen layer surface, a parallel notification queue, or a duplicate MPRIS/lyrics service.

When the feature is enabled, connect existing event signals to the controller using event identity and timestamps. Coalesce repeated events by class and expire transient entries. A pinned page wins; while another named popout, Bento control center, settings panel, or edit mode owns the user interaction, automatic pill events should wait or collapse to the existing count/status indicator. An automatic event should never forcibly close a user-opened surface.

### Suggested state flow

```mermaid
stateDiagram-v2
    [*] --> Off
    Off --> Idle: setting enabled
    Idle --> Transient: allowed activity arrives
    Transient --> Pinned: click / keyboard activation
    Transient --> Idle: timeout and pointer outside
    Pinned --> Idle: close / Escape
    Transient --> Transient: higher-priority activity replaces/coalesces
    Pinned --> Pinned: activity updates queued or summarized
    Idle --> Off: setting disabled
    Transient --> Off: setting disabled
    Pinned --> Off: setting disabled
```

## Compatibility, performance, and accessibility requirements

- **No idle work:** event driven only. Do not add a timer that polls MPRIS, notifications, audio, or monitor focus. Stop timeout/animation work when hidden. Preserve existing demand refs for MPRIS position, `LyricsService`, and spectrum.
- **No layout churn during animation:** use the established `SpringTravel`/`Translate`/opacity motion. The existing popout stage explicitly snaps page geometry between pages because animating width/height relayouts its subtree; do not animate the QML content width every frame. A small visual morph may animate a transform, while its final width is measured and clamped before reveal.
- **Reduced motion:** honor `Theme.reducedMotion` and `Theme.animMs()`; appear/disappear without nonessential interpolation. Do not run lyric typewriter, spectrum, or glint animation in reduced-motion mode.
- **Input:** mouse, keyboard, accessibility action, `Esc`, and focus return to the opener must work. Automatic transient appearances do not steal keyboard focus. Pinning by pointer or keyboard prevents timer-close.
- **Hit testing:** outside the pill remains click-through. Any overlay mask uses the capsule's actual bounds and follows it throughout the reveal; never let a screen-sized input surface intercept desktop clicks.
- **Multi-monitor:** show an event on one chosen screen only (recommended: focused output), not once per `DynamicBar` instance. Moving focus should not duplicate or replay an active item.
- **Bar variants:** if a shape or host cannot provide a reliable fused anchor, fall back to the existing module popup/ticker for that bar; do not force a floating drawer as a fallback.
- **Theme:** fill/stroke must come from the bar's existing Theme finish, with all text and semantic state using the existing `Theme.*` palette and typography. Do not add literal colors or a parallel palette.
- **Licensing:** the cited upstream repository is GPL-3.0. Treat it as a behavioral reference; do not copy source code or assets without checking project license compatibility and provenance.

## Risks and open product choices

1. **Notification ownership:** whether enabling notification events makes the pill replace the toast (recommended to prevent duplicate alerts) or merely adds a second presentation. Keep the queue, DND, unread count, and drawer semantics unchanged either way.
2. **Automatic open policy:** whether normal notifications should open the pill automatically or only update a count, while critical notifications may interrupt. Recommendation: make normal-notification routing an explicit event checkbox and keep all automatic surfaces non-focus-stealing.
3. **Default state:** recommendation is off to preserve the current bar until the user enables it. Existing `pillLyrics`, `notchMotion.ticker`, and `notchMotion.peekOnEvents` must keep their current defaults and meanings.
4. **Preset behavior:** decide whether preset application preserves the pill setting as a user preference, like reduced motion, or treats it as part of bar layout. Recommendation: preserve it when changing visual presets, but still permit per-bar overrides.
5. **Anchoring when no center clock exists:** recommendation is centered on the current center section's clock if present; otherwise the first visible center module. If no stable center module exists, automatic presentation is disabled and the user gets the normal configured module affordance.

These are decisions for the product owner before implementation, especially notification replacement and preset persistence. The rest can be implemented with current state and popup contracts.

## Verification checklist for the bar plan

- **Settings/state:** old layout files with no `activityPill` load unchanged; default is off; invalid event names/types and out-of-range hold times are rejected; top and bottom settings remain independent and survive preset round-trip.
- **Arbitration:** priority, pinned ownership, same-kind coalescing, timeout identity, DND, multiple monitors, disabled mode, and a user-opened Bento/popout all behave deterministically.
- **Bar integration:** no new `PanelWindow`, no new permanent module slot, no bar height/exclusive-zone change, no neighboring module movement, one selected output only, capsule width bounded, and the actual hit mask ends at the capsule.
- **Pointer and keyboard:** pointer crossing the bar seam does not start close; pointer over content, active controls, keyboard focus, and pinned state prevent timeout close; `Esc` closes and returns focus to the opener.
- **Media/lyrics:** no player and unavailable lyrics degrade to metadata; paused/playing and rapid track changes remain correct; MPRIS position, lyrics, and spectrum demand return to zero when hidden/closed.
- **Notifications:** DND remains authoritative; one event has one visible presenter; toast timeout only clears toast presentation; explicit dismiss/actions work; notification history and unread semantics remain intact.
- **Live QML:** run focused settings/activity checks and `qt-qml-review` on changed QML, then `quickshell -p ~/.config/quickshell/chameleon`. Inspect top/bottom bars across islands, pill, notch, full, reduced motion, narrow width, and multiple monitors. Confirm there is no idle timer/request/visualizer when the feature is off.

No live shell run or QML linter was performed for this document-only review.

## Adversarial review of the proposal

- **Production-break lens:** the greatest risk is introducing a second popup owner that races `Ui.islandPopup` or shows on every monitor. Keep `BarPopoutStage` as the sole owner and scope event display to one output.
- **Maintenance lens:** mixing notification, music, and notch-specific conditions into `DynamicBar.qml` would create a hard-to-follow event hub. Keep source facts in services, event arbitration in a focused helper/controller, and rendering in the activity body.
- **Security/reliability lens:** the upstream event layer has inline `sh -c` snippets and periodic voice polling. Do not port those patterns; any future tool action stays behind existing service `Process` boundaries and the repository's no-inline-shell rule.

**Overall verdict:** feasible without a new shell overlay. The strongest fit is an opt-in compact activity page inside the current bar popout stage, with a dedicated activity arbitration policy and explicit coordination with the notch ticker and notification toasts. The notification/preset choices above are the only product decisions that should be resolved before implementing those parts.
