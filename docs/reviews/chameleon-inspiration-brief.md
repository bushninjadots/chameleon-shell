# Chameleon — visual inspiration brief (frames fixes)

Date: 2026-12-01 · Scope: ideas that support the *Improvement plan* in `docs/reviews/chameleon-frames-audit.md` and fit DESIGN.md / PRODUCT.md (Operate mode).
Hard filters applied: no motion at rest, no bounce/elastic, `Theme.signal` only for focus/selection, `Theme.nominal` only for healthy/ON, `Theme.warning` only for faults (+ stripes / `[!]`). Every duration goes through `Theme.animMs()`, OutCubic, 140–220 ms (glint 220–300 as in `GlintPulse`), and every animator is gated on `visible && active && !Theme.reducedMotion`.

How the sources were read: pixlpin list page + 12 detail pages fetched (pixlpin gives titles, descriptions, alt text and the X source link; it rarely gives timings, so the timings below are Chameleon's, not the source's). Also read: caelestia-dots/shell README, oasis-dots PR #1407, kube.io "Liquid glass in the browser", ALEXalesha/LiquidGlass README, the Jayse Hansen interview on pushing-pixels, codefronts glass hover demo, the industrial-brutalist-ui skill page. Searches for r/unixporn 2026 rankings, Godly HUD galleries and end-4 deepwiki returned nothing usable (no Reddit results; Godly now redirects to recent.design with no HUD tag; deepwiki 429), so no idea below rests on them.

---

