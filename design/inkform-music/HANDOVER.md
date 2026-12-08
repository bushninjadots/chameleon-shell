# Inkform Music — design handover

## What this is

A full-screen music surface for Chameleon: a spinning record whose rim sheds ink particles in time with the audio, transport controls, and a borderless tab rail (Lyrics, Queue, Playlists, Artist). An ink line drawn from the live waveform connects the record to the current lyric.

| Source | Path | Status |
|---|---|---|
| Interactive prototype (reference for behaviour) | `design/inkform-music/index.html` | Working; plays generated audio |
| Original static mockup | `design/inkform-music-mockup.png` | Look-and-feel reference only |
| Canvas | `design/inkform-music.pen`, page `concept`: frame `Inkform Music mockup` and browser node `Inkform Music — Interactive` | Live preview |

Open the prototype in any browser (`file://…/design/inkform-music/index.html`) and click once before pressing play, because browsers block audio until the page has a click. Everything below describes the prototype. Where the shell's rules differ, the rule wins, and this guide says so.

**Not built yet; ask before building.** `.claude/rules/modules.md` says to ask before inventing large UI that isn't in Figma. This surface isn't in Figma, so confirm the open questions at the end before starting wave 2.

---

## 1. Layout

The prototype is laid out for a 1536×1024 viewport. It has three columns with a 40 px gap and padding of 48 px top, 56 px sides and 56 px bottom.

| Column | Width | Content |
|---|---|---|
| Disc | 460 px | 340 px record, centred; RPM readout 54 px below it |
| Now playing | `minmax(380, 1fr)`, max 470 | Status line, title block, Like/Add, seek, transport, volume; centred vertically, 28 px between groups |
| Library | 470 px | Tab rail and the active view; full height, **no box** |

The library column must not look boxed in: it has no border, no background and no rounded corners. The tabs sit straight on the chassis above a 1 px hairline that fades out to the right. Every view except Lyrics fades to transparent over its last 15 % instead of ending at an edge.

Below roughly 1280 px wide, collapse to two columns: put the disc above the Now playing column and keep the library on the right. The prototype doesn't implement this.

---

## 2. Tokens

The prototype uses hex values only so it can run on its own. In QML, use these `Theme` tokens and no hex values, so Matugen presets restyle the surface live.

| Prototype | Value | QML token | Use |
|---|---|---|---|
| `--bg` | `#141313` | `Theme.base` | Chassis, disc hub, ink-trail fade colour |
| `--line` | `#34322f` | `Theme.hairline` | Tab-rail hairline, Like/Add outlines |
| `--ink` | `#efe6d6` | `Theme.text` | Titles, current lyric, ink particles and ring |
| `--ink2` | `#a49e95` | `Theme.textSecondary` | Artist, times, labels, inactive tabs, hint |
| `--ink3` | `#77716a` | `Theme.muted` | **Decoration only**: past lyrics, row numbers, grip. Never interactive text (see `modules.md`) |
| `--accent` | `#e8553e` | see below | |

The prototype uses one accent for several jobs, but the shell's colour rules split it:

| Accent use in the prototype | QML token | Why |
|---|---|---|
| Active tab, its brush underline, current lyric bar, current queue row, keyboard focus ring | `Theme.signal` | Focus/selection |
| Like on, Shuffle on, Repeat on, Mute on | `Theme.nominal` | "ON" state |
| Seek fill, played part of the spectrum, play-button ring, red ink strand, rim echo ring | `Theme.prismPrimary` | Decorative/progress; not selection |
| Errors (player gone, seek refused) | `Theme.warning` plus `[!]` | Faults only; the prototype has none |

Type: the prototype uses IBM Plex Mono. Use `Theme.font` for UI text, `Theme.fontDisplay` for the title and `Theme.fontMono` for times and RPM. Map sizes by role, not by pixel value:

| Role | Prototype px | Token |
|---|---|---|
| Track title | 44 / 600 | `Theme.sizeXl`, scaled by the surface (see open question 4) |
| Artist / album | 22 / 20 | `Theme.sizeLg` |
| Lyric line | 18 | `Theme.sizeLg` |
| Row title, tab label | 15 | `Theme.sizeMd` |
| Row meta, times, durations | 12–14 | `Theme.sizeSm` |
| Section labels, RPM, status line (uppercase, +0.14em tracking) | 11–12 | `Theme.sizeXs` |

