# Corner Reactor: tendril bar handoff

This handoff turns the approved Corner Reactor redesign into QML. The current panel, which unwinds toward the centre of the screen, becomes a thin bar. Particle tendrils thrown from the dial pull it out along the screen edge, and closing reels everything back into the dial.

Before you start, read `ARCHITECTURE.md` (§2 ceilings, §3 standards), `DESIGN.md` and `.claude/rules/`. Run `start_work` in Concord before editing and `finish_work` at the end.

## Sources of truth

| What | Where |
|---|---|
| Interactive behaviour (the spec to match) | `design/reactor-prototype.html` opens in any browser. Use SLOW-MO ×4 to study timing and REDUCED MOTION for the fallback. |
| Static states | `design/corner-reactor.pen`, frame `Reactor · Compact redesign`: Collapsed, Opening, Open · Up next, Open · Artist. |
| Motion storyboard and timeline | `design/corner-reactor.pen`, frame `Reactor · Motion storyboard`. |
| Silk stipple shader (pen.dev preview, WebGL1) | `design/shaders/stipple-silk.glsl`, a cousin of `components/shaders/particle-wave.frag`. |
| Current implementation | `modules/reactor/*` (ReactorContent hosts ReactorDial and ReactorPanel; CornerReactor is the PanelWindow). |

The prototype is a behaviour reference, not code to port. It simulates about 1,300 particles in JavaScript on a Canvas. That's fine in a browser and wrong for the shell. See "Rendering" below.

## What the user asked for, mapped to the design

| Request | Design answer |
|---|---|
| Compact dial in the corner, click to open | The dial stays as it is. A click pins it open, the same as `ReactorState.toggle`. Esc or a second click closes it. |
| Tendrils and particles, waveform-like, flowing and fluid | Two particle ribbons along the bar's top and bottom edges, carried by a swirling flow. They orbit the dial when closed. |
| A thin bar, lengthwise, holding everything | The bar is 108 px tall: now playing, transport and seek, visualiser, then a tab strip. |
| Queue/next, playlists, all songs, favourites | Tabs: UP NEXT · PLAYLISTS · SONGS · FAVS · ARTIST. |
| Shuffle and loop | Toggles in the transport row, with the on state accented. |
| Artwork, artist with interesting info | Artwork in the meta block. The Artist tab has a photo, origin and years active, and a one-line fact. |
| Related albums stored locally, other albums not stored | Local covers are solid, with the playing one outlined. Albums you don't have are dashed boxes with FIND. |
| Better seek slider | A dot waveform with the played part accented. Hovering swells the bars near the cursor, and clicking seeks. |
| Better visualiser | A dot spectrum with peak markers and a faint reflection, plus the dial's radial spectrum. |
| Reactive | Audio drives the ribbons, the edge dots and the bar's ripple. The pointer stirs the flow and raises a dot plume in the bar edge. |

## Behaviour spec

### States

`closed` → `opening` → `open` → `closing` → `closed`. A click while opening reverses smoothly, because springs drive the motion and there's no fixed timeline to restart.

### Motion

The motion uses the existing `components/Spring.js` (`Spring.step`). Don't write new easing. Every duration and delay goes through `Theme.animMs()`.

| Channel | Target when opening | Target when closing | Spring (k, c) | Notes |
|---|---|---|---|---|
| `reach` (tendril front) | 1 after 30 ms | 0 after 140 ms | 130, 17 | Slightly underdamped. It leads the bar. |
| `bar` (bar length) | 1 after 90 ms | 0 after 100 ms | 150, 15 | Overshoot is intended. Clamp the drawn length to ≥ 0. |
| `press` (dial squish) | velocity +14 on toggle | velocity +9 | 520, 22 | Scale the dial by `1 − 0.06·press`. |
| `content[i]`, i = 0..4 | to 1 once `bar > 0.82` and t > 300 + 45·i ms | to 0 at once | exponential approach, rate 11/s in and 22/s out | Rise 8 px, slide −10 px, blur 4 px → 0. Use `opacity` and `Translate` only. |