## 1. Native focus ring + one-shot "lock-on" brackets  · value ★★★★★ · cost S–M
- **Source:** oasis-dots PR #1407 — https://github.com/uhs-robert/oasis-dots/pull/1407 (replaced a Quickshell focus frame + brackets + tint with Hyprland's own border at 2× width in a theme colour, keeping only a small Quickshell badge 16 px in from the corner). Lock-on language from the Jayse Hansen interview — https://www.pushing-pixels.org/2012/06/01/the-craft-of-screen-graphics-and-movie-user-interfaces-conversation-with-jayse-hansen.html ("all the graphics had a purpose", "lots of negative space").
- **Visual:** the compositor border *is* the focus ring (follows rounding exactly, no 4–6 px double line). On a focus change, four corner brackets appear 6 px outside the new window and close in to the border while fading out — a single "acquired" beat, then nothing.
- **Maps to:** window focus ring (audit plan #2, RW-1, RW-2, RW-4, RW-5).
- **QML:** write `general.col.active_border` from `Theme.signal` (and inactive from `Theme.hairline`) via `services/Hypr.qml` → `chameleon-runtime.lua`, only when changed (plan #8). Overlay: one `CornerBrackets` item keyed to `Hypr.activeWindow`, `ParallelAnimation` of `Translate`/`scale` (1.04→1.0) + `OpacityAnimator` (1→0), 180 ms OutCubic, started on `activeWindowChanged` only. Reduced motion: skip the beat, border alone.
- **Restraint:** nothing drawn inside the client rect; no permanent tag/coords. One ring colour on screen.

## 2. Two-tone hairline + two-light prism rim  · value ★★★★★ · cost S
- **Source:** ALEXalesha/LiquidGlass — https://github.com/ALEXalesha/LiquidGlass (Blinn-Phong rim from the height field, a dimmer fill light on the opposite side → bright upper rim, muted lower rim, plus a Fresnel edge term); kube.io — https://kube.io/blog/liquid-glass-css-svg/ (rim highlight intensity from the angle between surface normal and a fixed light direction).
- **Visual:** every chassis edge is a 1 px dark outer line + 1 px light inner line, so it reads on both black and cream wallpapers; the existing `PrismRim` gains a second, weaker light opposite `Light.lightPos` so the lower edge never goes dead.
- **Maps to:** bezel/frames, bar, Bento (plan #7 light-wallpaper legibility, RW-7).
- **QML:** two strokes in the same `Shape` (`ShapePath` with `Theme.base` @0.6 outside, `Theme.hairline` inside, CurveRenderer); in `shaders/prism-rim.frag` add `fillStrength` uniform (~0.25) and a `pow(1-dot(n,v),3)` Fresnel term. Uniforms change only with Light/theme → zero frames at rest (already the PrismRim contract).
- **Restraint:** no chromatic aberration on text-bearing edges; fill light ≤ 30 % of key light.

## 3. Fused screen border with panels growing out of it (concentric corners)  · value ★★★★☆ · cost M
- **Source:** Caelestia shell — https://github.com/caelestia-dots/shell ("A fluid, morphing shell"; `border` block: thickness 10, rounding 25; drawers/popouts emerge from the border).
- **Visual:** the bezel is one opaque chassis body; bars, tabs and drawers are bulges of that same body, with inner corner radius = outer radius − border thickness (concentric), and window rounding matched to the bezel's inner radius.
- **Maps to:** bezel/frames (plan #5: one opaque plate, one body rectangle per bar — V-01/02/03/05/06, FR-08, RW-8; plan #2 concentric corners).
- **QML:** build the plate as a single `ShapePath` from `Geometry.js` (outer rect minus inner rounded rect plus bar/tab lobes) filled with `Theme.base` at opacity 1; add a `geometry-check.mjs` case for `rInner = max(0, rOuter − t)`. Drawer open = clip reveal on a pre-sized lobe (`Translate` 8→0 + opacity, 180 ms), never animating width/height.
- **Restraint:** no translucent plate (that is RW-7); keep Matugen colour out of the plate — chassis tokens only.

## 4. Agent status toast stack (fold / live refresh / unfold)  · value ★★★★☆ · cost M
- **Source:** "Agentic Status Toast Stack" by Phil Pitus — https://pixlpin.com/d/agentic-status-toast-stack → https://x.com/pitus_/status/2125619571705196849 (stack opens to rows for tests, PR, deploy, build, token context; refreshes live; folds back).
- **Visual:** collapsed = one card with two hairline "peek" edges below it (stack depth); expanded = rows separated by hairlines; a row's text swaps in place when the agent's state changes.
- **Maps to:** Herdr status + toasts (PRODUCT: "obvious which agent needs an answer, one action to get there").
- **QML:** `ListView` in a clip item; collapse/expand = per-delegate `Translate.y` (stacked offset 3 px ↔ row offset) + opacity, 160 ms, 15 ms stagger capped at 4 rows; text swap = 120 ms cross-fade of two `Text`s. Expand on hover/keyboard focus only.
- **Restraint:** "needs an answer" is shown by order (top) + `[?]` glyph + weight, not by colour; `Theme.warning` + `HazardBar` only for a failed run; `Theme.nominal` only for a passing check. No auto-cycling.

## 5. Dot-matrix state glyphs for agents (step on change, still at rest)  · value ★★★★☆ · cost S
- **Source:** "AI Thinking Status Indicator Pill" — https://pixlpin.com/d/ai-thinking-status-indicator-pill → https://x.com/guanmo_ai/status/2126180969057030593 (LED dot-matrix icons per stage: Thinking/Searching/Translating/Done, step indicators in sync); "Thinking State Dot Matrix Loaders" — https://x.com/guanmo_ai/status/2125789137353478251.
- **Visual:** a 5×5 LED glyph per agent state (working, waiting-for-you, idle, done, failed) beside the agent name; on a state change the dots step through a 3-frame wipe into the new glyph.
- **Maps to:** Herdr status in bar + HerdrDrawer rows.
- **QML:** declarative `Repeater` of 25 `Rectangle`s (DESIGN rule 4: dot matrix = Repeater, not Canvas), glyph bitmaps as int arrays in `HerdrGeom.js`; the wipe is a `SequentialAnimation` over a `frame` int, 3 × 60 ms, run once from `onStateChanged`. Lit dots `Theme.text`, unlit `Theme.muted` @0.25.
- **Restraint:** the sources **loop** — Chameleon must not; "working" is a static glyph, never a spinner. No hue per state.

## 6. Blur scrim + staggered action cards  · value ★★★☆☆ · cost S
- **Source:** "Quick Actions Menu with Background Blur" by Sonia Tkachuk — https://pixlpin.com/d/quick-actions-menu-with-background-blur → https://x.com/sonia_axion/status/2123584148648399175 (add button blurs the page behind and reveals four action cards that lift on hover). Hover tiers from codefronts — https://codefronts.com/motion/css-hover-effects/css-glassmorphism-card-hover-effect/ (blur 12→24 px, 4 px lift; reduced motion removes the transitions).
- **Visual:** opening a menu blurs/dims the desktop, cards arrive with a short stagger; hovered card lifts 2 px and its hairline brightens.
- **Maps to:** PowerMenu, Bento quick actions, launcher.
- **QML:** blur comes from the compositor — one Hyprland `layerrule` per glass namespace (plan #7), not a Qt blur; scrim `Rectangle` `Theme.base` @0.4 opacity-fade 160 ms; cards `Translate.y` 6→0 + opacity, 20 ms stagger; hover = `Translate.y` −2 + border `Theme.text`@0.3, 140 ms. Reduced motion: fade only, no stagger.
- **Restraint:** no animated blur radius; keyboard focus uses `Theme.signal` bracket, hover does not.

## 7. Proximity-swell vernier ticks on sliders  · value ★★★☆☆ · cost S
- **Source:** "Fluid Scrubber Dial Slider" by withAnimation — https://pixlpin.com/d/fluid-scrubber-dial-slider-interaction → https://x.com/withAnimationUI/status/2118682546951360730 (tick marks swell under a needle carrying a numeric badge); "Daily Step Goal Ruler Slider" by keshav — https://x.com/kshvbgde/status/2121127151902871946 (ruler scrub with live converted value).
- **Visual:** 1 px vernier ticks along the track; ticks within ±4 steps of the thumb grow taller by distance falloff; a `sizeXs` tabular value badge rides above the thumb.
- **Maps to:** `ParametricSlider` (SYS.CFG, mixer, brightness, FR-03 depth slider).
- **QML:** `Repeater` ticks with `scale` (transformOrigin Bottom) bound to `1 + 0.8*max(0, 1-|i-pos|/4)` — a pure binding, so it moves only while the value moves; release settles with a 140 ms OutCubic Behavior on `scale`. Fill + thumb `Theme.signal` (selection), ticks `Theme.muted`.
- **Restraint:** the source says "elastic" — use direct tracking + OutCubic settle, no overshoot; show ticks only when hovered/dragged in Minimal density.

## 8. Ink-fill chip selection + rolling count  · value ★★★☆☆ · cost S–M
- **Source:** "Ink Fill Filter Chips" by Soybean° — https://pixlpin.com/d/ink-fill-filter-chips-micro-interaction → https://x.com/soybonjour/status/2118757029833499003 (outline chips; selection fills them and merges into a solid results pill with a rolling number counter).
- **Visual:** a chip fills from the press point outward; a result count rolls digit by digit.
- **Maps to:** SYS.CFG / customizer chips (notch-bay chips), launcher category filters, Command Deck.
- **QML:** chip `clip: true`, child circle `Rectangle` at press point, `ScaleAnimator` 0→cover, 160 ms; fill `Theme.elevated` with `Theme.signal` hairline for the selected state. Count: each digit a 0–9 `Column` in a clipped box, `Translate.y` 160 ms.
- **Restraint:** skip the gooey merge (needs a threshold/blur shader per frame); no colour fill for unselected chips.

## 9. Island-to-card expansion from the bar  · value ★★★☆☆ · cost M
- **Source:** "Liquid Glass Expandable Tab Bar" by rit3zh — https://pixlpin.com/d/liquid-glass-expandable-tab-bar → https://x.com/rit3zh/status/2125675990101930074 (floating bar expands into profile/status cards before switching tabs).
- **Visual:** a bar island grows into its drawer as if one object, rather than a separate popup appearing below.
- **Maps to:** bar islands / notch extender → drawers (TacticalIsland, ConnectionsDrawer).
- **QML:** the drawer is laid out at full size from the start; reveal with a `Shape` clip lobe whose `scale` animates from the island's size ratio to 1 (transformOrigin = island anchor) + content opacity delayed 60 ms, 200 ms OutCubic. Same `Geometry.js` path for island and card so the rim stays continuous.
- **Restraint:** no refraction distortion; never animate width/height; collapse 140 ms (faster than open).

## 10. Squircle bevel profile for the droplet bevel  · value ★★☆☆☆ · cost S
- **Source:** kube.io — https://kube.io/blog/liquid-glass-css-svg/ (convex squircle height `y = (1 − (1 − x)^4)^(1/4)`: flatter outer zone, smooth flat-to-curve join, holds up when stretched into rectangles).
- **Visual:** smoother falloff of the bevel highlight on long thin bars, no visible "kink" where the rounded edge meets the flat face.
- **Maps to:** `DropletBevel` on bar, Bento tiles, bezel lobes.
- **QML:** swap the height function in `shaders/droplet-bevel.frag`, recompile with `qsb`; static uniforms, no new frames.
- **Restraint:** keep the bevel width ≤ 3 px on 28–30 px bars; do not add refraction of the wallpaper.

## 11. Focal telemetry readout with soft static glow  · value ★★☆☆☆ · cost S
- **Source:** "Glowing Internet Speed Test Widget" (QClay listing) — https://pixlpin.com/d/glowing-internet-speed-test-widget (single large readout "912.3 Mbps" with a neon glow as the focal point; no motion specified).
- **Visual:** one large tabular figure with a faint halo of its own colour, everything else small and muted.
- **Maps to:** NET / Bento telemetry tiles, OSD value.
- **QML:** `Text` at `Theme.sizeXl` + `MultiEffect { shadowEnabled: true; shadowBlur: 0.6; shadowColor: Theme.text @0.25 }` (static, layer cached). Optional count-up on drawer open only, 220 ms.
- **Restraint:** glow uses text colour, never nominal/signal; at most one glowing figure per surface.

## 12. Glass needle with one-shot glint on grab  · value ★★☆☆☆ · cost M
- **Source:** "Glass Cut Marker on Video Timeline" by Adam Pietrasiak — https://pixlpin.com/d/glass-cut-marker-on-video-timeline → https://x.com/pie6k/status/2119148500315209821 (frosted-glass pin with needle handle dragged across waveforms; transcript stays in sync).
- **Visual:** the media seek thumb is a small glass lozenge with droplet bevel and a 1 px needle down through the waveform/spectrum strip.
- **Maps to:** MPRIS scrubber in TacticalIsland / MixerDrawer.
- **QML:** reuse `DropletBevel` + `PrismRim` on a 10×16 item; fire `GlintPulse.trigger()` on press only. Waveform `Theme.muted`, played part `Theme.textSecondary`.
- **Restraint:** the source's waveforms are amber — Chameleon must not (amber = fault). No glint on hover or on position updates.

---

### Considered and excluded
- "Moody Status Badges" (https://x.com/aleksksaa/status/2125246139771535841): loops through states with animated faces and pastel per-state hues → continuous motion + colour roles.
- "Liquid Glass Edge Vertical Carousel": continuous scroll + edge refraction on images.
- uiverse/codefronts conic-gradient rotating border glow: continuous animation; also Hyprland `borderangle` looping — same reason.
- CRT scanlines / phosphor glow from the industrial-brutalist skill: noise at rest, fights hairline discipline.


---

## Round 2 — animation ideas from Uiverse, Animata and Codrops (2026-12-01)

Read from each project's public source (codse/animata, uiverse-io/galaxy, codrops/*), so timings below are the originals'.
Nothing is copied; each idea is re-cut for Chameleon's rules: animate opacity / Translate / scale only, every duration through
`Theme.animMs()`, instant under reduced motion, **nothing moves at rest** (looping originals become one-shot, event-driven).
Ideas already in round 1 (#5 dot-matrix glyphs, #8 rolling count) are refined here, not repeated.

### R1. Decode-scramble labels  · value ★★★★★ · cost S
- **Source:** Codrops *LineTextHoverAnimations* ("terminal-like look"), Animata *gibberish-text*. Each character flickers random
  glyphs (~30 ms per swap) and resolves left→right, ~60–70 ms stagger.
- **Chameleon:** our mono type makes this native. Use when a label *changes meaning*: NET // status, the active-window nameplate,
  SYS.CFG tab title, launcher's selected row. Cap at ~400 ms total; glyph set = A–Z 0–9 / \ _ so width never jumps.
- **Rest:** static text. Reduced motion: swap instantly.

### R2. Per-digit spring ticker (upgrade of #8)  · value ★★★★☆ · cost S
- **Source:** Animata *ticker*: each digit is its own vertical column on a spring (stiffness 150 − 2×index, damping 15), so the
  rightmost digits settle a beat after the left ones.
- **Chameleon:** clock minutes, VOL %, CPU/MEM %, notification count. A `Translate.y` per digit column clipped to one line.

### R3. Line indicator that snaps between items  · value ★★★★★ · cost S
- **Source:** Codrops *LineMenuStyles*: one line travels to the chosen item with `cubic-bezier(1, 0.01, 0, 1.22)` over 0.5 s —
  a held start, a fast travel and a small overshoot.
- **Chameleon:** the workspace-chip underline and the SYS.CFG tab strip. One shared Rectangle moved by `Translate.x` + `scale.x`
  (stretches toward the target, then contracts), signal colour = selection, which is exactly what signal is for.

### R4. Pixel-fragment popup reveal  · value ★★★★☆ · cost M
- **Source:** Codrops *PixelGooeyTooltip*: the tooltip is a grid of cells that appear in a sweep or scatter order, 0.1 s each, expo
  ease, 40 ms show/hide intent delay.
- **Chameleon:** bar tooltips and the Wi-Fi / Bento popups open as a dot-matrix sweep from the anchor edge (ties into round-1 #5).
  A Repeater of cells with staggered opacity, removed once open (no cost at rest).

### R5. In-place status morph for actions  · value ★★★★☆ · cost S
- **Source:** Animata *status-button*: the label exits downward (75 ms), a spinner pops in on a spring, then the result.
- **Chameleon:** APPLY in SYS.CFG, Wi-Fi CONNECT, capture SAVE: `APPLY` → `[··]` → `OK` (nominal) or `[!] FAIL` (warning)
  inside the same chip, so feedback lives where you clicked instead of in a toast.

### R6. Drawn check + overshoot knob for toggles  · value ★★★☆☆ · cost S
- **Source:** Uiverse checkboxes/switches (galaxy: mrpumps31232/heavy-bear-50, Nawsome/witty-emu-55, sabin-koju/spicy-robin-42):
  the tick is drawn by animating the stroke dash offset (0.3 s), and the knob travels on
  `cubic-bezier(0.175, 0.885, 0.32, 1.175)` over 0.35 s, widening slightly while pressed.
- **Chameleon:** TacticalToggle: knob overshoot + press squash (`scale.x` 1.15 while held); checkbox rows draw their tick
  (`ShapePath.dashOffset`).

### R7. Shared-axis text swap  · value ★★★☆☆ · cost S
- **Source:** Animata *shared-axis-y*: outgoing text fades up and out (140 ms), incoming rises in (180 ms), 78 ms stagger.
- **Chameleon:** media title/artist changes, clock date rollover, launcher mode label. Cheaper and calmer than R1; use R1 for
  status, R7 for content.

### R8. Close-the-gap list removal  · value ★★★☆☆ · cost S–M
- **Source:** Animata *transition-list*: a removed row scales to 0 while its slot collapses (0.5 s).
- **Chameleon:** notification history and toasts: the dismissed card fades/scales out, followers glide up with `Translate.y`
  (not height, per the motion rules), so the list never jumps.

### R9. One-lap border trail on completion  · value ★★★☆☆ · cost S
- **Source:** Animata *animated-border-trail*: a bright segment runs around the border (10 s, linear, infinite).
- **Chameleon:** never infinite. One 600 ms lap around an island when a long job finishes (capture saved, agent done,
  update applied), then gone. A signal-coloured dash along the island's own outline path.

### R10. Column-wipe screen transition  · value ★★★☆☆ · cost M
- **Source:** Animata *vertical-tiles*: the screen is cut into columns that slide away with a 50 ms stagger,
  `cubic-bezier(0.45, 0, 0.55, 1)`, 0.5 s.
- **Chameleon:** unlock (lock screen → desktop) and the wallpaper-change hand-off: chassis-coloured columns slide out, echoing
  the bottom ruler's ticks.

Also seen, not recommended: LED-board random twinkle (constant motion at rest), focus-blur-resolve (a blur per frame is
too costly for bar text), speed-dial / flower menus (no matching surface yet).

**Built (branch `feat/motion-round2`):** R3 as the workspace-chip selection line, R1 on SYS.STATUS and the active-window
nameplate/class chip, R5 on the Wi-Fi connect row (`[··]` → `OK` / `[!] FAIL`, then LINKED / signal). Pure rules in
`components/MotionText.js` (`tools/motion-check.mjs`); `components/Decoder.qml`, `components/StatusMorph.qml` are reusable.
Also built (branch `feat/motion-round2b`): R2 as `modules/bar/RollingLabel.qml` on the clock and VOL readout; R8 on the
notification toasts (dismissed card fades/slides out, followers glide up; the surface holds its height until the glide ends,
since shrinking it mid-move made Hyprland squash the buffer).
Also built (branch `feat/motion-round2c`): R9 as `components/LapTrail.qml`, one lap around the Herdr module when an agent
finishes; R7 on the Tactical Island track title (StatusMorph with `direction: -1`).
Also built (branch `feat/motion-round2d`): R4 as `components/PixelReveal.qml` on the Tactical Island drawer and the Bento panel
(dot-matrix cover dissolving from the bar edge, ~300 ms, cut corners respected).
R10 deferred: `lock/shell.qml` is at its 280-line ceiling, a session-lock surface cannot show the desktop through itself (so the
wipe could only dissolve into chassis colour), and testing needs `tools/smoke.sh --lock`, which restarts the live shell.
Not yet: SYS.CFG APPLY and the NET module (another agent has uncommitted edits there).

**Suggested first three:** R3 (workspace/tab line), R1 (decode labels) and R5 (in-place status). All are small, use only the
cheap properties and touch the surfaces you look at most.