Numbers (times, durations, counts) use tabular figures so they don't shift as they change.

---

## 3. Components and states

### 3.1 Disc

- **Layers, bottom to top:**
  1. Album art in a circular mask. This is the only layer that rotates.
  2. Grooves: faint concentric rings every 4 px at about 12 % black, plus a fixed two-lobe sheen that does not rotate, so the record looks lit from one side.
  3. Inner shadow and a 1 px light outer edge.
  4. Hub: 64 px circle in `Theme.base` with an 8 px dot in `Theme.signal`. No glow.
- **States:**
  - Paused: art desaturated (55 % saturation, 75 % brightness); the disc spins down.
  - Playing: full colour.
  - Track change: the disc scales to 0.9 over 220 ms, swaps the art, then scales back.
- **Readout** under the disc, uppercase, `Theme.textSecondary`:
  - Playing: `"<rpm> RPM · <bpm> BPM"`.
  - Spinning down: `SLOWING`.
  - Stopped: `STOPPED`.
  - Real players report no BPM. Show RPM only, or hide the readout (open question 3).
- **Input:**
  - Drag around the centre to scratch: the art follows the pointer angle, and each full turn seeks 8 s.
  - On release, the disc keeps the drag speed and eases back to its normal speed.
  - Double-click toggles play.

### 3.2 Now playing

- **Status line:** a 6 px dot plus `NOW PLAYING` or `PAUSED`. The dot pulses (opacity 1 → 0.3 → 1 over 1.6 s) only while playing.
- **Like / Add:** 54×46 outlined squares.
  - Like on: the heart fills with `Theme.nominal`.
  - Add on: the plus icon becomes a check.
- **Seek:**
  - 4 px rail at about 14 % white, filled up to the position.
  - 16 px knob that scales to 1.25 on hover or drag.
  - Behind the rail, a 64-bar spectrum (20 px tall, 60 % opacity). Bars before the playhead use the progress colour; the rest use text at 33 %.
- **Transport:**
  - Shuffle, previous, back 10 s, play/pause, forward 10 s, next, repeat.
  - Buttons are 44 px circles; play is 72 px with a 2.5 px ring.
  - Pressed buttons scale to 0.88.
  - Previous restarts the track when more than 3 s in, otherwise it goes to the previous track.
- **Volume:**
  - Mute button and a slider.
  - Muting hides the speaker's sound waves.
  - Dragging the slider also unmutes.

### 3.3 Tab rail

- Four text tabs in a row, 30 px apart, left-aligned.
- Inactive tabs use `Theme.textSecondary`; hover uses `Theme.text`; the active tab uses `Theme.signal`.
- **Brush underline:** a hand-drawn stroke 6 px tall (path below) that slides to the active tab in 400 ms with `Easing.OutCubic`. It spans the label width plus 4 px on each side.
  `M0 4C20 1 40 5 60 2.5S90 3 100 4.5L98 5C70 4 50 6 30 4.5S8 6 0 4z` (viewBox 0 0 100 6, stretched)
- **View change:** the new view fades in over 300 ms and slides 14 px from the direction you moved (from the right when moving to a later tab). The old view fades out the same way.
- Every view starts with a header row: an uppercase label on the left and secondary meta on the right.

### 3.4 Views

| View | Header | Content | States |
|---|---|---|---|
| **Lyrics** | `LYRICS` · `<title> · <n> lines` | Lines 26 px apart. The current line sits at 42 % of the view height and scrolls smoothly toward that spot. It has a 2 px accent bar on the left (grows from 0) and a 1 px progress line under it that fills until the next line. Past lines are at 55 % opacity. The top 22 % and bottom 30 % fade out. | Click a line to seek to it. No synced lyrics: show plain lyrics without highlighting. No lyrics: show "No lyrics for this track" in `Theme.textSecondary`. Loading: the header meta says "Loading…". |
| **Queue** | `NOW PLAYING` · total time | **Now playing:** a 2 px accent bar on the left (no filled box), round 64 px art, title in the accent colour, a 3 px progress line, and a 3-bar level meter while playing (duration while paused). **Up next:** `<n> tracks · <time>`, numbered rows. **Played:** rows marked `·`. | Rows: 44 px art, title, artist, duration. Hovering a row swaps its number for a grip and adds about a 4 % white background. Drag rows to reorder; the drop target shows a 2 px accent line on top. Click a row to play it. Empty Up next: "Nothing queued — pick a playlist." |
| **Playlists** | `YOUR PLAYLISTS` · `<n> saved` | Two-column grid of square covers (10 px radius, bottom gradient) with name and track count. On hover or focus, a 40 px play badge rises in. | Clicking a card opens a detail view in the same tab: "‹ All playlists", 112 px cover, name, count, a Play all pill, and numbered rows with the current track in the accent colour. Play all replaces the queue and switches to Queue. |
| **Artist** | — | Round 118 px portrait with a double ring, name, stats (Monthly, Releases, Liked), the bio capped at 52 characters wide, then `DISCOGRAPHY` as a two-column grid of round covers that turn 40° on hover. The album that's playing has its title in the accent colour. | Clicking an album plays it. The Liked count updates when you like a track. |