- **Kick.** For about 220 ms after opening, the dial's spectrum dots spread up to 1.8× and a ring expands from 100 to 118 px and fades.
- **Swallow.** Closing pulls the spectrum dots in, to a spread of 0.65, between 280 and 440 ms.
- **Rest.** When `bar` drops below 0.02 after closing, the ring pulses once for 240 ms with an `outBack` feel.
- **Bar leading edge.** The rounded end, radius 54, stretches by `clamp(barVelocity·28, −18, 46)` px into a droplet, with a soft accent glow while the bar is moving.
- **Bar edges.** The top and bottom edges ripple with amplitude `1.2 + 3.5·bass + 2·energy` px and phase `x·0.03 − t·3`. The ripple tapers to 0 over the first 80 px.

### Fluid flow (the tendrils)

- **Two lanes.** One lane runs 3–25 px above the top edge and one runs below the bottom edge, denser near the edge. Each lane follows a wave of amplitude `5 + 16·energy` with a second ripple of 3 px.
- **Leaving the dial.** Near the dial, the lanes blend from the dial's centre line out to the bar edges (smoothstep over `barLeft − cx + 60`), so the ribbons visibly come out of the rim.
- **Release.** A particle joins the flow when its random id is below `0.8·reach`. Otherwise it orbits the dial at radius 102–128 px, swirling at `60 + 200·bass` (plus 80 on hover). About 20 % always stay in orbit, so the halo remains while the bar is open.
- **Reel in.** When a particle is no longer released, the orbit attractor pulls it back with an extra tangential term, so it spirals in. That spiral is the reel-in.
- **Flow speed and trails.** Speed is `150 + 320·bass + 900·(1 − bar)` px/s, so the flow is fast while unrolling and drifts once open. A curl-noise field adds about 45 px/s of swirl. Trails fade 12 % per frame. Fast particles go lighter, from accent to accent2 to text.
- **Front.** Particles are recycled 26 px before the bar's front and fade over the last 150 px, so nothing streaks past the bar's end.

### Pointer

- **Stir.** Within 110 px of the cursor, the flow gets a swirl force (falloff `(1 − d/110)²`) plus 7× the pointer velocity.
- **Edge plume.** Over the bar, a dot plume rises in the nearer edge (Gaussian, σ = 40 px, up to 16 px), following the cursor with lag (rate 14/s). It decays at 4.5/s once the cursor leaves. This is the same contract as `design/pointer-reactive-visualizer.md`.
- **Dial lean.** Hovering over the dial leans it 3 % of the cursor offset toward the cursor. The spectrum spread rises 12 % and the pointer cursor shows.
- **Seek bar.** The waveform bars swell up to 1.7× within about 4 bars of the cursor. Played bars pulse slightly with the spectrum.

### Reduced motion

Follow the existing `root.animate` gate in `ReactorContent.qml:107`.
- No particles, trails, plume, kick, swallow or lean.
- The bar and content cross-fade over `Theme.animMs(160)`, which is 0 under reduced motion, so the change is instant.
- Audio can still update the edge dots and visualiser, at a bounded rate of 10 Hz or less.

## Rendering: how to build it in Qt Quick

Don't port the JavaScript particle loop to `Canvas`: 1,300 particles with trails would blow the iGPU budget. Render the fluid analytically on the GPU instead. That's the house approach already used by `particle-wave.frag`, `silk-threads.frag` and `inkform-ring.frag`.

### 1. `components/shaders/reactor-flow.frag` (new) in a `ShaderEffect`

One full-window fragment shader draws both the ribbons and the orbit halo.

Uniforms:
- `res`, `time`
- `dial` (vec3: cx, cy, r)
- `barRect` (vec4: x, y, w, h)
- `reach`, `barLen`, `curl` (0 → 1 while closing)
- `audio` (vec4: bass, mids, highs, energy)
- `mouse` (vec4: x, y, vx, vy) and `mouseStrength`
- `inkA`, `inkB`, `inkHi` (colours from Theme or the skin)

