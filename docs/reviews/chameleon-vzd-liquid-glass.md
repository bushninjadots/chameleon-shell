# `chameleon-vzd`: Liquid-Glass Reference Comparison, Ports & Proposals

- **Bead:** `chameleon-vzd` (referenced by coordinator as `chameleon-z4m`)
- **Branch / Worktree:** `feat/chameleon-vzd` at `/home/bender/.config/quickshell/chameleon-vzd`
- **Patch:** `/home/bender/.config/quickshell/chameleon-vzd/chameleon-vzd.patch`
- **Reference Inspected:** `/tmp/opencode/liquid-glass/quickshell/{components/Refraction.qml, components/refract.frag, components/ChromeEdge.qml, components/chromeedge.frag, components/Surface.qml, components/LiquidSpan.qml, dock/droplet.frag, effects/EdgeLight.qml, lock/inkprism.frag, dock/Dock.qml, bar/Workspaces.qml}`

---

## 1. Component-by-Component Comparison

| Reference (`liquid-glass`) | Chameleon Equivalent | Where Reference Is Better | Where Chameleon Is Already Stronger |
|---|---|---|---|
| `Refraction.qml` + `refract.frag` | *Missing in Chameleon* (had only `fillMode: "glass"` alpha gradient + Hyprland blur) | Real rounded-SDF rim bending (`t^3`), RGB chromatic dispersion, center magnification (`wallpaper` mode), and self-loop-free outer sampling (`rimOnly = 1` over `ScreencopyView`) | Has bright-wallpaper protection (`Theme.bgLuma` / `Theme.glassFloor`), wallpaper tracking (`WallpaperService.current`), and 45° chamfered geometry math |
| `ChromeEdge.qml` + `chromeedge.frag` | `PrismRim.qml` + `prism-rim.frag` + `Light.qml` | Aspect-normalized angles (`atan(v.x/h.x, -v.y/h.y)`), far-side specular `echo` bounce, soft rim bloom attenuated on light backgrounds, per-corner radii `vec4`, occluder rects (`occ0..occ3`), passive `PointHandler` press lap | Arbitrary `ShapePath` SVG mask (`AdaptiveContainer.pathFor` follows notches, chamfers, skews, tabs), OKLab 3-stop Matugen chroma interpolation, global zero-polling `Light.qml` shared across surfaces |
| `dock/droplet.frag` | `DropletBevel.qml` + `droplet-bevel.frag` | RGB-dispersed entry rim highlight, focused opposite-edge exit caustic (warm core + blue inner fringe), gentle exponential edge darkening | Works on arbitrary chamfered + notched `ShapePath` masks (`sdShape`), `GlintPulse` discrete sweep, zero-cost idle when resting |
| `Surface.qml` | `AdaptiveContainer.qml` | M3 `SpringAnimation` on `radius` + `tonal` color morph (`springMass/Stiffness/Damping`) and embedded `ChromeEdge` | Full parametric engine (radius, 45° chamfers, per-corner overrides, N merged notches, skew, double-bevel, brackets, stepped, keyline contrast guard) |
| `LiquidSpan.qml` | *Missing* (workspace pills jump/slide rigidly) | 1-D indicator where leading edge sprints fast (`spring: 7`) and trailing edge catches up (`spring: 2.3`), zero sibling layout jitter | Supports both `pills` and `chevrons` workspace styles and compact HUD density rules |
| `effects/EdgeLight.qml` | `WindowFocusOverlay.qml` + `WindowFocusRules.js` | Draws `chromeedge.frag` rim light + occluders + spring tracking + focus glint across every mapped Hyprland window, sharing the light direction with shell chrome | Unified `shell.geometry.frame` modes (`brackets \| hairline \| double-bevel \| stepped \| none`), hole clipping (`WFR.frameHoles`), special-workspace & bezel-cutout clamping |
| `lock/inkprism.frag` | `lock/shell.qml` (standalone) | Chromatic ice-blue/white/warm edge band + timed glint sweep over white lock glyphs (`lightX`, `sweep`) | Strictly isolated `lock/shell.qml` (zero `qs.*` imports, `WlSessionLock.secure` 4s `hyprlock` watchdog, `UnlockWipe` 12-column outro) |