---

## 4. Ink field (the signature effect)

There is one rotation angle, `ang`. The album art, the rim ring and every particle are driven by it, which is what keeps them in sync. Keep that structure in QML: a single `real angle` on the host, read by the art's `rotation` and by the canvas.

**Spin.** Normal speed is one turn every four bars of 4/4: `ω = 2π / (16 × 60 / bpm)` rad/s, multiplied by `(1 + 0.5 × bass)`. Each frame, `ω` moves toward that speed with rate 1.6/s while playing and 1.1/s when stopped, which gives the turntable spin-up and spin-down. With no BPM, use a constant 0.45 rad/s.

**Audio input.** Each frame, three smoothed bands are computed with `x += (raw − x) × 0.3`:
- `bass`: average of spectrum bins 1–7.
- `mid`: bins 8–59.
- `high`: bins 60–199.

That is the prototype's 512-bin FFT. With `AudioService.spectrum` (32 bins), use bins 0–2, 3–11 and 12–31. When paused, all three decay by 0.93 per frame. `energy = min(1.4, 1.2 × bass + boost)`. `boost` is a short kick of 0.25–1.0 on track change, seek, like and tab change that decays by 0.94 per frame.

**Rim ring.** 180 points around `R0 = discRadius + 4`. Each point's radius is `R0 + level × 26 × (0.6 + bass)`, where the spectrum is mirrored around the circle (bins run 2 → 92 → 2) so the ring is symmetric. The point angles are offset by `ang`, so the ring's bumps travel with the art. Two strokes:
- Ink colour at `0.35 + 0.4 × energy` opacity, 1.4 px.
- An echo 3 px further out in the progress colour at `0.12 + 0.5 × bass` opacity, 1 px.

**Shed particles.** Stored in polar form `{angle, radius, va, vr, life}`.
- **Spawn:** `3 + 20 × energy + 4 × |ω|` per frame, on random ring points, starting with the disc's angular speed.
- **Rotation:** each particle eases toward `ω × (R0 / r)^1.6`. Close to the rim it turns with the disc; further out it slows, like a vortex.
- **Outward speed:** starts at 9–(36 + 132 × energy) px/s and keeps 25 % of its speed per second.
- **Life:** lasts 1.4–4 s.
- **Drawing:** a streak from last frame's position to this one, in four opacity buckets with one stroke per bucket.
- **Cap:** 1,600 particles.
- **Pointer:** within a 100 px radius, the cursor pushes particles away, both outward and around the disc.

**Ink line.** A cubic Bézier, drawn as 3 strands of 120 points:
- **Start:** the rim at −0.35 rad, right of centre and slightly up.
- **Path:** it dips under the Like/Add row, so it never crosses the title or the times.
- **End:** 8 px left of the current lyric. On any other tab it ends at the active tab label.
- **Shape:** each point is offset by the live waveform × 36 px × `sin(πt)`, which is zero at both ends, plus a slow 6 px sine drift.
- **Colours:** the middle strand uses the progress colour; the outer two use ink.
- **Spray:** dots fly off it at `0.03 + 0.12 × energy` chance per point.

**Trails.** The canvas isn't cleared each frame. A 24 % `Theme.base` wash is painted over it, and the strokes add on top (`lighter`). That fading is what makes the streaks look like ink.