How it draws:
- **Ribbons.** For each fragment, compute the distance to each lane curve `y = edge ± offset + wave(x, t)`. Advect the lookup with curl noise and turn it into streaks: sample a stretched hash along the flow direction, which gives the look of trails without real history.
- **Stipple.** Quantise to a 3–4 px stipple grid, like `particle-wave.frag`'s `DOT`, so the texture matches the shell.
- **Halo.** Use polar coordinates around `dial`: a ring band at 102–128 px with tangential streak noise rotating at the swirl rate.
- **Release and recall.** Mask the ribbons by `x < dial.x + (front − dial.x)·reach`. Apply `curl` as a bend of the tail back toward `dial` as `reach` falls.
- **Pointer.** Displace the lookup by a swirl and the pointer velocity, Gaussian within 110 px.

Build it with `tools/build-shaders.sh` and commit both the `.frag` and the `.qsb`. `--check` must pass. Look up the `ShaderEffect` property names in the Qt docs MCP rather than guessing.

If the GPU cost on the iGPU measures too high (profile with `qt-qml-profiler`), the fallback is `QtQuick.Particles`. Use an `Emitter` at the rim, a `Turbulence` affector, an `Attractor` per lane, and an `ImageParticle` with `entryEffect` off. Cap it at about 400 particles and keep the same uniform-style inputs.

### 2. `components/shaders/reactor-bar.frag` (new), or the same shader as a second pass

- **Body.** A signed-distance field for a rounded bar with radius `[6, 54, 54, 6]` and rippling top and bottom edges, plus the droplet stretch on the right cap. Fill with `Theme.surface` at 0.96 opacity, then a hairline `Theme.hairline` edge.
- **Edge dot strip.** Inside the body, 2 px dots on a 4 px pitch along both inner edges. Height comes from the spectrum and the plume, up to 5 dots, and the strip stays out of the text lane in the centre 60 px.
- **Spectrum input.** `AudioService.spectrum` has 32 bins. Pack them into 8 `vec4` uniforms, or a 32×1 texture from a tiny `Canvas`/`Image` provider. Hold a refcount through `AudioService.spectrumUsers` only while the bar is visible.

Drawing the body in a shader avoids rebuilding a `Shape` path every frame.

### 3. Content layer (QML Items above the shader)

- **Layout.** A `RowLayout` inside an `Item` positioned at `barRect`. Don't animate `width`: the shader draws the bar's length, and content only appears after `bar > 0.82`, so no width clipping is needed.
- **Animation.** Per segment, animate `opacity` and `transform: Translate`. For the 4 px → 0 blur, use `layer.enabled` with `MultiEffect.blur` only while the value is below 0.98, and turn it off after.
- **Window and input.** `CornerReactor.qml` already masks input to the dial and panel (`Region`). The bar's hit item replaces `panelHit`.
  - Pointer stir outside the bar can't receive events, because the layer-shell window only gets input inside the mask. That's acceptable: the stir works over the dial and the bar.
  - Use a passive `HoverHandler` on the bar and dial for the pointer uniforms. Don't consume clicks.

### 4. Dial (modify `ReactorDial.qml`)

- Add `kick`, `swallow`, `press` and `lean` inputs, all driven from ReactorContent.
- The existing radial spectrum and progress ring stay. Only the spread and scale multipliers are new.
- Keep the "Frames run only while visible, motion on, and something moves" contract in `ReactorContent.qml:124`. Add `|| reach > 0.001 || bar > 0.001 || plume > 0.01` to `running`.

## File plan

Keep within the ceilings: `modules/` files ≤ 350 lines, `components/` QML ≤ 250 lines.

