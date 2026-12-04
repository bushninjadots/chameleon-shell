# Wallpaper Switcher Replacement Implementation Plan

> **For agentic workers:** Follow this plan in the current shared working tree because the approved carousel and related changes are already present there.

**Goal:** Replace Chameleon's old filmstrip switcher and rejected sprite-hand view with the user's orb-free hand carousel.

**Architecture:** Keep `WallpaperSwitcher.qml` as the existing overlay and preserve its service integrations and bottom controls. Make `WallpaperCarousel.qml` the sole browser, keep one selected index in the switcher, and replace the old animated atlas with the supplied transparent hand cutout.

**Tech Stack:** Quickshell, Qt Quick/QML, existing Chameleon wallpaper services and Theme tokens.

**Spec:** Approved direction in `/home/bender/Downloads/wallpaper-wheel-cosmic-preview/HOODED-CAROUSEL-DESIGN.md` and the user's request to replace the current switcher.

## Global Constraints

- Keep the hooded figure and hand; remove only the orb.
- Keep the hand still after its entrance; wallpaper cards move around the taller carousel arc.
- Preserve local and Wallhaven apply routes, scanning and pagination, sort and color controls, effects, Studio handoff, random selection, keyboard navigation, mouse wheel, touchpad drag, focus dismissal, and `Theme.reducedMotion`.
- Use `Theme.*` for all QML colors and type sizes; do not touch unrelated working-tree changes.
- Do not restart the user's live Quickshell session.

## Review Focus

- Local and remote item selection stays in sync when the source list refreshes or Wallhaven pagination appends results.
- Scroll and drag only select; applying still requires clicking the front card or pressing Enter.
- The carousel stays within a narrow output and the reduced-motion state keeps its resting path visible.

---

### Task 1: Promote the orb-free carousel

**Files:**
- Modify: `modules/WallpaperSwitcher.qml`
- Modify: `modules/wallpaper/WallpaperCarousel.qml`
- Modify: `modules/wallpaper/WallpaperCarouselCard.qml`
- Modify: `modules/wallpaper/WallpaperHand.qml`
- Add: `modules/wallpaper/assets/palm-no-orb.png`
- Remove: `modules/wallpaper/assets/hand-flick.webp`

**Interfaces:**
- Consumes: `WallpaperService`, `WallhavenService`, `WallpaperStudioService`, `Theme`, and the current `WallpaperCarousel` selection/apply signals.
- Produces: the existing switcher overlay with the carousel as its only browsing view and the same apply behavior.

- [ ] Replace the strip index with one `currentIndex` in `WallpaperSwitcher.qml`; keep sorting, Wallhaven, Studio, random, effects, and Escape behavior.
- [ ] Make the carousel the only browser; retain wheel, drag, keyboard, applied-state, focus, and reduced-motion behavior.
- [ ] Replace the sprite animation with the supplied transparent, orb-free image; retain only the entrance rise.
- [ ] Inspect the real component at wide, intermediate, and narrow sizes in an isolated render; confirm selection/apply separation and no QML load errors.