**QML notes**
- `components.md` allows `Canvas` for audio visualizers. Render with `renderStrategy: Canvas.Threaded` and drive it from `FrameAnimation`, not a `Timer`.
- Run the `FrameAnimation` only while `visible && active && !Theme.reducedMotion`.
- At shell scale, start with a 600-particle cap and profile with `qt-qml-profiler`. If the canvas costs more than about 4 ms per frame, move the rim ring and particles to a `ShaderEffect` that reads a 32-bin spectrum texture.
- The art's rotation is a plain property binding (`rotation: host.angle * 180 / Math.PI`), not an `Animation`.
- Request the spectrum (`AudioService.spectrumUsers++`) only while the surface is shown, and release it when hidden.

**Reduced motion** (`Theme.reducedMotion`)
- The disc doesn't spin, and there are no particles or spray.
- The rim ring and the seek spectrum still show levels, updated at most 10 times a second.
- The ink line is still drawn, without the sine drift.
- Lyrics jump to the current line instead of scrolling.
- Every view change is instant.

---

## 5. Motion

| Element | Duration | Curve | QML |
|---|---|---|---|
| Brush underline | 400 ms | OutCubic | `Theme.animMs(400)` on `x` and `width`, or `Translate` plus `scale` to avoid layout animation |
| View enter/leave | 300 ms opacity, 400 ms slide | OutCubic | `opacity` plus `Translate.x` (±14) |
| Lyric bar / colour | 450 ms | OutCubic | `scale` on Y, `color` |
| Lyric scroll | Follows at rate 6/s | Exponential | `Translate.y` updated per frame |
| Disc track swap | 220 ms down, then back | OutCubic | `scale` |
| Art desaturate on pause | 600 ms | Linear | `MultiEffect.saturation` |
| Button press | 150 ms | OutCubic | `scale` 0.88 / 0.92 |
| Knob hover | 150 ms | OutCubic | `scale` 1.25 |
| Playlist badge | 250 ms | OutCubic | `opacity` plus `Translate.y` 6 → 0 |
| Album hover turn | 1200 ms | OutCubic | `rotation` 0 → 40 |

Every duration goes through `Theme.animMs()`. Animate only `opacity`, `scale`, `rotation` and `Translate`, never `width`, `height` or margins.

---

## 6. Input

| Input | Action |
|---|---|
| Space (not on a button) | Play/pause |
| ← / → | Seek −5 / +5 s |
| ↑ / ↓ | Volume ±5 % |
| N / P | Next / previous track |
| L / M / S / R | Like / mute / shuffle / repeat |
| 1–4 | Switch tab |
| ← / → on a focused tab | Move between tabs (roving tabindex) |
| ←→↑↓ on a focused slider | ±3 % |
| Enter on a row | Play that row |
| Drag seek/volume | Scrub (pointer capture) |
| Drag disc | Scratch (8 s per turn); release keeps the speed |
| Double-click disc | Play/pause |
| Pointer over the ink | Pushes particles away (100 px radius) |

In the shell, these keys only apply while the surface has focus. Global binds go through `qs ipc … call chameleon <fn>` in `hyprland.lua` (for example `musicToggle`, `musicNext`).

---

## 7. Where the data comes from

| Prototype (fake) | Shell source | Notes |
|---|---|---|
| Title, artist, album, art | `MprisService.title/artist/album/artUrl` | Fall back to a plain disc in `Theme.surface` when there's no art |
| Position, length, seek | `MprisService.position/length/seekTo()`; check `canSeek` | When seeking isn't allowed, the seek bar and scratching are read-only, the disc still spins, and there's no error |
| Play, next, prev | `MprisService.togglePlay/next/previous` | |
| Shuffle, repeat | `MprisService.toggleShuffle/cycleLoop`, `shuffle`, `loopStatus` | Repeat has three states (none, track, playlist); the prototype only toggles on/off |
| Volume, mute | `AudioService.volume/muted` (system output) | |
| Spectrum, waveform | `AudioService.spectrum` (32 bins, cava) | No raw waveform exists. Build the line's shape from the spectrum: interpolate the bins along the curve and alternate the sign |
| Synced lyrics | `LyricsService.synced` (`[{time, text}]`), `index`, `plain`, `none`, `loading` | Increment `LyricsService.users` while the Lyrics view is shown |
| BPM | none | Constant spin speed (see §4) |
| Queue, playlists, artist bio, discography, Like/Add | **none in MPRIS** | See open questions 1–2 |
| Generated soundtrack (Web Audio) | — | Prototype only; drop it |

---

## 8. Edge cases

