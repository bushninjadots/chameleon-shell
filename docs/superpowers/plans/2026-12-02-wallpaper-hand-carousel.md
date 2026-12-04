# Wallpaper Hand Carousel Implementation Plan

> For implementation, use the writing-plans workflow and work through the acceptance checks in order. This document proposes the design and implementation. Approve the look and timing at the two preview gates before integrating it into Chameleon.

**Goal** — Turn the existing wallpaper picker into a circular, scrollable gallery with a detailed hand that rises from the bottom and flicks its wrist to move the ring.

**Architecture** — Author and light the hand in Blender. Render the hand as transparent poses for the first Chameleon prototype and draw the carousel as interactive QML cards. Tie both to one selection and motion controller. Keep wallpaper discovery, previews and application in the existing picker and services.

**Tooling** — Blender, glTF 2.0, Qt Quick, Quickshell and the existing Chameleon wallpaper services. Installed Blender was verified. The local Qt import tree contains QtQuick3D SpatialAudio only. A live 3D renderer would need a separate dependency check and approval before installation. Qt supports GLB import through [RuntimeLoader](https://doc.qt.io/qt-6/qml-qtquick3d-assetutils-runtimeloader.html).

## 1. Prepare and color the hand

**Input** — `/home/bender/Downloads/hand.glb` is a single mesh with 999,088 vertices and 1,998,476 triangles. Its primitive has positions and indices, one white material, and no UVs, normal attributes, textures, rig, or animation.

- [ ] Import into Blender and save a separate authoring scene. Check pose, winding, wrist opening and silhouette from the camera side. Orient the wrist at the scene origin. Add a wrist pivot and keep a fixed camera so the entrance and flick share the same framing.
- [ ] Make a lighter working mesh. Start with a decimated copy around 40–80k triangles for previews. Retain the original for baking and compare silhouettes, especially around the fingers and nails. Rebuild normals and unwrap the working mesh if using painted textures. Bake small-scale detail from the original once projection is clean. For offline rendering, keep more geometry where the silhouette needs it.
- [ ] Make the first material pass **colored porcelain with fine metallic lines**. Use a deeper tone in creases, a lighter finish on the palm and knuckles, and a separate satin treatment for the nails. Add metallic detail in a few contours rather than every edge. Use a broad key light, a soft rim light and moderate roughness so the fingers read at picker size.
- [ ] Render three crops at the intended size on both a light and a dark desktop background. Compare the neutral pose, left flick and right flick. Approve **one** material and camera angle before baking sequences.

**First preview gate** — The gesture reads in silhouette, the knuckles and nails remain distinguishable at normal scale, and the hand’s finish leaves the wallpaper cards as the primary content.

## 2. Block and render the gesture

Use a relaxed palm-up presentation pose. The first implementation rotates the hand at the wrist and adds a small forearm tilt. A finger snap would require a deformation rig and a separate animation pass.

| Beat | Starting target | Action |
|---|---:|---|
| Entrance | 300–360 ms | Hand rises from below the picker and settles palm-up. Ring fades in during the second half of the rise. |
| Anticipation | 35–55 ms | Wrist cocks slightly against the intended direction. Skip this beat for repeated inputs while the ring is moving. |
| Flick | 75–110 ms | Wrist turns roughly 12–18°. The ring accelerates as the wrist passes the center of the gesture. |
| Settle | 140–200 ms wrist, 180–320 ms ring | Wrist returns to rest. The ring decelerates and snaps to a single front card. |
| Dismiss | 150–200 ms | Ring fades and the hand drops. Keyboard dismissal clears focus and input capture immediately. |

- [ ] Render transparent frames with a small crop around the hand, consistent frame bounds and one shared wrist origin. Start with the resting frame and two short flicks. The large entrance can use QML translation plus a brief pose transition.
- [ ] Test the frames at intended display scale before adding a tint pass. If the metallic accent should track Matugen, export a separate accent mask and tint only that region with the current theme token. Check that light and dark palettes preserve the material’s contrast.
- [ ] Measure decoded memory before choosing a sprite sheet or individual images. A 512×512 RGBA frame is roughly 1 MiB decoded. Start with a budget of roughly 12–20 MiB for the visible hand sequence and validate on the laptop. Stop playback when the picker is hidden or idle.

**Second preview gate** — View a short interactive prototype with the real wallpaper thumbnails. The flick should feel like it launches the ring, without delaying selection or making fast inputs jitter.

## 3. Build the carousel and connect it to the picker

| File | Planned responsibility |
|---|---|
| `modules/wallpaper/WallpaperCarousel.qml` | Draw the front half of the ring, position cards in a tilted circle, and expose selection changes and activation. |
| `modules/wallpaper/WallpaperCarouselMotion.js` | Pure index, wrap, drag-distance and snap calculations that can be unit tested without a compositor. |
| `modules/wallpaper/WallpaperHand.qml` | Present the baked hand poses and consume entrance, flick-direction and dismiss events. |
| `modules/WallpaperSwitcher.qml` | Choose the carousel or current filmstrip and keep one selected wallpaper across the two views. The file is already 343 lines, so put the new geometry and animation in the separate components. |
| `tools/wall-carousel-check.mjs` | Check ring math, selection, reversal and empty or short lists. |

- [ ] Start with the carousel as an opt-in preview in the existing wallpaper picker. Keep its existing open shortcut, sort/filter controls, Wallhaven route and Wallpaper Studio handoff. Leave the existing filmstrip available for comparison and for a missing hand asset.
- [ ] Center the ring horizontally above the palm. Show one large, clear front card with smaller cards to either side. Use position, scale and opacity to suggest depth. Draw only the front portion and a bounded neighborhood of about five to nine thumbnails.
- [ ] Keep one authoritative selected item. Reuse `syncItems()`, `selectPath()`, `applyEntry()`, and `WallpaperService.thumbFor()`. Resolve a changed list by selected path or stable remote item identity where available. Fall back to the first result when that item disappears. Never apply a wallpaper as a side effect of scrolling.
- [ ] Match the existing wheel handling in `components/FilmstripWheel.qml`. Treat a physical wheel notch or left/right key as one step. Let a touchpad swipe or pointer drag build bounded momentum. Reverse smoothly from the current angle. Use one controller for the ring angle and the wrist cue so neither gesture drives the other a second time.
- [ ] Clicking a side card moves it to the front. Clicking the front card or pressing Enter applies it through the existing route. Esc closes. Preserve focus and selected-card announcements, and make the carousel usable with the keyboard alone.
- [ ] With `Theme.reducedMotion`, show the resting pose, skip the rise, wrist rotation and inertial spin, and update selection by single steps. If the preference changes mid-motion, settle immediately on the nearest card. Use `Theme.animMs()` for timed transitions.

## 4. Verify before making it the default

- [ ] Unit-test zero, one, two, and many wallpapers, wrap in both directions, wheel steps, rapid reversal, and a list refresh while moving.
- [ ] Verify keyboard, mouse wheel, physical touchpad and any touchscreen available on Hyprland. Verify that only the front card applies and that closing during an animation leaves focus with the original app.
- [ ] Check light and dark wallpapers, fractional scaling, multiple monitors and a short viewport. Keep the hand clear of the active thumbnail, controls and screen bezel at each size.
- [ ] Check local files, a missing thumbnail, Wallhaven items, and a missing hand asset. Confirm the picker still opens and applies a wallpaper in each applicable case.
- [ ] Inspect GPU/frame timing on the laptop at its native refresh rate. Compare picker startup, scroll smoothness and memory against the filmstrip. Confirm there is no animation loop or image decoding while the picker is closed.
- [ ] Keep the existing picker as the default until the preview passes the live interaction and performance checks. Obtain a decision on making the carousel the default after comparing the two modes.
