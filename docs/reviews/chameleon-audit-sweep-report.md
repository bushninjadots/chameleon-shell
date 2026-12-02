# Chameleon Shell — Audit Sweep Verification Report (`CHAM-AUDIT-SWEEP`)

Date: 2026-12-02 · Harness: `node tools/audit-sweep-verify.mjs` (`QT_QPA_PLATFORM=offscreen` + pure JS/static audits + read-only `/proc` & host probes)

## Summary

All **17 / 17** automated verification checks passed cleanly.

| Area | Scope Covered | Result & Measured Numbers | Honest Limits |
|---|---|---|---|
| **A11y & 24 px Targets** (`chameleon-4ss` 4) | Full `modules/` + `components/` interactive QML scan; `ParametricSlider`; `TrayModule`; `BentoSlab` tree | `0` interactive files missing `Accessible.*` (added coverage to 15 remaining files); `ParametricSlider` hit height = `24px`; `TrayModule` = `24×24px`; `25` `Accessible` nodes mounted in `BentoSlab`; `at-spi` daemon active on host | Live Orca / compositor AT-SPI focus announcements remain unverified end-to-end under Wayland |
| **`+N` Overflow Route** (`chameleon-g6x`) | `modules/bar/OverflowBadge.qml` + `DynamicBar.qml` + `ExpanderStrip.qml` + `ExpanderModule.qml` | Interactive `>= 24px` `+N` button (`Enter`/`Space`/click) opens scrollable `Flickable` `OverflowSheet`, keeps expander open, auto-closes on `0` hidden, and restores `activeFocus` to `+N` on close (`overflow-route-check.mjs` `2/2` pass) | Offscreen `OverflowSheet` uses inline preview (`PopupWindow` tested on compositor load) |
| **Bento Keyboard & Physical Drag E2E** | Isolated offscreen Quickshell `BentoSlab` + `BentoViews` + `ControlCenterService` | Keyboard shortcuts (`w` → wifi, `a` → audio, `back()`, `e` → edit); physical `beginDrag`/`updateDrag`/`endDrag` (`notes` → bay 0 slot 0); `Reset layout` → `Undo layout reset`; typing focus guard (`addNote` + blocked `handleKey`) all PASS | Offscreen QPA (`FloatingWindow`); compositor grab/pointer warp in a nested Hyprland session was not automated here |
| **V-12 Grow-From-Tab** (`chameleon-p3y`) | `modules/bar/Module.qml` + `modules/BentoControlCenter.qml` | `inTabs` keeps `centerAnchored = false` so Bento always morphs from its owning tab (`HerdrGeom.paths` + `Scale` origin at `(growAnchorX, growAnchorY)`); `Module.hostInfo()` honors `tabDepth` overrides | Mid-transition frame pixels not grabbed under live Wayland (`grabToImage` callbacks do not fire under `offscreen` QPA) |
| **Palette, Bright-Wallpaper & Runtime `contrastFloor`** (`chameleon-4ss` 3) | `services/Theme.qml` + `Contrast.js` runtime test + all 9 `presets/*.json` blended over `#111214`, `#F5F2EB`, `#888C92` | Runtime worst-case on default `base`/`surface`/`elevated`: `muted = 4.69:1`, `textSecondary = 6.44:1`, `text = 13.18:1`; adversarial dark-on-dark (`#282A30` on `#25282E`) floored to `4.69:1` / `6.44:1` / `13.18:1` (`Theme.warning` kept amber); preset bright-wallpaper floor `>= 8.79:1` (`glass-pills`) | Composited FBO pixels over live image wallpapers were not captured (`offscreen` QPA skipped `grabToImage`) |
| **Multi-Monitor & Fractional Scaling** (`chameleon-4ss` 5) | `BarGeometry.effectiveProfile` + `metrics` + `ControlCenterLayout.clampSlabWidth` | `eDP-1` `1920×1080@1.0`, `CHT1` `1280×720@1.0` (`inset <= 4`), `DP-1` `2560×1440@1.25`, `DP-2` `2560×1440@1.5` (`screenProfiles` override → `notch`, `32px`), `HDMI-A-1` `3840×2160@1.75` (`maxH=520`, single/3-bay) | Single physical monitor (`eDP-1`) attached on host; multi-output hotplug and compositor fractional scaling remain simulated |
| **`LazyLoader` Gating, Performance & Hardware Probes** (`chameleon-4ss` 2) | `shell.qml` (`194/200`L) + offscreen `LazyLoader` toggle + post-restart `/proc` + 40-frame `FrameAnimation` + host & fault probes | Offscreen `LazyLoader` `active=false`/`item=null` when disabled, `item!==null` when enabled; `hyprctl layers` shows zero `chameleon-bezel` when bezel off; live `pid 3364576`: `VmRSS = 462 MB`, **`Anon = 332 MB`** (`-99 MB` anon vs Nov 29 `431 MB` baseline), `51` threads; offscreen 40 frames: `p50=16ms`, `max=17ms`; mocked `nmcli`/`bluetoothctl` error surfaced in `NetworkService.lastError` | Long-soak (2 hr) leak curve not re-measured in this session |
| **Lock Screen R10** (`chameleon-ig8`) | `lock/UnlockWipe.qml` + `lock/shell.qml` | `lock/shell.qml = 280/280` lines; zero `qs.*` imports across `lock/`; `UnlockWipe` 12-column staggered `Translate.y` outro animates with zero errors | Actual PAM + compositor `ext-session-lock-v1` unlock not triggered programmatically to keep host session safe |

## Nine-Preset Contrast Matrix (WCAG 2.1 Primary Text vs Blended Backdrop)

| Preset | Fill Mode | Effective Alpha | Dark (`#111214`) | Bright (`#F5F2EB`) | Mid (`#888C92`) |
|---|---|---:|---:|---:|---:|
| `brutalist` | `solid` | 0.98 | 16.72:1 | 16.08:1 | 16.38:1 |
| `cyber-cockpit` | `solid` | 0.95 | 16.72:1 | 15.01:1 | 15.84:1 |
| `glass-pills` | `glass` | 0.78 | 16.72:1 | 8.79:1 | 12.34:1 |
| `hud-max` | `gradient` | 0.95 | 16.72:1 | 15.01:1 | 15.84:1 |
| `minimal-islands` | `solid` | 0.94 | 16.72:1 | 14.64:1 | 15.65:1 |
| `monochrome-wireframe` | `solid` | 0.96 | 16.72:1 | 15.38:1 | 16.02:1 |
| `rounded-islands` | `solid` | 0.92 | 16.72:1 | 13.87:1 | 15.26:1 |
| `tactical-cockpit` | `solid` | 0.95 | 16.72:1 | 15.01:1 | 15.84:1 |
| `whisper-minimal` | `solid` | 0.92 | 16.72:1 | 13.87:1 | 15.26:1 |