| File | Change | Notes |
|---|---|---|
| `modules/reactor/ReactorContent.qml` | Modify | Springs for reach, bar, press and content, the open/close state, the pointer and plume state, and audio refcount gating. Current: 161 lines. |
| `modules/reactor/ReactorBar.qml` | **New**, replaces `ReactorPanel.qml` | The shader host plus content row (Meta, Transport+Seek, Visualiser, Tabs). About 200 lines, so split if it grows. |
| `modules/reactor/ReactorFlow.qml` | **New** | A thin `ShaderEffect` wrapper for `reactor-flow.frag`, with uniforms bound from the host. |
| `modules/reactor/ReactorSeek.qml` | **New** | The dot-waveform seek bar: swell on hover, click to `MprisService.seekTo`. Use a `Repeater` of dots, or the bar shader if cheaper. |
| `modules/reactor/ReactorTabs.qml` | **New** | The tab rail plus a `StackLayout` of five compact rows. |
| `modules/reactor/ReactorArtistRow.qml` | **New** | Photo, facts, fact line, owned covers, dashed missing albums, related artists. |
| `modules/reactor/ReactorDial.qml` | Modify | `kick`, `swallow`, `press`, `lean`. |
| `modules/reactor/ReactorPanel.qml`, `ReactorLyrics.qml` | Retire or fold in | Ask the user where lyrics go first (see open questions). |
| `modules/reactor/ReactorGeom.js` | Extend | Bar rect, lane maths and droplet radius as pure functions, testable from node. |
| `components/shaders/reactor-flow.frag`, `reactor-bar.frag` and their `.qsb` | **New** | Built with `tools/build-shaders.sh`. |
| `tools/mpd.py` | Extend | Add `songs [offset] [limit] [query]` (an A–Z page) and `favs` (liked files via the sticker `rating=10`, the same rule as the `artist` verb). |
| `services/MpdService.qml` | Extend | Add `songs()` and `favs()` wrappers in the same style as `playlist()` and `artist()`. |
| `tools/reactor-check.mjs` | Extend | Cover the ReactorGeom bar and lane cases (the offscreen mount already exists). |

## Data wiring

| UI | Source |
|---|---|
| Title, artist, art, position, length, play/pause, next, previous, shuffle, loop | `MprisService` (`title`, `artist`, `artUrl`, `position`, `length`, `togglePlay()`, `next()`, `previous()`, `toggleShuffle()`, `cycleLoop()`, `seekTo()`). |
| Favourite heart | `MpdService.liked` / `toggleLike()`. Hide it when the player isn't MPD (`MpdService.isMpd`). |
| UP NEXT | `MpdService.upNext` (first 3 plus a "+N" count). Time left = the sum of the remaining lengths. Click → `playId(id)`. |
| PLAYLISTS | `MpdService.storedPlaylists`, with covers from `artUrl(first)`. Click → `loadPlay(name)`. "+ NEW" is out of scope for v1. |
| SONGS | The new `mpd.py songs` verb, A–Z paged. The ⌕ search icon opens the existing launcher search, or filters later. |
| FAVS | The new `mpd.py favs` verb. |
| ARTIST: photo, origin, years, tags, fact | `ArtistService.request(artist)` → `info` (`image`, `country`, `begin`, `tags`, `bio`). Fact line = the first sentence of `bio`, trimmed. |
| ARTIST: owned albums | `MpdService.artist(name, cb)`, then group by album. The cover is `artUrl(first)`, and the playing album is outlined. |
| ARTIST: not-in-library albums | `ArtistService` `albums[]` (MusicBrainz release groups) minus the owned titles. Match case-insensitively with punctuation stripped. Dashed box shows type and year. FIND opens the MusicBrainz release-group URL with `Qt.openUrlExternally`, so no shell. |
| ARTIST: sounds like | `info.tags` for now. Real related artists need a new source. |
| Spectrum (dial, visualiser, edge dots, flow audio) | `AudioService.spectrum`, holding `spectrumUsers` only while the dial is playing and visible or the bar is open. |

## Theme and token mapping

The prototype hard-codes the Faultline palette. In QML, there are no hex colours outside `Theme.qml` and the presets, and no literal font sizes.

| Prototype | QML |
|---|---|
| `#FF6542` decorative accent (ribbons, wave, spectrum) | `root.ink`, or `Theme.prismPrimary`, so skins and Matugen recolour it live. |
| `#FF937A` secondary accent | `root.ink2` / `Theme.prismTertiary`. |
| `#EEEBEE` hot particle and peak markers | `Theme.text`. |
| Accent used for selection (active tab, playing row, toggles that are on, the play button) | `Theme.signal`. This is the only place signal is allowed (focus/selection). |
| Dashed "not owned" boxes | `Theme.hairline` / `Theme.muted`. This is not `Theme.warning`: missing albums aren't faults. |
| Space Grotesk titles | `Theme.font` (JetBrains Mono). The typography contract has no second family, so flag it to the user if they want one. |
| 11 / 12 / 17 px text | `Theme.sizeMd` (11) / `sizeLg` (12) / `sizeXl` (18). The ramp has no 14. Functional text stays at `sizeMd` or larger; avoid `sizeXs` and `sizeSm` (8 and 9) in the bar. |