---

## 2. What This Worktree Ported (`chameleon-vzd`)
1. **`components/GlassRefraction.qml` + `components/shaders/glass-refract.frag(.qsb)`:**
   - Rounded + 45° chamfered SDF optical edge refraction supporting both `"wallpaper"` (`WallpaperService.current`, cached, zero Wayland capture overhead) and `"screen"` (lazy `Loader`-gated `ScreencopyView`, `rimOnly = 1` sampling strictly outside `-d + 2 + bend * rim * 1.3` to avoid frame feedback loops).
   - Automatic `Theme.bgLuma` contrast damping (`lumaDamp >= 0.28`) on bright wallpapers so refraction never washes out foreground readability.
2. **Opt-in `AdaptiveContainer` Wiring + Host Bindings (zero idle cost when `prismRimOn` is false):**
   - `AdaptiveContainer.qml` (`245/250L`) adds `glassRefract`, `refractSource`, `refractScreen`, `refractStrength`, mounting `GlassRefraction` behind `Shape` only when enabled & visible.
   - Wired on `DynamicBar.qml` (`singleBox`), `SectionStrip.qml` (`cl`), and `BentoSlab.qml` whenever `prismRimOn && fillMode === "glass"`; **`SideRailBar.qml` untouched**.
3. **Upgraded `droplet-bevel.frag(.qsb)` (no breaking uniform changes):**
   - Added `dock/droplet.frag` entry RGB prism split on the lit rim, focused opposite-edge warm/cool exit caustic, and gentle exponential perimeter lens darkening while preserving Chameleon chamfers, `GlintPulse`, and flat interior text clarity.
4. **Upgraded `PrismRim.qml` + `prism-rim.frag(.qsb)`:**
   - Added aspect-normalized highlight blending for wide bars, far-side specular `echo` bounce, and passive `PointHandler` `pressGlint` perimeter sweep (gated on `!Theme.reducedMotion`, zero child click interception) alongside Chameleon's OKLab 3-stop spectrum and global `Light.qml`.
5. **Created `components/LiquidSpan.qml` (`25L`):**
   - Reusable leading/trailing spring indicator primitive honoring `Theme.reducedMotion`.

---

## 3. Extra Ideas Worth Follow-Up Beads
1. **`"prism"` Window Frame Mode in `WindowFocusOverlay.qml`:** Reuse our existing `WFR.frameHoles` + `PrismRim`/`chromeedge` pass in `WindowFocusOverlay` (instead of spawning a separate always-mapped `PanelWindow` like `EdgeLight.qml`) so Hyprland windows and shell glass share `Light.lightPos` and focus glints.
2. **Standalone `lock/shaders/inkprism.frag` (`lock/shell.qml`):** Port `inkprism.frag` directly inside `lock/` (keeping zero `qs.*` imports intact) to cast a gentle prism rim + unlock sweep across clock digits and `[!]` glyphs.
3. **Wire `LiquidSpan` into `WorkspacesModule` & Tab Switchers:** Replace static active indicator switches in `WorkspacesModule` / `Bento` / `TimeBody` tabs with a shared `LiquidSpan` bar/underline.
4. **`AdaptiveContainer` Spring Radius Option & Soft Drop Shadow:** Add an optional spring curve on `radius` transitions (when `motionStyle === "bouncy"` / `"pop"`) and a subtle bottom-weighted dark drop shadow under floating glass pills (avoiding `Qt5Compat.GraphicalEffects` by using multi-stop `Shape`/Shader instead of legacy Qt5 compat).
5. **SYS.CFG Refract Mode Control (`Wallpaper` | `Live Rim` | `Off`):** Expose `refractSource` & `refractStrength` in `DecalsFxCard.qml` / `LookTab.qml` so users can choose zero-overhead wallpaper refraction vs live window rim-only `ScreencopyView`.