- **No player:** the disc stops with no art and the readout says `NO PLAYER`. Title "Nothing playing" (from `MprisService`). Transport buttons are disabled and use `Theme.muted`. Tabs still work but each view shows an empty state.
- **Player disappears while playing:** treat it as stopped and spin down. Don't show a fault unless the user tries an action.
- **Long titles:** the title wraps to two lines at most, then ends with "…". Row titles stay on one line with "…".
- **Art fails to load:** `MprisService.setArt(u,false)` already handles this, so show the plain disc.
- **Very short tracks (under 30 s):** lyrics still map; the current line just changes quickly.
- **Several players:** add a player switcher. It doesn't exist yet; put it next to the status line.
- **Light Matugen palettes:** the ink trails draw with additive blending, which washes out on a light chassis. When `Theme.darkInk` is true, switch to `source-over` with ink at 50 % opacity.

---

## 9. Accessibility (as in the prototype)

- Every icon button has a label, and Like/Add/Mute report whether they're on (`aria-pressed`).
- Tabs use proper tab and panel roles. Only the active tab is in the keyboard tab order; arrow keys move between tabs.
- Seek and volume are keyboard-operable sliders.
- Focus shows a 2 px accent ring 3 px outside the element.
- The hint text and section labels meet 4.5:1 contrast (`textSecondary`). `muted` is only used for decoration.
- Reduced motion is respected (§4).

In QML: set `Accessible.name` and `Accessible.role` on each control, use `activeFocusOnTab`, and show a focus ring in `Theme.signal`.

---

## 10. Build plan

Build in small waves, each verifiable on its own (see `ARCHITECTURE.md`).

| Wave | Files | Done when |
|---|---|---|
| 1. Disc and spin | `modules/music/MusicDisc.qml` (art mask, grooves, hub, `angle`, scratch) | Spins in time with play/pause from `MprisService`; stops completely under reduced motion |
| 2. Ink field | `modules/music/InkField.qml` (`Canvas` + `FrameAnimation`), pure math in `modules/music/InkMath.js` | Ring and particles follow `AudioService.spectrum`; under 4 ms per frame in `qt-qml-profiler`; gated on visible |
| 3. Now playing | `modules/music/NowPlaying.qml` | All transport controls work, including on players that can't seek |
| 4. Tab rail and Lyrics | `modules/music/TabRail.qml`, `LyricsView.qml` | Brush slides; lyrics follow `LyricsService` with loading/none/plain states |
| 5. Queue / Playlists / Artist | `QueueView.qml`, `PlaylistsView.qml`, `ArtistView.qml` | Depends on answers to open questions 1–2 |
| 6. Host and IPC | `modules/MusicSurface.qml` (≤ 350 lines), IPC functions, `hyprland.lua` bind | Opens and closes from a bind; spectrum and lyrics users are released on close |

Before finishing each wave:
- Run `/usr/lib/qt6/bin/qmlformat <file> >/dev/null` on every new file.
- Run `qt-qml-review` on the changed files.
- If you add tokens, also update the Figma `Matugen_Theme` variable (see `AGENTS.md`).

---

## 11. Open questions for the owner

1. **Queue and playlists:** MPRIS has no queue, and the TrackList interface is rarely supported. Options:
   - (a) Hide Queue and Playlists for MPRIS players.
   - (b) Add an MPD or Spotify backend.
   - (c) Show only "Up next" from `TrackList` when the player supports it.
2. **Artist data:** the bio, stats and discography need an online source (for example MusicBrainz or Last.fm through a `tools/*.py` fetcher, cached like the lyrics), or the Artist tab should become "Album" built from MPRIS metadata only.
3. **BPM:** spin at a constant speed, or estimate the tempo from the bass band (beat tracking on cava data)?
4. **Where it lives:** a full-screen overlay (like `WorkspaceOverview`), a Bento card that expands, or an extension of the existing media expander (`design/media-expander/`)? This decides how large the type scales above `Theme.sizeXl`.
5. **Like/Add:** no MPRIS equivalent. Store them locally in `state/` through a service (not by editing JSON by hand), or drop them?

## 12. Known gaps in the prototype

- The last two rounds of changes (round disc, borderless tabs) pass a script syntax check but were never seen on screen; pen.dev's capture stalled. Look at the browser node before using it as the visual reference.
- The disc's light comes from the conic sheen alone; a real highlight that follows the pointer may look better.
- The queue drag uses HTML drag-and-drop, which feels different from QML `DragHandler`. Use the QML version's feel as the reference.