## Build order

Do these in small waves and verify each one before moving on.

1. **Geometry and springs, no visuals.**
   - Work: extend `ReactorGeom.js` with the bar rect, lanes and droplet, and add the open/close springs in ReactorContent driving a plain `Rectangle` stand-in for the bar.
   - Verify: `node tools/reactor-check.mjs`. Run the shell by hand and check that click and Esc toggle, and that a mid-animation reversal is smooth.
2. **Bar shader and content row.**
   - Work: `reactor-bar.frag`, ReactorBar, transport and seek wired to MPRIS, the content stagger.
   - Verify: `qmlformat` on every file you change, `tools/build-shaders.sh --check`, and the reduced-motion path.
3. **Tabs and data.**
   - Work: UP NEXT and PLAYLISTS first, using existing MpdService. Then the `mpd.py songs`/`favs` verbs, then ARTIST with the owned/missing split.
   - Verify: `python3 -m py_compile tools/mpd.py`, then a non-MPD player (Firefox MPRIS) to check that hidden tabs fall back sensibly.
4. **Flow shader.**
   - Work: `reactor-flow.frag` with reach, release and curl, the orbit halo, and the audio uniforms.
   - Verify: profile frame time on the iGPU. The shader must stop ticking when hidden, paused and settled, or in reduced motion.
5. **Pointer reactivity.**
   - Work: a passive HoverHandler feeding stir, plume and dial lean.
   - Verify: hover and sweep on two outputs, with no click capture.
6. **Retire ReactorPanel and ReactorLyrics**, or fold lyrics in once the user decides.

Before finishing each wave, run the `qt-qml-review` skill on the changed QML. `tools/smoke.sh` restarts the live `chameleon.service`, so ask the user before running it. Other agents run QA copies from `/tmp`; don't kill them.

## Acceptance checks

- **Opening.**
  - The dial squishes, the spectrum kicks, ribbons leave the rim and run along the edges, and the bar follows with a small overshoot and droplet end.
  - Content fades in left to right, and only after the bar is mostly out.
- **Closing.** Content goes first, then the bar retracts while the ribbons spiral into the dial, then one ring pulse.
- **Reversal.** Toggling mid-animation never jumps.
- **Audio.** The ribbons, ripple and edge dots respond to playback and settle when paused. The spectrum consumer is released when the dial is hidden or idle.
- **Pointer.** Stir and plume track the cursor locally and decay back. No input is captured outside the dial and bar hit areas.
- **Reduced motion.** A plain cross-fade, no particles, and the frame callbacks stop.
- **Theme.** Change the wallpaper (Matugen) and switch skins (none, cyber, relay) while the bar is open. Colours update live with no restart, and text contrast holds on bright wallpapers.
- **Data.** Each tab shows real data, or an empty state that keeps the tab rail layout. The Artist tab handles "no network", where `ArtistService.failed` hides the missing-albums group and shows the owned ones only.
- **Corners.** Top-right and bottom-left mirror the bar direction, as the current `G.corner` does.

## Open questions for the user

1. **Lyrics.** The current panel shows synchronised lyrics. Should they become a sixth tab, a single line in the meta block, or be dropped?
2. **Second font.** The mockups use Space Grotesk for titles, which the typography contract doesn't allow. Should titles use JetBrains Mono, or should a second font token be added?
3. **Open trigger.** The design opens on a click only. Should hover-to-peek stay, as the current behaviour does?
4. **"Sounds like".** Is MusicBrainz tags as a placeholder OK, or should related artists come from a new source (for example ListenBrainz)?
5. **Bar length.** Capped at 1,400 px in the prototype. Should it be a setting (`layout.reactor.barLength`) in `services/state/`?
