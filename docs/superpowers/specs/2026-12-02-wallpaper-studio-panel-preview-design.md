# Wallpaper Studio — Panel Preview design

**Date:** 2026-12-02
**Status:** approved

## Intent

Wallpaper Studio's **MAKE PANELS** section only shows the result after clicking
COMPOSE. Add a live preview of the current strips / shards / slice setup so the
user can see the composition before writing a full-size wallpaper.

## Approach

- `WallpaperStudioService` gains a debounced preview job:
  - Runs the existing `tools/make-panels.sh` at a small preview size
    (`640 × round(640 * minH / minW)`, normally 640×360).
  - Passes the current `panelMode`, `panelGap`, `panelAngle`, `panelBorder` and
    `panelQueue`, exactly like `runMakePanels()`.
  - Writes to `~/.cache/chameleon/panel-preview.jpg`; the UI appends a revision
    query so Qt reloads the image.
- A 250 ms timer collapses rapid mode/gap/angle/border/queue changes.
- Queue changes with fewer than two images hide the preview; failures leave the
  last good preview in place.
- The inspector shows the preview above COMPOSE. COMPOSE still runs the full
  monitor-resolution job; the preview is informational.

No new dependencies: ImageMagick and `make-panels.sh` are already required by the
existing compose action.

## Files

| File | Change |
|---|---|
| `services/WallpaperStudioService.qml` | preview path, revision, debounce timer, process |
| `modules/wallpaper/StudioInspector.qml` | preview image + busy label in MAKE PANELS |

## Success

Selecting 2–6 images and toggling STRIPS / SHARDS / SLICE, gap, angle or edge
updates a visible preview within a fraction of a second, with the same geometry
the final COMPOSE will use.
