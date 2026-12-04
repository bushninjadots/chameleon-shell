# Prism Glass + Mouse-Reactive Dot Visualizer — Rebuild Reference

Everything needed to rebuild Chameleon's **prism glass finish** (prismatic rim, droplet bevel, glass refraction,
glint pulse, all lit by one desktop light that follows the mouse) and the **audio dot visualizer** that lives along
the bar's edge and reacts to the pointer, in a fresh Quickshell (Qt 6 QML) project. Part 1 explains how it works;
Part 2 is the exact source (a snapshot from 2026-12-03, MIT, ours), ready to copy.

---

## Part 1 — How it works

### 1. The pieces and how they stack

| Layer (back → front) | Component | What it draws | Cost at rest |
|---|---|---|---|
| 1 | `GlassRefraction` | Wallpaper (or live screen) bent inward along the outline's rim, RGB split, slight magnification | Static until the item or wallpaper moves |
| 2 | Chassis fill + sheen | Translucent fill (`glass` mode) + white top-down sheen gradient | Static |
| 3 | `DropletBevel` | Inner 4–8 px lens band: dome highlight facing the light, prism split, warm/cool exit caustic, one-shot diagonal glint | Repaints only when the light, glint or theme changes |
| 4 | Dot visualizer (`surfaceEffect`) | 2×2 px dots rising from the bar's inside edge with the audio spectrum; a plume under the pointer | FrameAnimation runs only while audio moves or the pointer is inside |
| 5 | Content (modules) | — | — |
| 6 | `PrismRim` | 1–1.5 px stroke along the outline, OKLab 3-colour gradient by light angle, specular hot spot + far-side echo, press glint lap | Repaints only when the light moves |

All of them take the **same SVG outline path** (`AdaptiveContainer.pathFor(inset)`; the rim uses inset = rimWidth/2
so the stroke sits inside the edge). Anything that can produce an absolute SVG path (M L H V Q C A Z) works:
the visualizer replays it on a Canvas, the shaders use it as a mask.

```
Light (singleton) ──lightPos (global px)──► PrismRim, DropletBevel   (shader uniform lightLocal = lightPos − item's global origin)
   ▲ pointerAt()/pointerLeft() from any HoverHandler on a lit surface; otherwise glides to the focused window's centre
GlintPulse ──value 0→1 once──► DropletBevel.glint (and PrismRim.pressGlint has its own one-shot)
AudioService (cava, refcounted) ──spectrum[32]──► DotVisualizer.levels
Bar HoverHandler ──dotPointer──► DotVisualizer.pointerX/pointerInside
```

### 2. The light (`services/Light.qml`)
- **One light for the whole desktop**, in global logical pixels. It's event-driven, with no timers.
- A surface reports the pointer with `Light.pointerAt(globalX, globalY)` from a `HoverHandler` (PrismRim does this itself) and calls `Light.pointerLeft()` on leave.
- With no pointer on a lit surface, the light **glides** (260 ms OutCubic) to the focused window's centre (Hyprland `activeWindow.at/size`), or to the first screen's centre if nothing is focused.
- **Refcounted:** consumers do `Light.users++` while drawing and decrement when hidden. With `users == 0` it does nothing, and it holds the Hyprland window feed only while wanted.
- Each consumer converts the light to its own coordinates: `lightLocal = lightPos − (windowOrigin + item.mapToItem(null, 0, 0))`. `windowOrigin` is the window's global top-left (screen.x/y plus layer margins). Re-map when the item moves, not only when the light moves (bind x, y, width, height and windowOrigin as dependencies).

### 3. Prismatic rim (`PrismRim.qml` + `prism-rim.frag`)
- A `Shape` strokes the outline in opaque white; `layer.effect: ShaderEffect` turns that mask into the rim.
- **Normal:** a superellipse-ish normal `g = sign(q)·|q|^5`, blended 35 % with the plain radial direction so long, thin bars still get smooth directional highlights.
- **Colour:** the angle between the normal and the light picks a position `t` on a 3-stop gradient (colorA → colorB → colorC) blended in **OKLab**, which avoids muddy middles. In Chameleon the stops are the Matugen primary, tertiary and secondary (`Theme.prismPrimary/Tertiary/Secondary`).
- **Specular:** `pow(facing, 6)` hot spot facing the light, plus a far-side echo `pow(max(-n·l, 0), 8)·echo`.
- **Highlight blend:** speculars push OKLab L towards 0.97 and reduce chroma, so highlights go white-hot instead of neon.
- **Alpha:** `intensity · mix(baseLevel, 1, lobe)`, so the rim away from the light rests at about 28 %.
- **Press glint:** any press on the parent runs `pressGlint` 0→1 over 320 ms. The shader sweeps a Gaussian (σ ≈ 0.38 rad) once around the rim. Values 0 and 1 mean off.
- **Defaults:** rimWidth 1.25, intensity 0.9, baseLevel 0.28, echo 0.35. The output is premultiplied.

### 4. Droplet bevel (`DropletBevel.qml` + `droplet-bevel.frag`)
- A filled outline mask; the shader shades only an **inner band of bevelWidth px**. In Chameleon that's `clamp(bodyH·0.22, 4, 8)`.
- **SDF:** a rounded box or 45° chamfer is rebuilt in the shader (`sdShape`), and the gradient gives the edge normal.
- **Dome profile:** `u = 1 − depth/bevelWidth`, slope `u/√(1−u²)` capped at 4, giving the 3D normal `N = (n·slope, 1)`.
- **Light:** the light sits at height `max(m, 24)·2` above the plane. The term is `ndl = N·L − L.z`, which is 0 on the flat interior and signed on the rim.
- **Lit side:** an RGB prism split, three Gaussian ring bands at depths 1.0/1.35/1.75 (scaled by bevelWidth/6) for R, G and B.
- **Far side:** an exit caustic, a warm core (1, .84, .62) at depth 2.4 and a cool fringe (.55, .72, 1) at 4.1.
- **Fresnel and darkening:** `u³`, plus slight lens darkening near the edge when not lit.
- **Glint:** a diagonal Gaussian sweep across `(uv.x+uv.y)/2` driven by GlintPulse.
- Highlights are drawn with `tint` (Theme.text) over `shade` (Theme.base). Always pass opaque colours, because the shader blends straight sRGB.

### 5. Glass refraction (`GlassRefraction.qml` + `glass-refract.frag`)
- **Two sources:**
  - `"wallpaper"`: free. It crops the current wallpaper image at screen size with `PreserveAspectCrop`, so it lines up with the real wallpaper.
  - `"screen"`: a live `ScreencopyView`, loaded lazily only while wanted.
- **Wallpaper mode:**
  - Pulls backdrop pixels inward along a rim band of `min(16, min(w,h)·0.4)` px with a cubic falloff `bend = t³`.
  - Magnifies the interior by 5 %·strength.
  - Applies chromatic aberration: R and B sampled ±`n·bend·2.8·strength` apart.
  - Alpha is 0.14 base + 0.76·bend.
- **Screen mode:** samples **only outside the shape** (`px + n·(−d + 2 + bend·rim·1.3)`), so it never reads its own previous frame (no feedback loop). The interior is left to the compositor's blur.
- **Bright wallpapers:** `strength·max(0.28, 1 − max(0, bgLuma − 0.45)·0.9)`, so the effect dims on bright backgrounds.

### 6. Glint pulse (`GlintPulse.qml`)
- A one-shot 0→1 value (220–300 ms, OutCubic) that rests at 0. It is triggered only by discrete events: panel open, tile toggle, device connect, "glass phase lock" (enabling the rim).
- Nothing repeats. Reduced motion or an inactive host resets it.
- It holds no `Light.users`; the surface drawing the bevel does.

### 7. Mouse-reactive dot visualizer (`DotVisualizer.qml` + `vis/DotField.js`)
- **Canvas** (an exception to the GPU-first rule, allowed because it's a live audio visual). It draws only while something moves.

**Setup** (on outline, size or flip change, the `dirty` flag):
1. `Field.trace(ctx, outline, dx, dy)` replays the SVG path into the Canvas path. It supports M L H V Q C A Z, with SVG arcs converted to `ctx.arc`.
2. `edgeSamples`: every `pitch = 3` px across, it scans from the bar's inside edge (top for bottom bars, bottom for top bars) with `isPointInPath` to find the first inside pixel and the inside depth there, minus `edgeInset` on both ends. Each sample is `{x, y, depth}`. `aperture` inverts the test, for bezel/frame shapes where the inside is a hole.
3. Optional `sideSamples` (a "cascade" down the side walls of a drawer) and `buildSandbox` (a particle floor/ceiling/wall map).

**Per frame** (FrameAnimation, dt capped at 0.05, only while `audioMoving || pointerInside || lift > 0.005 || sandboxMoving`):
- `phase += dt·1.8`: the colour bands drift slowly along the bar.
- **Cursor follow:** frame-rate-independent exponential smoothing `approach(v, target, dt, τ) = target + (v − target)·e^(−dt/τ)`, with τ = 0.05 s for the cursor and 0.13 s for a lagging **wake** point. On entry it snaps instead of sweeping in from the last spot. Velocity is tracked for the particles.
- **Lift:** 0→1 while the pointer is inside (τ 0.035 s in, 0.09 s out).
- **Audio smoothing per bin:** τ 0.075 s rising, 0.14 s falling. It stops when every bin is within 0.01.

**Paint** (per sample column x):
- `amplitude = smoothed[floor(x/width · bins)]`.
- `hotspot = lift·bell(x − cursorX, 48)` and `plume = 18·hotspot + 5·lift·bell(x − wakeX, 65)`, where `bell(d, r) = e^(−(d/r)²)`.
- `extent = min(depth, maxLift, (amplitude·10·strength + plume·√strength)·edgeMask)`.
- Dots are 2×2 px every `pitch` px from the edge inward. Alpha fades linearly to the tip and is boosted by `0.55·hotspot` near the pointer.
- **Colour:** a 24-step ramp interpolated through prismPrimary → prismSecondary → prismTertiary. The band is `floor((1 + sin(x·0.018 − phase))·23/2)`, a slow rainbow wave.
- `strength = intensity·(1 − 0.38·bgLuma)`, so it is calmer on bright wallpapers.
- **Masks:**
  - `skipX1..skipX2`, faded over `skipFade` px, hides the dots under an open popout's mouth (the stage's mouthX1/X2 ±10, once reveal > 0.85).
  - `sideFade` softens the ends.
- `maxLift = clamp(barH·0.6, 5, 18)`.

**Sandbox mode** (used inside the Control Center slab):
- 110–220 particles with gravity of 460 px/s².
- They pile up on the floor (heaped neighbours push sideways) and slide down slopes.
- The low-band average (first 6 bins) **kicks particles up** in time with the bass.
- With cascade on, "drops" run down the side walls and respawn.
- The pointer pushes them away within 68 px (bell radius 44, plus cursor velocity).

**Bar wiring:**
- One `HoverHandler` on the bar window gives `dotPointer` (window px, or (-1, -1) when outside).
- `BarDotVisualizer` subtracts its scene x/y and sets `pointerInside` when inside its own box.
- The bar enables the effect only when `dotEnabled`, intensity > 0, audio isn't muted, a player is playing, and not in edit mode.
- Settings live in `geometry.dotVisualizer.<barId>`: `dotEnabled` (bool), `dotIntensity` (0–1, default 0.65), `dotPointer` (bool, default on), `dotFlip` (bool: grow from the other edge).

### 8. Audio feed (`AudioService` + `tools/cava-raw.conf`)
- `cava` runs only while `spectrumUsers > 0`, with raw ASCII output: 32 bars, 30 fps, values 0–100 separated by `;`, one frame per line. Each frame is parsed into `spectrum[32]` in 0..1.
- It's started through `tools/pdeath-exec.sh` so cava dies with the shell.
- On a crash or a missing binary it clears the spectrum and retries with backoff (3 s, 6 s, 12 s…, at most 5 tries).
- Consumers refcount it: `AudioService.spectrumUsers++` while visible.

### 9. Rules that keep it cheap (keep these when porting)
- Every effect is a `Loader` gated on its toggle, and on width > 0 and height > 0.
- Shaders: uniforms change only when the light, glint or theme changes, so a resting effect adds no frames. Use `layer.smooth: true` and `preferredRendererType: Shape.CurveRenderer`.
- Canvas: `FrameAnimation.running` only while something moves. `requestPaint()` on property changes otherwise.
- Refcount everything external (Light.users, spectrumUsers, Hypr.windowUsers).
- **Reduced motion:** no glints, no lift or plume, audio levels snap with no smoothing, and the light snaps instead of gliding.
- Shaders are compiled with `qsb --glsl "100 es,120,150" --hlsl 50 --msl 12 -o x.frag.qsb x.frag` (package qt6-shadertools; Arch puts it at `/usr/lib/qt6/bin/qsb`).

### 10. Porting checklist (new project)
1. Copy the files in Part 2. Keep the folder layout `components/`, `components/shaders/`, `components/vis/`, `services/`.
2. Provide these from your theme, or replace them with literals:
   - `Theme.prismPrimary`, `prismSecondary`, `prismTertiary` (3 accent colours);
   - `Theme.text` and `Theme.base` (bevel tint and shade);
   - `Theme.bgLuma` (0..1 wallpaper brightness; use 0.3 if unknown);
   - `Theme.reducedMotion`;
   - `Theme.animMs(ms)` (return ms, or 0 under reduced motion).
3. Change Light's idle target if you're not on Hyprland. `_rest()` only needs a point: replace `Hypr.activeWindow` with the screen centre.
4. `GlassRefraction` needs a wallpaper path; in the source that's `WallpaperService.current`. Its screen mode needs `Quickshell.Wayland`'s `ScreencopyView`.
5. Build the shaders (`tools/build-shaders.sh`) and check that the `.qsb` files sit next to the `.frag` files.
6. Stack them as in §1 over your container's outline path. Pass `windowOrigin` = the window's global top-left.
7. **Visualizer:** give it the same outline, `fromTop = isBottomBar`, `levels = AudioService.spectrum`, and the pointer from a HoverHandler on the bar window.

---

## Part 2 — Source (snapshot 2026-12-03)

### services/Light.qml
```qml
pragma Singleton
import QtQuick
import Quickshell

// Light — the single desktop light source behind the prismatic rim (design/master-spec.md §2.2).
// Runtime only: never persisted to state/*.json. Event-driven, no polling and no timers:
//   - shell surfaces report the pointer with pointerAt(gx, gy) / pointerLeft() from a HoverHandler;
//   - otherwise the light glides to the focused Hyprland window's centre (Hypr.activeWindow);
//   - with no focused window it rests on the first screen's centre.
// Consumers hold `users` while visible and read lightPos in global logical px.
// Panel-local light = lightPos minus the panel's global origin (screen.x/y + window offset + item pos).
Singleton {
    id: root

    property int users: 0
    readonly property bool wanted: users > 0

    readonly property point lightPos: _pos

    property bool _pointerInside: false
    property var _windowCentre: null
    property bool _glide: false
    property bool _hyprHeld: false
    property point _pos: Qt.point(0, 0)

    // Only focus changes glide (one animated point, so one update per frame); pointer tracking is direct.
    // Reduced motion snaps.
    Behavior on _pos {
        enabled: root._glide && !Theme.reducedMotion
        PropertyAnimation { duration: Theme.animMs(260); easing.type: Easing.OutCubic }
    }

    function pointerAt(gx, gy) {
        if (!wanted || !isFinite(gx) || !isFinite(gy)) return
        _glide = false
        _pointerInside = true
        _pos = Qt.point(gx, gy)
    }

    function pointerLeft() {
        if (!_pointerInside) return
        _pointerInside = false
        _rest()
    }

    function _centreOf(win) {
        if (!win || !Array.isArray(win.at) || !Array.isArray(win.size)) return null
        const x = Number(win.at[0]) + Number(win.size[0]) / 2
        const y = Number(win.at[1]) + Number(win.size[1]) / 2
        return (isFinite(x) && isFinite(y)) ? Qt.point(x, y) : null
    }

    function _screenCentre() {
        const s = Quickshell.screens.length ? Quickshell.screens[0] : null
        return s ? Qt.point(s.x + s.width / 2, s.y + s.height / 2) : Qt.point(0, 0)
    }

    function _rest() {
        if (!wanted || _pointerInside) return
        _windowCentre = _centreOf(Hypr.activeWindow)
        const p = _windowCentre || _screenCentre()
        _glide = true
        _pos = p
    }

    function _holdHypr(on) {
        if (on && !_hyprHeld) { Hypr.windowUsers++; _hyprHeld = true; Hypr.refreshWindows() }
        else if (!on && _hyprHeld) { Hypr.windowUsers = Math.max(0, Hypr.windowUsers - 1); _hyprHeld = false }
    }

    onWantedChanged: {
        _holdHypr(wanted)
        if (wanted) {
            const p = _centreOf(Hypr.activeWindow) || _screenCentre()
            _glide = false
            _pos = p
            _rest()
        } else {
            _pointerInside = false
        }
    }

    Connections {
        target: Hypr
        enabled: root.wanted
        function onActiveWindowChanged() { root._rest() }
    }
}
```

### components/PrismRim.qml
```qml
import QtQuick
import QtQuick.Shapes
import qs.services

// PrismRim — 1–1.5px prismatic chrome rim (design/master-spec.md §2.2 + echo / press glint).
Item {
    id: root

    property string path: ""
    property real rimWidth: 1.25
    property point windowOrigin: Qt.point(0, 0)
    property bool active: visible
    property real intensity: 0.9
    property real baseLevel: 0.28
    property real echo: 0.35
    property real pressGlint: 0
    property color colorA: Theme.prismPrimary
    property color colorB: Theme.prismTertiary
    property color colorC: Theme.prismSecondary

    function _origin() {
        const p = root.mapToItem(null, 0, 0)
        return Qt.point(root.windowOrigin.x + p.x, root.windowOrigin.y + p.y)
    }
    function triggerPress() {
        if (!root.drawing || Theme.reducedMotion) { pressAnim.stop(); pressGlint = 0; return }
        pressAnim.restart()
    }

    readonly property bool drawing: active && visible && !!Window.window && Window.window.visible && path !== "" && width > 0 && height > 0
    property bool _held: false

    Accessible.ignored: true

    function _hold(on) {
        if (on && !_held) { Light.users++; _held = true }
        else if (!on && _held) { Light.users = Math.max(0, Light.users - 1); _held = false }
    }
    onDrawingChanged: _hold(drawing)
    Component.onCompleted: _hold(drawing)
    Component.onDestruction: _hold(false)

    NumberAnimation {
        id: pressAnim
        target: root
        property: "pressGlint"
        from: 0; to: 1
        duration: Theme.animMs(320)
        easing.type: Easing.OutCubic
        onFinished: root.pressGlint = 0
    }

    HoverHandler {
        id: hover
        enabled: root.drawing
        onPointChanged: if (hover.hovered) {
            const o = root._origin()
            Light.pointerAt(o.x + hover.point.position.x, o.y + hover.point.position.y)
        }
        onHoveredChanged: if (!hover.hovered) Light.pointerLeft()
    }
    PointHandler {
        enabled: root.drawing
        target: root.parent
        acceptedButtons: Qt.AllButtons
        onActiveChanged: if (active) root.triggerPress()
    }

    Shape {
        anchors.fill: parent
        visible: root.drawing
        preferredRendererType: Shape.CurveRenderer
        layer.enabled: root.drawing
        layer.smooth: true
        layer.effect: ShaderEffect {
            readonly property vector2d itemSize: Qt.vector2d(root.width, root.height)
            readonly property vector2d lightLocal: {
                const deps = [root.x, root.y, root.width, root.height, root.windowOrigin]
                const o = deps && root._origin()
                return Qt.vector2d(Light.lightPos.x - o.x, Light.lightPos.y - o.y)
            }
            readonly property color colorA: Qt.rgba(root.colorA.r, root.colorA.g, root.colorA.b, 1)
            readonly property color colorB: Qt.rgba(root.colorB.r, root.colorB.g, root.colorB.b, 1)
            readonly property color colorC: Qt.rgba(root.colorC.r, root.colorC.g, root.colorC.b, 1)
            readonly property real intensity: Math.max(0, Math.min(1, root.intensity))
            readonly property real baseLevel: Math.max(0, Math.min(1, root.baseLevel))
            readonly property real echo: Math.max(0, Math.min(1, root.echo))
            readonly property real pressGlint: root.pressGlint
            fragmentShader: Qt.resolvedUrl("shaders/prism-rim.frag.qsb")
        }

        ShapePath {
            fillColor: "transparent"
            strokeColor: Qt.rgba(1, 1, 1, 1)
            strokeWidth: root.rimWidth
            joinStyle: ShapePath.MiterJoin
            PathSvg { path: root.path }
        }
    }
}
```

### components/shaders/prism-rim.frag
```glsl
#version 440
// prism-rim.frag — 1–1.5px prismatic chrome rim (design/master-spec.md §2.2 + liquid-glass chromeedge upgrades).
// source: the rim stroke rendered as a mask (PrismRim.qml layer). Upgrades:
//   - OKLab 3-stop Matugen blend (colorA -> colorB -> colorC)
//   - Aspect-normalized rim tangent/normal so wide bars distribute highlights smoothly
//   - Far-side specular echo (~180 deg opposite hot spot)
//   - Optional one-shot pressGlint angular lap (0 or 1 = rest)
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 itemSize;     // px
    vec2 lightLocal;   // light in this item's px coords
    vec4 colorA;       // opaque sRGB: primary
    vec4 colorB;       // tertiary
    vec4 colorC;       // secondary
    float intensity;   // overall rim strength 0..1
    float baseLevel;   // rim alpha away from the light 0..1
    float echo;        // far-side specular bounce 0..1
    float pressGlint;  // 0..1 one-shot rim sweep; 0 or 1 = off
};
layout(binding = 1) uniform sampler2D source;

const float PI = 3.14159265;

vec3 srgbToLinear(vec3 c) { return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c)); }
vec3 linearToSrgb(vec3 c) {
    c = max(c, vec3(0.0));
    return mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(0.0031308, c));
}
vec3 linearToOklab(vec3 c) {
    float l = 0.4122214708 * c.r + 0.5363325363 * c.g + 0.0514459929 * c.b;
    float m = 0.2119034982 * c.r + 0.6806995451 * c.g + 0.1073969566 * c.b;
    float s = 0.0883024619 * c.r + 0.2817188376 * c.g + 0.6299787005 * c.b;
    l = pow(max(l, 0.0), 1.0 / 3.0); m = pow(max(m, 0.0), 1.0 / 3.0); s = pow(max(s, 0.0), 1.0 / 3.0);
    return vec3(0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
                1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
                0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s);
}
vec3 oklabToLinear(vec3 c) {
    float l = c.x + 0.3963377774 * c.y + 0.2158037573 * c.z;
    float m = c.x - 0.1055613458 * c.y - 0.0638541728 * c.z;
    float s = c.x - 0.0894841775 * c.y - 1.2914855480 * c.z;
    l = l * l * l; m = m * m * m; s = s * s * s;
    return vec3( 4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s,
                -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s,
                -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s);
}

void main() {
    float mask = texture(source, qt_TexCoord0).a;
    if (mask <= 0.001) { fragColor = vec4(0.0); return; }

    vec2 size = max(itemSize, vec2(1.0));
    vec2 half_ = size * 0.5;
    vec2 p = qt_TexCoord0 * size;
    vec2 q = (p - half_) / half_;
    vec2 g = sign(q) * pow(abs(q), vec2(5.0)) / half_;
    vec2 n = length(g) > 1e-6 ? normalize(g) : vec2(0.0, -1.0);
    // Aspect-normalized vector so long bars keep smooth directional continuity
    vec2 na = length(q) > 1e-5 ? normalize(q) : vec2(0.0, -1.0);
    vec2 nBlend = normalize(mix(n, na, 0.35));

    vec2 toLight = lightLocal - p;
    vec2 l = length(toLight) > 1e-3 ? normalize(toLight) : -nBlend;

    float facing = max(dot(nBlend, l), 0.0);
    float oppFacing = pow(max(dot(-nBlend, l), 0.0), 8.0) * clamp(echo, 0.0, 1.0);
    float t = clamp(0.5 + 0.5 * (nBlend.x * l.y - nBlend.y * l.x), 0.0, 1.0);

    vec3 a = linearToOklab(srgbToLinear(colorA.rgb));
    vec3 b = linearToOklab(srgbToLinear(colorB.rgb));
    vec3 c = linearToOklab(srgbToLinear(colorC.rgb));
    vec3 lab = t < 0.5 ? mix(a, b, t * 2.0) : mix(b, c, t * 2.0 - 1.0);

    float glintHit = 0.0;
    if (pressGlint > 0.0 && pressGlint < 1.0) {
        float ang = atan(q.x, -q.y);
        float lap = -PI * 0.25 + pressGlint * 2.0 * PI;
        float delta = abs(mod(ang - lap + PI, 2.0 * PI) - PI);
        glintHit = exp(-pow(delta / 0.38, 2.0)) * 0.85;
    }

    float spec = clamp(pow(facing, 6.0) + oppFacing * 0.35 + glintHit, 0.0, 1.0);
    lab = vec3(mix(lab.x, 0.97, spec * 0.55), lab.yz * (1.0 - spec * 0.45));
    vec3 rgb = clamp(linearToSrgb(oklabToLinear(lab)), 0.0, 1.0);

    float lobe = max(facing * facing, oppFacing * 0.45);
    float alpha = mask * clamp(intensity * mix(baseLevel, 1.0, lobe) + glintHit * 0.55, 0.0, 1.0) * qt_Opacity;
    fragColor = vec4(rgb * alpha, alpha);
}
```

### components/DropletBevel.qml
```qml
import QtQuick
import QtQuick.Shapes
import qs.services

// DropletBevel — optical-glass droplet-lens bevel (design/master-spec.md §2.3, Specular/Fresnel mode).
// Fills `path` (the container's outline, e.g. AdaptiveContainer.pathFor(0)) into a mask layer and
// shaders/droplet-bevel.frag shades an inner bevelWidth band lit by Light.lightPos; the interior stays flat.
// The mask clips the band to the real outline (notches, skew); radius / chamfer shape the lens profile.
// `glint` is a GlintPulse value (0 = at rest). Uniforms only change with the light, the glint or the theme,
// so a resting bevel adds no frames. Holds Light.users while drawing; `windowOrigin` as in PrismRim.
Item {
    id: root

    property string path: ""
    property point windowOrigin: Qt.point(0, 0)
    property bool active: visible
    property real radius: 0
    property real chamfer: 0
    property real bevelWidth: 6
    property real strength: 0.7
    property real glint: 0
    property color tint: Theme.text
    property color shade: Theme.base

    readonly property bool drawing: active && path !== "" && width > 0 && height > 0
    property bool _held: false

    Accessible.ignored: true

    function _origin() {
        const p = root.mapToItem(null, 0, 0)
        return Qt.point(root.windowOrigin.x + p.x, root.windowOrigin.y + p.y)
    }
    function _hold(on) {
        if (on && !_held) { Light.users++; _held = true }
        else if (!on && _held) { Light.users = Math.max(0, Light.users - 1); _held = false }
    }
    onDrawingChanged: _hold(drawing)
    Component.onCompleted: _hold(drawing)
    Component.onDestruction: _hold(false)

    Shape {
        anchors.fill: parent
        visible: root.drawing
        preferredRendererType: Shape.CurveRenderer
        layer.enabled: root.drawing
        layer.smooth: true
        layer.effect: ShaderEffect {
            readonly property vector2d itemSize: Qt.vector2d(root.width, root.height)
            readonly property vector2d lightLocal: {
                // dependencies: re-map when this item moves or resizes, not only when the light moves
                const deps = [root.x, root.y, root.width, root.height, root.windowOrigin]
                const o = deps && root._origin()
                return Qt.vector2d(Light.lightPos.x - o.x, Light.lightPos.y - o.y)
            }
            // the shader blends straight sRGB: always hand it opaque colours
            readonly property color tint: Qt.rgba(root.tint.r, root.tint.g, root.tint.b, 1)
            readonly property color shade: Qt.rgba(root.shade.r, root.shade.g, root.shade.b, 1)
            readonly property real radius: Math.max(0, root.radius)
            readonly property real chamfer: Math.max(0, root.chamfer)
            readonly property real bevelWidth: Math.max(1, root.bevelWidth)
            readonly property real strength: Math.max(0, Math.min(1, root.strength))
            readonly property real glint: root.glint
            fragmentShader: Qt.resolvedUrl("shaders/droplet-bevel.frag.qsb")
        }

        ShapePath {
            fillColor: Qt.rgba(1, 1, 1, 1)   // mask only: the shader reads alpha
            strokeColor: "transparent"
            PathSvg { path: root.path }
        }
    }
}
```

### components/shaders/droplet-bevel.frag
```glsl
#version 440
// droplet-bevel.frag — optical-glass droplet-lens bevel (design/master-spec.md §2.3 + liquid-glass caustic optics).
// No backdrop sampling: shades an inner bevelWidth band with dome normal, RGB prism-split entry highlight,
// opposite-edge exit caustic (warm core + cool inner fringe), subtle edge darkening, and one-shot diagonal glint.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 itemSize;     // px
    vec2 lightLocal;   // light in this item's px coords
    vec4 tint;         // opaque sRGB: highlight colour (Theme)
    vec4 shade;        // opaque sRGB: shadow colour (Theme.base)
    float radius;      // px, clamped to min(w, h) / 2
    float chamfer;     // px, clamped to 0.45 · min(w, h)
    float bevelWidth;  // px, inner band width (6–10)
    float strength;    // 0..1 overall
    float glint;       // 0..1 sweep position; 0 or 1 = no sweep
};
layout(binding = 1) uniform sampler2D source;

float sdShape(vec2 p, vec2 b, float r, float c) {
    vec2 q = abs(p) - b + vec2(r);
    float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
    if (c > 0.0) d = max(d, (abs(p.x) + abs(p.y) - (b.x + b.y - c)) * 0.70710678);
    return d;
}

float ringBand(float depth, float at, float width) {
    float z = (depth - at) / max(width, 0.2);
    return exp(-z * z);
}

void main() {
    float mask = texture(source, qt_TexCoord0).a;
    if (mask <= 0.001) { fragColor = vec4(0.0); return; }

    vec2 size = max(itemSize, vec2(1.0));
    vec2 b = size * 0.5;
    vec2 p = qt_TexCoord0 * size - b;
    float m = min(b.x, b.y);
    float r = clamp(radius, 0.0, m);
    float c = r > 0.0 ? 0.0 : clamp(chamfer, 0.0, 0.9 * m);
    float bw = clamp(bevelWidth, 1.0, max(1.0, m * 0.8));

    float d = sdShape(p, b, r, c);
    float inside = 1.0 - smoothstep(-0.5, 0.5, d);
    float depth = -d;
    float t = clamp(depth / bw, 0.0, 1.0);          // 0 at the edge -> 1 at the inner end of the band
    if (t >= 1.0 || inside <= 0.0) { fragColor = vec4(0.0); return; }

    vec2 ex = vec2(0.5, 0.0), ey = vec2(0.0, 0.5);
    vec2 g = vec2(sdShape(p + ex, b, r, c) - sdShape(p - ex, b, r, c),
                  sdShape(p + ey, b, r, c) - sdShape(p - ey, b, r, c));
    vec2 n2 = length(g) > 1e-5 ? normalize(g) : vec2(0.0, -1.0);

    float u = 1.0 - t;
    float slope = min(u / sqrt(max(1.0 - u * u, 0.0625)), 4.0);
    vec3 N = normalize(vec3(n2 * slope, 1.0));
    vec3 L = normalize(vec3(lightLocal - (p + b), max(m, 24.0) * 2.0));
    float ndl = dot(N, L) - L.z;

    float fres = u * u * u;
    float diag = (qt_TexCoord0.x + qt_TexCoord0.y) * 0.5;
    float sweep = (glint > 0.0 && glint < 1.0) ? exp(-pow((diag - (glint * 1.4 - 0.2)) * 9.0, 2.0)) : 0.0;

    float scale = clamp(bw / 6.0, 0.55, 1.35);
    // Entry prism-split along the lit meniscus (R outward, B inward)
    float litFace = clamp(max(ndl, 0.0) * 1.35, 0.0, 1.0);
    vec3 entrySplit = vec3(ringBand(depth, 1.0 * scale, 0.85 * scale),
                           ringBand(depth, 1.35 * scale, 0.85 * scale),
                           ringBand(depth, 1.75 * scale, 0.85 * scale)) * litFace * 0.22;
    // Far-side focused exit caustic: warm core + cool inner fringe
    float farFace = clamp(max(-ndl, 0.0) * 1.35, 0.0, 1.0);
    vec3 exitCaustic = (vec3(1.0, 0.84, 0.62) * ringBand(depth, 2.4 * scale, 1.25 * scale) * 0.24
                      + vec3(0.55, 0.72, 1.0) * ringBand(depth, 4.1 * scale, 1.45 * scale) * 0.14) * farFace;

    float hi = clamp((max(ndl, 0.0) * 1.55 + fres * 0.22 + sweep * 0.9) * u, 0.0, 1.0) * strength;
    vec3 hiRgb = clamp(tint.rgb * hi + (entrySplit + exitCaustic) * strength, vec3(0.0), vec3(1.0));
    float hiA = max(hi, max(hiRgb.r, max(hiRgb.g, hiRgb.b)));

    float lensDark = 0.08 * exp(-depth / max(3.0, 10.0 * scale)) * (1.0 - clamp(hiA, 0.0, 1.0));
    float lo = clamp(max(-ndl, 0.0) * 1.15 * u * 0.55 + lensDark, 0.0, 1.0) * strength;

    float k = mask * inside * qt_Opacity;
    vec4 hiC = vec4(hiRgb * hiA, hiA);
    vec4 loC = vec4(shade.rgb * lo, lo);
    fragColor = (hiC + (1.0 - hiC.a) * loC) * k;
}
```

### components/GlassRefraction.qml
```qml
import QtQuick
import Quickshell.Wayland
import qs.services

// GlassRefraction — SDF optical edge refraction (chameleon-vzd, adapted from liquid-glass Refraction.qml).
// Supports "wallpaper" (zero Wayland capture cost; crops WallpaperService.current) and "screen" (lazy ScreencopyView,
// rim-only sampling outside the surface to prevent frame feedback loops). Scales strength gently on bright wallpapers.
Item {
    id: root

    required property Item target
    required property var screen
    property string sourceMode: "wallpaper"    // "wallpaper" | "screen"
    property point windowOrigin: Qt.point(0, 0)
    property real radius: 8
    property real chamfer: 0
    property real strength: 0.72
    property var follow: null

    readonly property bool live: sourceMode === "screen"
    readonly property real lumaDamp: Math.max(0.28, 1.0 - Math.max(0, Theme.bgLuma - 0.45) * 0.9)
    readonly property real effStrength: Math.max(0, Math.min(1, strength)) * lumaDamp
    readonly property bool wanted: effStrength > 0.01 && target !== null && target.visible && target.opacity > 0.01 && visible
    readonly property size screenSize: Qt.size(screen ? screen.width : 1920, screen ? screen.height : 1080)
    readonly property string wallPath: !live && wanted && WallpaperService.current ? ("file://" + WallpaperService.current) : ""
    readonly property var captureItem: captureLoader.item

    Accessible.ignored: true

    Image {
        id: wall
        visible: false
        width: root.screenSize.width
        height: root.screenSize.height
        source: root.wallPath
        sourceSize: Qt.size(width, height)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: true
    }

    Loader {
        id: captureLoader
        active: root.live && root.wanted && root.screen !== null
        sourceComponent: Item {
            readonly property alias hasContent: cap.hasContent
            readonly property alias tex: capTex
            ScreencopyView {
                id: cap
                visible: false
                width: root.screenSize.width
                height: root.screenSize.height
                captureSource: root.screen
                live: root.wanted
            }
            ShaderEffectSource {
                id: capTex
                visible: false
                sourceItem: cap
                live: true
                hideSource: true
            }
        }
    }

    ShaderEffect {
        anchors.fill: parent
        visible: root.wanted && (root.live
            ? Boolean(root.captureItem && root.captureItem.hasContent)
            : wall.status === Image.Ready)
        fragmentShader: Qt.resolvedUrl("shaders/glass-refract.frag.qsb")
        readonly property variant src: root.live ? (root.captureItem ? root.captureItem.tex : wall) : wall
        readonly property vector2d itemSize: Qt.vector2d(Math.max(1, width), Math.max(1, height))
        readonly property vector2d itemPos: {
            void root.x; void root.y; void root.width; void root.height
            void root.target.x; void root.target.y; void root.target.width; void root.target.height
            void root.windowOrigin; void root.follow
            const p = root.mapToItem(null, 0, 0)
            return Qt.vector2d(root.windowOrigin.x + p.x, root.windowOrigin.y + p.y)
        }
        readonly property vector2d screenSize: Qt.vector2d(root.screenSize.width, root.screenSize.height)
        readonly property real radius: Math.max(0, root.radius)
        readonly property real chamfer: Math.max(0, root.chamfer)
        readonly property real rim: Math.min(16, Math.min(width, height) * 0.4)
        readonly property real strength: root.effStrength
        readonly property real rimOnly: root.live ? 1 : 0
    }
}
```

### components/shaders/glass-refract.frag
```glsl
#version 440
// glass-refract.frag — SDF optical refraction for Chameleon glass surfaces (chameleon-vzd).
// Adapted from liquid-glass refract.frag, adding 45-degree chamfer support alongside rounded radii:
//   - rimOnly = 0 ("wallpaper" mode): pulls backdrop pixels inward along the outer bevel band with
//     cubic strength curve, RGB chromatic split, and gentle interior magnification.
//   - rimOnly = 1 ("screen" live capture): samples strictly outside the shape (-d + 2 + bend * rim * 1.3)
//     so it never creates a feedback loop against its own last frame, leaving the interior to compositor blur.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 itemSize;     // host rect in px
    vec2 itemPos;      // top-left on screen in px
    vec2 screenSize;   // screen size in px (src spans the screen)
    float radius;      // corner radius px
    float chamfer;     // 45-deg chamfer px (used when radius == 0)
    float rim;         // edge bend band px
    float strength;    // 0..1
    float rimOnly;     // 0 = full wallpaper refraction, 1 = rim-only live screencopy
};
layout(binding = 1) uniform sampler2D src;

float sdShape(vec2 p, vec2 b, float r, float c) {
    vec2 q = abs(p) - b + vec2(r);
    float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
    if (c > 0.0) d = max(d, (abs(p.x) + abs(p.y) - (b.x + b.y - c)) * 0.70710678);
    return d;
}

void main() {
    vec2 size = max(itemSize, vec2(1.0));
    vec2 px = qt_TexCoord0 * size;
    vec2 half_ = size * 0.5;
    vec2 p = px - half_;
    float m = min(half_.x, half_.y);
    float r = clamp(radius, 0.0, m);
    float c = r > 0.0 ? 0.0 : clamp(chamfer, 0.0, 0.9 * m);
    float bw = clamp(rim, 1.0, max(1.0, m * 0.85));

    float d = sdShape(p, half_, r, c);
    if (d > 0.5 || (rimOnly > 0.5 && d < -bw)) { fragColor = vec4(0.0); return; }

    vec2 ex = vec2(0.75, 0.0), ey = vec2(0.0, 0.75);
    vec2 g = vec2(sdShape(p + ex, half_, r, c) - sdShape(p - ex, half_, r, c),
                  sdShape(p + ey, half_, r, c) - sdShape(p - ey, half_, r, c));
    vec2 n = length(g) > 1e-5 ? normalize(g) : vec2(0.0, -1.0);

    float t = clamp(1.0 + d / bw, 0.0, 1.0);
    float bend = t * t * t;

    vec2 at = rimOnly > 0.5
        ? px + n * (-d + 2.0 + bend * bw * 1.3)
        : half_ + p * (1.0 - 0.05 * strength) + n * bend * bw * 1.35 * strength;
    vec2 ca = n * bend * 2.8 * strength;
    vec2 uvBase = clamp((itemPos + at) / max(screenSize, vec2(1.0)), vec2(0.0), vec2(1.0));
    vec2 uvRed = clamp((itemPos + at + ca) / max(screenSize, vec2(1.0)), vec2(0.0), vec2(1.0));
    vec2 uvBlue = clamp((itemPos + at - ca) / max(screenSize, vec2(1.0)), vec2(0.0), vec2(1.0));

    vec3 col = vec3(texture(src, uvRed).r,
                    texture(src, uvBase).g,
                    texture(src, uvBlue).b);

    float base = rimOnly > 0.5 ? 0.0 : 0.14;
    float a = (base + (rimOnly > 0.5 ? 0.82 : 0.76) * bend) * clamp(strength, 0.0, 1.0) * clamp(0.5 - d, 0.0, 1.0);
    fragColor = vec4(col * a, a) * qt_Opacity;
}
```

### components/GlintPulse.qml
```qml
import QtQuick
import qs.services

// GlintPulse — one-shot prism glint driver (design/master-spec.md §2.4) for shaders/droplet-bevel.frag.
// value runs 0 -> 1 once per trigger() over durationMs (220–300, Theme.animMs, OutCubic) and rests at 0;
// the shader treats 0 and 1 as "no sweep". Only discrete events call trigger() (tile toggle, panel open,
// device connect, phase lock): nothing repeats and nothing runs at rest. Reduced motion or an inactive
// host (hidden surface) skips the sweep and stops one in flight. Holds no Light.users: the light feed
// belongs to the surface that draws the bevel.
QtObject {
    id: root

    property bool active: true
    property int durationMs: 260
    property real value: 0

    function trigger() {
        if (!root.active || Theme.reducedMotion) { root.reset(); return }
        sweep.restart()
    }

    function reset() {
        sweep.stop()
        root.value = 0
    }

    onActiveChanged: if (!root.active) root.reset()

    property Connections _motion: Connections {
        target: Theme
        function onReducedMotionChanged() { if (Theme.reducedMotion) root.reset() }
    }

    property NumberAnimation _sweep: NumberAnimation {
        id: sweep
        target: root
        property: "value"
        from: 0
        to: 1
        duration: Theme.animMs(Math.max(220, Math.min(300, root.durationMs)))
        easing.type: Easing.OutCubic
        onFinished: root.value = 0
    }
}
```

### components/DotVisualizer.qml
```qml
import QtQuick
import qs.services
import "vis/DotField.js" as Field

Canvas {
    id: view
    required property string outline
    property bool aperture: false
    property point outlineOffset: Qt.point(0, 0)
    property bool fromTop: false
    property real pointerX: -1
    property real pointerY: -1
    property bool pointerInside: false
    property real intensity: 0.65
    property real edgeInset: 2
    property real maxLift: 10
    property real skipX1: -1
    property real skipX2: -1
    property real skipFade: 24
    property real sideFade: 0
    property real cascadeStartY: 0
    property real cascadeH: 0
    property bool sandbox: false
    property var levels: []
    readonly property bool motion: visible && !Theme.reducedMotion
    readonly property real strength: Math.max(0, Math.min(1, intensity)) * (1 - 0.38 * Theme.bgLuma)
    readonly property var inks: {
        const colors = [Theme.prismPrimary, Theme.prismSecondary, Theme.prismTertiary]
        return Array.from({ length: 24 }, (_, i) => {
            const start = Math.floor(i / 8)
            const a = colors[start], b = colors[(start + 1) % colors.length]
            const t = (i % 8) / 8
            return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, 1)
        })
    }

    property real phase: 0
    property real cursorX: 0
    property real cursorY: 0
    property real cursorVx: 0
    property real cursorVy: 0
    property real lift: 0
    property real wakeX: 0
    property var samples: []
    property var cascadeSamples: []
    property var sandboxBounds: null
    property var sandboxPool: ({ list: [] })
    property bool sandboxMoving: false
    property bool dirty: true
    property var smoothed: []
    property bool audioMoving: false
    readonly property real pitch: 3

    function invalidate() { dirty = true; requestPaint() }
    onOutlineChanged: invalidate()
    onOutlineOffsetChanged: invalidate()
    onWidthChanged: invalidate()
    onHeightChanged: invalidate()
    onFromTopChanged: invalidate()
    onEdgeInsetChanged: invalidate()
    onInksChanged: requestPaint()
    onStrengthChanged: requestPaint()
    onMaxLiftChanged: requestPaint()
    onSkipX1Changed: requestPaint()
    onSkipX2Changed: requestPaint()
    onSkipFadeChanged: requestPaint()
    onSideFadeChanged: requestPaint()
    onCascadeStartYChanged: invalidate()
    onCascadeHChanged: invalidate()
    onSandboxChanged: invalidate()
    onMotionChanged: {
        if (!motion) {
            lift = 0; sandboxMoving = false
            smoothed = levels.slice()
        }
        requestPaint()
    }
    onLevelsChanged: {
        if (!visible) return
        if (motion) audioMoving = true
        else {
            audioMoving = false
            smoothed = levels.slice()
            requestPaint()
        }
    }

    Accessible.ignored: true
    FrameAnimation {
        running: view.motion && (view.audioMoving || view.pointerInside || view.lift > 0.005 || view.sandboxMoving)
        onTriggered: {
            const dt = Math.min(0.05, frameTime)
            view.phase = (view.phase + dt * 1.8) % (2 * Math.PI)
            const targetY = view.pointerY >= 0 ? view.pointerY : (view.fromTop ? 0 : view.height)
            if (view.pointerInside && view.lift <= 0.005) {
                view.cursorX = view.pointerX; view.cursorY = targetY; view.wakeX = view.cursorX; view.cursorVx = 0; view.cursorVy = 0
            } else if (view.pointerInside && dt > 0.001) {
                const nx = Field.approach(view.cursorX, view.pointerX, dt, 0.05)
                const ny = Field.approach(view.cursorY, targetY, dt, 0.05)
                view.cursorVx = (nx - view.cursorX) / dt; view.cursorVy = (ny - view.cursorY) / dt
                view.cursorX = nx; view.cursorY = ny
                view.wakeX = Field.approach(view.wakeX, view.cursorX, dt, 0.13)
            } else {
                view.cursorVx *= 0.85; view.cursorVy *= 0.85
            }
            view.lift = Field.approach(view.lift, view.pointerInside ? 1 : 0, dt, view.pointerInside ? 0.035 : 0.09)
            if (view.audioMoving) {
                let moving = false
                view.smoothed = view.levels.map((target, i) => {
                    const previous = view.smoothed[i] ?? 0
                    const value = Field.approach(previous, target, dt, target < previous ? 0.14 : 0.075)
                    if (Math.abs(value - target) < 0.01) return target
                    moving = true
                    return value
                })
                view.audioMoving = moving
            }
            if (view.sandbox && view.sandboxBounds) {
                view.sandboxMoving = Field.stepSandbox(view.sandboxPool, view.sandboxBounds, view.smoothed, {
                    fromTop: view.fromTop, cascade: view.cascadeH > 0, strength: view.strength, audioMoving: view.audioMoving,
                    phase: view.phase, cursorX: view.cursorX, cursorY: view.cursorY, cursorVx: view.cursorVx, cursorVy: view.cursorVy, lift: view.lift
                }, dt)
            } else view.sandboxMoving = false
            view.requestPaint()
        }
    }

    onPaint: {
        const ctx = getContext("2d")
        ctx.reset()
        ctx.clearRect(0, 0, width, height)
        if (!outline || width <= 0 || height <= 0) return
        if (dirty) {
            Field.trace(ctx, outline, outlineOffset.x, outlineOffset.y)
            samples = Field.edgeSamples(ctx, width, height, fromTop, aperture, pitch, edgeInset)
            cascadeSamples = cascadeH > 0 ? Field.sideSamples(ctx, width, height, cascadeStartY, cascadeH, pitch, edgeInset) : []
            if (sandbox) {
                sandboxBounds = Field.buildSandbox(ctx, width, height, samples, fromTop, cascadeStartY, pitch, edgeInset)
                sandboxPool = { list: [] }
                if (sandboxBounds) Field.stepSandbox(sandboxPool, sandboxBounds, smoothed, {
                    fromTop: fromTop, cascade: cascadeH > 0, strength: strength, audioMoving: audioMoving,
                    phase: phase, cursorX: cursorX, cursorY: cursorY, cursorVx: 0, cursorVy: 0, lift: lift
                }, 0.016)
            } else sandboxBounds = null
            dirty = false
        }

        ctx.save()
        Field.trace(ctx, outline, outlineOffset.x, outlineOffset.y)
        if (aperture) {
            ctx.fillRule = Qt.OddEvenFill
            ctx.rect(0, 0, width, height)
        }
        ctx.clip()
        const direction = fromTop ? 1 : -1
        const minX = samples.length > 0 ? samples[0].x : 0
        const maxX = samples.length > 0 ? samples[samples.length - 1].x : 0
        const baseFade = sandbox ? 0.34 : 1
        const effSideFade = sandbox ? 0 : sideFade
        const smooth = t => { const c = Math.max(0, Math.min(1, t)); return c * c * (3 - 2 * c) }
        for (const column of samples) {
            const { x, y, depth } = column
            if (skipX2 > skipX1 && x >= skipX1 && x <= skipX2) continue
            let edgeMask = 1
            if (skipX2 > skipX1 && skipFade > 0) {
                if (x < skipX1 && x > skipX1 - skipFade) edgeMask *= smooth((skipX1 - x) / skipFade)
                else if (x > skipX2 && x < skipX2 + skipFade) edgeMask *= smooth((x - skipX2) / skipFade)
            }
            if (effSideFade > 0 && maxX > minX) {
                if (x - minX < effSideFade) edgeMask *= smooth((x - minX) / effSideFade)
                if (maxX - x < effSideFade) edgeMask *= smooth((maxX - x) / effSideFade)
            }
            if (edgeMask <= 0.02) continue
            const amplitude = smoothed.length ? smoothed[Math.min(smoothed.length - 1, Math.floor(x / width * smoothed.length))] : 0
            const hotspot = lift * Field.bell(x - cursorX, 48)
            const plume = 18 * hotspot + 5 * lift * Field.bell(x - wakeX, 65)
            const extent = Math.min(depth, maxLift, (amplitude * 10 * strength + plume * Math.sqrt(strength)) * edgeMask)
            const colorBand = Math.floor((1 + Math.sin(x * 0.018 - phase)) * (inks.length - 1) / 2)
            ctx.fillStyle = inks[colorBand]
            for (let d = 0; d < extent + pitch * 0.55 && d < depth && d <= maxLift; d += pitch) {
                const alpha = Math.max(0, Math.min(1, (extent + 1 - d) / (extent + 1))) * Math.min(1, strength + 0.55 * hotspot) * edgeMask * baseFade
                ctx.globalAlpha = alpha
                ctx.fillRect(Math.round(x - 1), Math.round(y + d * direction - 1), 2, 2)
            }
        }
        if (cascadeSamples.length > 0 && smoothed.length > 0) {
            const lowAvg = smoothed.slice(0, Math.min(6, smoothed.length)).reduce((a, b) => a + b, 0) / Math.min(6, smoothed.length)
            for (const s of cascadeSamples) {
                const bin = s.side < 0 ? smoothed[0] : smoothed[Math.min(smoothed.length - 1, 2)]
                const amp = 0.55 * bin + 0.45 * lowAvg
                const env = smooth(1 - s.frac) * baseFade
                const flow = motion ? (0.62 + 0.38 * Math.sin(s.y * 0.09 - phase * 2.8)) : 1
                const flareCap = s.frac < 0.2 ? 12 : 6
                const hotspot = lift * Field.bell(s.x - cursorX, 72) * (1 - s.frac * 0.4)
                const extent = Math.min(s.depth, flareCap, (amp * 11 * strength * flow + 14 * hotspot * Math.sqrt(strength)) * smooth(1 - s.frac))
                if (extent <= 0.1) continue
                const colorBand = Math.floor((1 + Math.sin((s.x + s.y * 0.6) * 0.018 - phase)) * (inks.length - 1) / 2)
                ctx.fillStyle = inks[colorBand]
                const dir = -s.side
                for (let d = 0; d < extent + pitch * 0.5 && d < s.depth && d <= flareCap; d += pitch) {
                    const alpha = Math.max(0, Math.min(1, (extent + 1 - d) / (extent + 1))) * Math.min(1, strength + 0.55 * hotspot) * env
                    ctx.globalAlpha = alpha
                    ctx.fillRect(Math.round(s.x + d * dir - 1), Math.round(s.y - 1), 2, 2)
                }
            }
        }
        if (sandbox && sandboxPool.list.length > 0) {
            const list = sandboxPool.list
            for (let i = 0; i < list.length; i++) {
                const p = list[i], speed = Math.hypot(p.vx, p.vy)
                const band = Math.max(0, Math.min(inks.length - 1, Math.floor((p.band + phase * 3 + speed * 0.03) % inks.length)))
                ctx.fillStyle = inks[band]
                ctx.globalAlpha = Math.max(0.22, Math.min(1, (0.45 + 0.55 * strength) * (0.65 + Math.min(0.45, speed * 0.003))))
                ctx.fillRect(Math.round(p.x - 1), Math.round(p.y - 1), 2, 2)
            }
        }
        ctx.restore()
    }
}
```

### components/vis/DotField.js
```js
.pragma library

// Replay the absolute path emitted by Geometry.js / BarPopoutMath.js / HerdrGeom.js.
function trace(ctx, path, dx, dy) {
    ctx.beginPath()
    const commands = path.match(/[MLQCAHVZ][^MLQCAHVZ]*/g) || []
    let cx = 0, cy = 0, mx = 0, my = 0
    for (const command of commands) {
        const op = command[0]
        if (op === "Z") { ctx.closePath(); cx = mx; cy = my; continue }
        const points = command.slice(1).trim().split(/[\s,]+/).filter(Boolean).map(Number)
        if (op === "M") { cx = points[0]; cy = points[1]; mx = cx; my = cy; ctx.moveTo(cx + dx, cy + dy) }
        else if (op === "L") { cx = points[0]; cy = points[1]; ctx.lineTo(cx + dx, cy + dy) }
        else if (op === "H") { cx = points[0]; ctx.lineTo(cx + dx, cy + dy) }
        else if (op === "V") { cy = points[0]; ctx.lineTo(cx + dx, cy + dy) }
        else if (op === "Q") { cx = points[2]; cy = points[3]; ctx.quadraticCurveTo(points[0] + dx, points[1] + dy, cx + dx, cy + dy) }
        else if (op === "C") { cx = points[4]; cy = points[5]; ctx.bezierCurveTo(points[0] + dx, points[1] + dy, points[2] + dx, points[3] + dy, cx + dx, cy + dy) }
        else if (op === "A" && points.length >= 7) {
            const r = Math.max(points[0], points[1]), large = points[3] ? 1 : 0, sweep = points[4] ? 1 : 0
            const nx = points[5], ny = points[6]
            const hx = (nx - cx) / 2, hy = (ny - cy) / 2, d2 = hx * hx + hy * hy
            if (r > 0 && d2 > 0) {
                const sc = Math.sqrt(Math.max(0, (r * r) / d2 - 1)) * (large === sweep ? -1 : 1)
                const ax = (cx + nx) / 2 - sc * hy, ay = (cy + ny) / 2 + sc * hx
                ctx.arc(ax + dx, ay + dy, Math.hypot(cx - ax, cy - ay), Math.atan2(cy - ay, cx - ax), Math.atan2(ny - ay, nx - ax), sweep === 0)
            } else {
                ctx.lineTo(nx + dx, ny + dy)
            }
            cx = nx; cy = ny
        }
    }
}

function edgeSamples(ctx, width, height, fromTop, inverse, pitch, inset) {
    const samples = []
    const direction = fromTop ? 1 : -1
    const start = fromTop ? 0 : Math.floor(height) - 1
    for (let x = pitch / 2; x < width; x += pitch) {
        let y = start
        while (y >= 0 && y < height && ctx.isPointInPath(x, y) === inverse) y += direction
        const first = y
        while (y >= 0 && y < height && ctx.isPointInPath(x, y) !== inverse) y += direction
        const span = (y - first) * direction - 2 * inset
        if (span > 0) samples.push({ x: x, y: first + inset * direction, depth: span })
    }
    return samples
}

function sideSamples(ctx, width, height, topY, cascadeH, pitch, inset) {
    const samples = []
    if (!(cascadeH > 0)) return samples
    const y0 = Math.max(pitch / 2, topY)
    const y1 = Math.min(height - pitch / 2, topY + cascadeH)
    const maxW = Math.floor(width)
    for (let y = y0; y <= y1; y += pitch) {
        const frac = Math.max(0, Math.min(1, (y - topY) / cascadeH))
        let lx = 0
        while (lx < maxW && !ctx.isPointInPath(lx, y)) lx++
        if (lx < maxW) {
            let lx2 = lx
            while (lx2 < maxW && lx2 - lx < 22 && ctx.isPointInPath(lx2, y)) lx2++
            const lSpan = lx2 - lx - inset * 2
            if (lSpan > 0) samples.push({ side: -1, x: lx + inset, y: y, depth: lSpan, frac: frac })
        }
        let rx = maxW - 1
        while (rx >= 0 && !ctx.isPointInPath(rx, y)) rx--
        if (rx >= 0) {
            let rx2 = rx
            while (rx2 >= 0 && rx - rx2 < 22 && ctx.isPointInPath(rx2, y)) rx2--
            const rSpan = rx - rx2 - inset * 2
            if (rSpan > 0) samples.push({ side: 1, x: rx - inset, y: y, depth: rSpan, frac: frac })
        }
    }
    return samples
}

function approach(value, target, dt, delay) {
    return target + (value - target) * Math.exp(-dt / delay)
}

function bell(distance, radius) {
    const t = distance / radius
    return Math.exp(-t * t)
}

function clamp(v, lo, hi) { return v < lo ? lo : (v > hi ? hi : v) }

function rand(seed) {
    const x = Math.sin(seed * 127.1 + 311.7) * 43758.5453123
    return x - Math.floor(x)
}

function wallPos(bounds, y, side) {
    const row = Math.max(0, Math.min(bounds.nRows - 1, Math.round((y - bounds.yStart) / bounds.dy)))
    return side < 0 ? bounds.leftWall[row] : bounds.rightWall[row]
}

function buildSandbox(ctx, width, height, samples, fromTop, topY, pitch, inset) {
    if (!samples || samples.length < 3 || width <= 0 || height <= 0) return null
    const minX = samples[0].x, maxX = samples[samples.length - 1].x
    const nCols = Math.max(4, Math.floor((maxX - minX) / pitch) + 1)
    const floorY = new Float32Array(nCols), ceilY = new Float32Array(nCols), hasCol = new Uint8Array(nCols)
    for (let i = 0; i < samples.length; i++) {
        const s = samples[i], idx = Math.max(0, Math.min(nCols - 1, Math.round((s.x - minX) / pitch)))
        floorY[idx] = s.y; ceilY[idx] = fromTop ? s.y + s.depth : s.y - s.depth; hasCol[idx] = 1
    }
    for (let i = 1; i < nCols - 1; i++) {
        if (!hasCol[i] && hasCol[i - 1] && hasCol[i + 1]) {
            floorY[i] = 0.5 * (floorY[i - 1] + floorY[i + 1]); ceilY[i] = 0.5 * (ceilY[i - 1] + ceilY[i + 1]); hasCol[i] = 1
        }
    }
    const slope = new Float32Array(nCols)
    for (let i = 1; i < nCols - 1; i++) {
        if (hasCol[i - 1] && hasCol[i + 1]) slope[i] = clamp((floorY[i + 1] - floorY[i - 1]) / (2 * pitch), -3, 3)
    }
    const yStart = clamp(fromTop ? inset + 2 : Math.max(2, topY), 2, Math.max(2, height - 4))
    const yEnd = clamp(fromTop ? Math.min(height - 2, topY > 0 ? topY : height - inset) : height - inset - 2, yStart + 4, height - 2)
    const dy = 3, nRows = Math.max(2, Math.floor((yEnd - yStart) / dy) + 1), maxW = Math.floor(width)
    const leftWall = new Float32Array(nRows), rightWall = new Float32Array(nRows)
    let prevL = Math.max(0, Math.floor(minX - inset)), prevR = Math.min(maxW - 1, Math.ceil(maxX + inset))
    for (let r = 0; r < nRows; r++) {
        const y = yStart + r * dy
        let lx = clamp(prevL - 22, 0, maxW - 1)
        while (lx < maxW && !ctx.isPointInPath(lx, y)) lx++
        if (lx >= maxW) { lx = 0; while (lx < maxW && !ctx.isPointInPath(lx, y)) lx++ }
        prevL = lx; leftWall[r] = lx < maxW ? lx + inset : minX
        let rx = clamp(prevR + 22, 0, maxW - 1)
        while (rx >= 0 && !ctx.isPointInPath(rx, y)) rx--
        if (rx < 0) { rx = maxW - 1; while (rx >= 0 && !ctx.isPointInPath(rx, y)) rx-- }
        prevR = rx; rightWall[r] = rx >= 0 ? rx - inset : maxX
    }
    return {
        width: width, height: height, pitch: pitch, minX: minX, maxX: maxX, nCols: nCols,
        floorY: floorY, ceilY: ceilY, hasCol: hasCol, slope: slope,
        yStart: yStart, yEnd: yEnd, dy: dy, nRows: nRows, leftWall: leftWall, rightWall: rightWall,
        pile: new Int16Array(nCols)
    }
}

function spawnParticle(p, bounds, cfg, i, initial) {
    const dir = cfg.fromTop ? -1 : 1, cascade = Boolean(cfg.cascade)
    const s1 = rand(i + cfg.phase * 7.3 + 0.17), s2 = rand(i * 1.37 + cfg.phase * 3.1 + 0.53)
    const isDrop = cascade && (i % 2 === 0)
    p.seed = i * 0.6180339887 + s1
    p.band = i % 24
    p.maxLife = 2.4 + s2 * 2.4
    p.age = initial ? s1 * p.maxLife : 0
    if (isDrop) {
        const side = (Math.floor(i / 2) % 2 === 0) ? -1 : 1, row = initial ? Math.floor(s1 * (bounds.nRows - 1)) : (dir > 0 ? 0 : bounds.nRows - 1)
        const wy = bounds.yStart + row * bounds.dy, wx = side < 0 ? bounds.leftWall[row] : bounds.rightWall[row]
        p.mode = 0; p.side = side
        p.x = wx - side * (1 + s2 * 10)
        p.y = wy + (initial ? 0 : dir * s1 * 5)
        p.vx = -side * (16 + s2 * 38); p.vy = dir * (initial ? 35 + s1 * 65 : 28 + s1 * 55)
    } else {
        const t = (i + 0.5) / cfg.count, col = clamp(Math.round(t * (bounds.nCols - 1)), 0, bounds.nCols - 1)
        p.mode = 1; p.side = t < 0.5 ? -1 : 1
        p.x = bounds.minX + col * bounds.pitch + (s1 - 0.5) * 3
        p.y = bounds.floorY[col] - dir * (1 + s2 * 4)
        p.vx = (s1 - 0.5) * 44; p.vy = -dir * s2 * 18
    }
}

function stepSandbox(pool, bounds, smoothed, cfg, dt) {
    if (!bounds || dt <= 0) return false
    const N = Math.max(110, Math.min(220, Math.round(bounds.width * 0.24 + (bounds.yEnd - bounds.yStart) * 0.14)))
    cfg.count = N
    if (!pool.list || pool.list.length !== N) {
        pool.list = new Array(N)
        for (let i = 0; i < N; i++) { pool.list[i] = {}; spawnParticle(pool.list[i], bounds, cfg, i, true) }
    }
    const dir = cfg.fromTop ? -1 : 1, g = 460 * dir, strength = cfg.strength, pile = bounds.pile
    pile.fill(0)
    for (let i = 0; i < N; i++) {
        const p = pool.list[i]
        if (p.mode === 1) {
            const c = clamp(Math.round((p.x - bounds.minX) / bounds.pitch), 0, bounds.nCols - 1)
            if (Math.abs(p.y - bounds.floorY[c]) < 7) pile[c]++
        }
    }
    const lenS = smoothed.length
    let lowAvg = 0
    if (lenS > 0) {
        const k = Math.min(6, lenS)
        for (let i = 0; i < k; i++) lowAvg += smoothed[i]
        lowAvg /= k
    }
    const activeAudio = lowAvg > 0.015 || cfg.audioMoving
    let energy = 0
    for (let i = 0; i < N; i++) {
        const p = pool.list[i]
        p.age += dt
        p.vy += g * dt
        if (p.mode === 0) {
            const wX = wallPos(bounds, p.y, p.side), inward = -p.side
            const lane = 1.5 + 5.5 * rand(p.seed + Math.floor(cfg.phase * 2) * 0.03)
            p.vx += (wX + inward * lane - p.x) * 8.5 * dt + Math.sin(cfg.phase * 4.2 + p.seed * 11) * 22 * dt
            p.vx *= Math.exp(-2.4 * dt)
            p.vy = clamp(p.vy, -240, 240)
            p.x += p.vx * dt; p.y += p.vy * dt
            if ((p.x - wX) * inward < 0) { p.x = wX; p.vx = Math.abs(p.vx) * 0.45 * inward + inward * 14 }
            const col = clamp(Math.round((p.x - bounds.minX) / bounds.pitch), 0, bounds.nCols - 1)
            const fy = bounds.floorY[col]
            if ((fy - p.y) * dir <= 14) {
                p.mode = 1
                p.vx += inward * (55 + Math.abs(p.vy) * 0.65)
            }
        } else {
            const col = clamp(Math.round((p.x - bounds.minX) / bounds.pitch), 0, bounds.nCols - 1)
            const amp = lenS > 0 ? smoothed[Math.min(lenS - 1, Math.floor(clamp(p.x / bounds.width, 0, 0.999) * lenS))] : 0
            p.vx += Math.sin(p.x * 0.022 - cfg.phase * 2.6 + p.seed) * (32 + 95 * lowAvg) * strength * dt
            const lPile = col > 0 ? pile[col - 1] : pile[col], rPile = col < bounds.nCols - 1 ? pile[col + 1] : pile[col]
            if (pile[col] > 1) p.vx += (lPile - rPile) * 16 * dt
            p.x += p.vx * dt; p.y += p.vy * dt
            const c2 = clamp(Math.round((p.x - bounds.minX) / bounds.pitch), 0, bounds.nCols - 1)
            const fy = bounds.floorY[c2], cy = bounds.ceilY[c2], sl = bounds.slope[c2]
            const effFloor = fy - dir * Math.min(7, pile[c2] * 1.15)
            if ((p.y - effFloor) * dir >= 0) {
                p.y = effFloor
                if (Math.abs(sl) > 0.14) p.vx += sl * Math.max(40, Math.abs(p.vy)) * 0.85 * dir
                if (p.vy * dir > 42) p.vy = -p.vy * (0.34 + 0.16 * amp)
                else p.vy = 0
                p.vx *= Math.exp(-1.55 * dt)
                if (amp * strength > 0.07) {
                    const kickMask = Math.sin(cfg.phase * 15 + p.seed * 29 + c2 * 0.7)
                    if (kickMask > 0.28 - amp * 0.85) {
                        const kick = (42 + 160 * amp * strength) * (0.4 + 0.6 * rand(p.seed + cfg.phase))
                        p.vy = -dir * kick
                        p.vx += Math.cos(p.seed * 19 + cfg.phase * 6) * (35 + 65 * amp)
                    }
                }
            } else {
                p.vx *= Math.exp(-0.55 * dt)
            }
            const capY = fy - dir * Math.min(16 + Math.round(cfg.lift * 8), Math.max(9, Math.abs(fy - cy) * 0.42))
            if ((capY - p.y) * dir > 0) { p.y = capY; if (p.vy * dir < 0) p.vy *= -0.25 }
            if (p.x <= bounds.minX + 1) { p.x = bounds.minX + 1; p.vx = Math.abs(p.vx) * 0.65 + 18 }
            else if (p.x >= bounds.maxX - 1) { p.x = bounds.maxX - 1; p.vx = -Math.abs(p.vx) * 0.65 - 18 }
            if (p.age >= p.maxLife && cfg.cascade && (i % 2 === 0) && (activeAudio || cfg.lift > 0.05) && Math.abs(p.vy) < 45) {
                spawnParticle(p, bounds, cfg, i, false)
            }
        }
        if (cfg.lift > 0.02) {
            const dx = p.x - cfg.cursorX, dy = p.y - cfg.cursorY, d = Math.hypot(dx, dy)
            if (d < 68) {
                const push = cfg.lift * bell(d, 44), nx = d > 1 ? dx / d : (rand(p.seed) - 0.5) * 2
                p.vx += (nx * 290 * push + cfg.cursorVx * 0.35 * push) * dt
                p.vy += (-dir * (190 + 130 * cfg.lift) * push + cfg.cursorVy * 0.2 * push) * dt
            }
        }
        energy += Math.abs(p.vx) + Math.abs(p.vy)
    }
    return activeAudio || cfg.lift > 0.02 || (energy / N) > 8
}
```

### modules/bar/BarDotVisualizer.qml (bar host: pointer, popout mask, bezel mode)
```qml
import QtQuick
import qs.services
import qs.components

DotVisualizer {
    id: effect
    required property var bar
    required property var chassis
    property bool onBezel: false
    readonly property var settings: bar.dotSettings
    // Hosts on the plate span the bar window vertically so the strip can reach a live tab or notch tip.
    property real sceneX: chassis.x
    property real sceneY: chassis.y
    height: onBezel ? bar.height : chassis.height
    y: onBezel ? -sceneY : 0
    width: chassis.width
    aperture: onBezel
    outline: onBezel ? (contour.item?.cut(0) ?? "") : chassis.pathFor(0)
    outlineOffset: onBezel ? Qt.point(-sceneX, -bar.screenOriginY) : Qt.point(0, 0)
    fromTop: bar.isBottom !== (settings.dotFlip === true)
    pointerX: bar.dotPointer.x - sceneX
    pointerInside: pointerX >= 0 && pointerX < width && bar.dotPointer.y >= sceneY + y && bar.dotPointer.y < sceneY + y + height
    intensity: settings.dotIntensity ?? 0.65
    levels: AudioService.spectrum
    edgeInset: onBezel ? 2 : Math.max(2, 1 + (chassis.borderMode === "double-bevel" ? chassis.bevelInset : chassis.borderSize))
    maxLift: Math.min(18, Math.max(5, bar.barH * 0.6))
    readonly property bool popoutMask: Boolean(bar.popouts && bar.popouts.reveal > 0.85 && bar.popouts.hostCoversPanel && settings.dotFlip !== true)
    readonly property bool bentoMask: Boolean(bar.bentoView !== "" && bar.bentoPanel && bar.bentoPanel.openT > 0.85 && settings.dotFlip !== true)
    skipX1: popoutMask ? (bar.popouts.mouthX1 + 10 - sceneX) : bentoMask ? (bar.bentoPanel.mouthX1 + 10 - sceneX) : -1
    skipX2: popoutMask ? (bar.popouts.mouthX2 - 10 - sceneX) : bentoMask ? (bar.bentoPanel.mouthX2 - 10 - sceneX) : -1
    skipFade: 14

    Loader {
        id: contour
        active: effect.onBezel && !!effect.bar.screen
        sourceComponent: BezelContour {
            width: effect.bar.screen?.width ?? 0
            height: effect.bar.screen?.height ?? 0
            outputName: effect.bar.outputName
        }
    }
}
```

### Bar-window wiring (excerpt, modules/DynamicBar.qml)
```qml
readonly property var dotSettings: ShellState.geometry.dotVisualizer?.[barId] || ({})
// dotListening: visible && activeBar && !isRuler && shape !== "frameless" && !Ui.editMode && !AudioService.muted
//               && dotSettings.dotEnabled === true && (dotSettings.dotIntensity ?? 0.65) > 0
readonly property bool dotEnabled: dotListening && dotPlaying          // dotPlaying: an MPRIS player is playing
readonly property point dotPointer: dotHover.hovered ? dotHover.point.position : Qt.point(-1, -1)
HoverHandler { id: dotHover; enabled: win.dotEnabled && win.dotSettings.dotPointer !== false }

readonly property bool prismRimOn: ShellState.barValue(barId, "prismRim") === true && !isRuler && shape !== "frameless" && !bezelMerged
GlintPulse { id: barGlint; active: win.visible && win.prismRimOn }
onPrismRimOnChanged: if (prismRimOn) barGlint.trigger()              // glass phase lock

AdaptiveContainer {            // the bar chassis
    surfaceEffect: win.dotEnabled && visible ? singleDots : null
    Component { id: singleDots; BarDotVisualizer { bar: win; chassis: singleBox; onBezel: win.bezelMerged } }
    prismRim: win.prismRimOn
    prismBevel: win.prismRimOn
    glassRefract: win.prismRimOn && singleBox.fillMode === "glass"
}
```

### Layer stack inside the container (excerpt, components/AdaptiveContainer.qml)
```qml
    default property alias content: bodyItem.data

    readonly property var shapeOpts: ({
        radius: effRadius, chamfer: effChamfer, chamferAngle: chamferAngle,
        skewAngle: effSkew, corners: corners, notches: notches,
        edge: edge, invertNotches: invertNotches, stepped: borderMode === "stepped"
    })
    function pathFor(inset) { return G.path(bodyWidth, bodyHeight, Object.assign({ inset: inset }, shapeOpts)) }

    Loader {
        x: root.leftDepth; y: root.topDepth; width: root.bodyWidth; height: root.bodyHeight
        active: root.glassRefract && root.bodyWidth > 0 && root.bodyHeight > 0 && root.refractScreen !== null
        sourceComponent: GlassRefraction {
            target: root; screen: root.refractScreen; sourceMode: root.refractSource
            windowOrigin: root.prismWindowOrigin; radius: root.effRadius; chamfer: root.effChamfer; strength: root.refractStrength
        }
    }
    // the drawn surface, with an optional opening cut out of it for a popout's mouth (top-edge bars). cut (container
    // coordinates): { x1, x2, fillTop, edgeTop, ix1, ix2, lineTop }: no fill across [x1, x2] below fillTop, no lines
    // across [ix1, ix2] below lineTop (the double-bevel inner line) or across [x1, x2] below edgeTop (the edge line)
    property var cut: null
    function cutRegions(bands) {
        const P = 24, W = width, H = height
        if (!bands.length) return [{ x: -P, y: -P, w: W + 2 * P, h: H + 2 * P }]
        const out = [{ x: -P, y: -P, w: W + 2 * P, h: Math.max(0, bands[0].y + P) }]
        for (let i = 0; i < bands.length; i++) {
            const y0 = bands[i].y, y1 = i + 1 < bands.length ? bands[i + 1].y : H + P
            out.push({ x: -P, y: y0, w: Math.max(0, bands[i].x1 + P), h: Math.max(0, y1 - y0) })
            out.push({ x: bands[i].x2, y: y0, w: Math.max(0, W + P - bands[i].x2), h: Math.max(0, y1 - y0) })
        }
        return out
    }
    readonly property var fillRegions: cutRegions(cut ? [{ y: cut.fillTop, x1: cut.x1, x2: cut.x2 }] : [])
    readonly property var lineRegions: cutRegions(cut ? [{ y: cut.lineTop, x1: cut.ix1, x2: cut.ix2 }, { y: cut.edgeTop, x1: cut.x1, x2: cut.x2 }] : [])
    property alias fillGrad: grad
    property alias sheenGrad: sheen
    Repeater {
        model: root.fillRegions
        Item {
            required property var modelData
            x: modelData.x; y: modelData.y; width: modelData.w; height: modelData.h; clip: root.cut !== null
            ChassisShape { box: root; part: "fill"; x: -parent.x; y: -parent.y; width: root.width; height: root.height }
        }
    }
    Repeater {
        model: root.lineRegions
        Item {
            required property var modelData
            x: modelData.x; y: modelData.y; width: modelData.w; height: modelData.h; clip: root.cut !== null
            ChassisShape { box: root; part: "line"; x: -parent.x; y: -parent.y; width: root.width; height: root.height }
        }
    }

    Loader {
        anchors.fill: parent
        active: root.prismBevel && root.width > 0 && root.bodyHeight > 0
        sourceComponent: DropletBevel {
            windowOrigin: root.prismWindowOrigin
            path: root.pathFor(0)
            radius: root.effRadius
            chamfer: root.effChamfer
            bevelWidth: Math.min(8, Math.max(4, root.bodyHeight * 0.22))
            glint: root.prismGlint
        }
    }

    // Stepped: a solid accent line along the recessed top bay (hazard stripes stay reserved for faults)
    Rectangle {
        visible: root.borderMode === "stepped" && root.width >= 90 && root.bodyHeight >= 24 && root.topDepth <= 0   // FR-11: not in a notch mouth
        x: Math.round((root.width - width) * 0.5)
        y: root.topDepth + 1
        width: Math.min(root.width * 0.36, Math.max(28, root.width * 0.24))
        height: 2
        color: root.lineColor
    }

    LinearGradient {
        id: grad
        x1: 0; y1: root.topDepth; x2: 0; y2: root.topDepth + root.bodyHeight
        GradientStop { position: 0; color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, root.panelOpacity) }
        GradientStop { position: 1; color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, root.panelOpacity) }
    }
    LinearGradient {
        id: sheen
        x1: 0; y1: root.topDepth; x2: 0; y2: root.topDepth + Math.min(root.bodyHeight, 60)
        GradientStop { position: 0; color: Theme.glassSheenPeak }
        GradientStop { position: 0.08; color: Theme.glassSheenTop }
        GradientStop { position: 0.48; color: Theme.glassSheenMid }
        GradientStop { position: 1; color: Theme.glassSheenEdge }
    }

    Loader { sourceComponent: root.surfaceEffect }

    Item {
        id: bodyItem
        z: 1   // content above anything laid on the surface at z < 1 (the bar popout seam sits at 0.5)
        x: root.leftDepth; y: root.topDepth
        width: root.bodyWidth; height: root.bodyHeight
    }

    Loader {
        anchors.fill: parent
        z: 2
        active: root.prismRim && root.width > 0 && root.bodyHeight > 0
        sourceComponent: PrismRim {
            id: rim
            windowOrigin: root.prismWindowOrigin
            path: root.pathFor(rim.rimWidth / 2)
        }
    }

    Behavior on radius { NumberAnimation { duration: Theme.animMs(120); easing.type: Easing.OutCubic } }
    Behavior on chamfer { NumberAnimation { duration: Theme.animMs(120); easing.type: Easing.OutCubic } }
    Behavior on chamferAngle { NumberAnimation { duration: Theme.animMs(120); easing.type: Easing.OutCubic } }
}
```

### Audio feed (excerpt, services/AudioService.qml)
```qml
    function toggleNodeMute(node) {
        if (!node || !node.audio) return
        node.audio.muted = !node.audio.muted
    }

    function _clearSpectrum() {
        if (root.spectrum && root.spectrum.length === root.spectrumBins
                && !root.spectrum.some(v => v !== 0)) return
        root.spectrum = new Array(root.spectrumBins).fill(0)
    }

    // Track all PipeWire nodes (default sink + all sinks + all streams) so audio properties bind live
    PwObjectTracker {
        objects: {
            const list = root._allNodes ? root._allNodes.slice() : []
            if (Pipewire.defaultAudioSink && list.indexOf(Pipewire.defaultAudioSink) < 0) {
                list.push(Pipewire.defaultAudioSink)
            }
            if (root.source && !list.includes(root.source)) list.push(root.source)
            return list
        }
    }

    onSpectrumActiveChanged: {
        cavaRetries = 0; cavaRetry.stop()
        cavaProc.running = spectrumActive
        if (!spectrumActive) root._clearSpectrum()
    }

    // raw ASCII cava stream (spectrumBins bars); runs while spectrumUsers > 0
    // 32 bins (2026-11-27, was 16): enough for the visualiser styles (components/SpectrumVis) to read smoothly
    Process {
        id: cavaProc
        running: false                       // driven by onSpectrumActiveChanged + cavaRetry (no binding to break)
        command: [Quickshell.shellDir + "/tools/pdeath-exec.sh", "cava", "-p", Quickshell.shellDir + "/tools/cava-raw.conf"]   // keep bars = spectrumBins
        stdout: SplitParser {
            onRead: (line) => {
                if (!root.spectrumActive || !cavaProc.running) return
                const raw = line.trim()
                if (!raw) return
                root.cavaRetries = 0
                const parts = raw.split(";")
                const bins = new Array(root.spectrumBins)
                for (let i = 0; i < root.spectrumBins; i++) {
                    const n = i < parts.length ? Number(parts[i]) : 0
                    bins[i] = isNaN(n) ? 0 : Math.max(0, Math.min(1, n / 100.0))
                }
                root.spectrum = bins
            }
        }
        // crash or missing binary while wanted → clear stale frames + backoff retry (3s, 6s, 12s…, cap 5); intentional stops clear spectrumActive first
        onRunningChanged: {
            if (running) return
            root._clearSpectrum()
            if (root.spectrumActive && root.cavaRetries < 5) cavaRetry.start()
        }
    }

    Timer {
        id: cavaRetry
        interval: 3000 * Math.pow(2, root.cavaRetries)
        onTriggered: { root.cavaRetries++; if (root.spectrumActive && !cavaProc.running) cavaProc.running = true }
    }
    Component.onCompleted: cavaProc.running = spectrumActive
```

### tools/cava-raw.conf
```ini
# Chameleon · raw cava stream for services/AudioService.qml (bars must match AudioService.spectrumBins)
[general]
bars = 32
framerate = 30
autosens = 1

[output]
method = raw
raw_target = /dev/stdout
data_format = ascii
ascii_max_range = 100
bar_delimiter = 59
```

### tools/build-shaders.sh
```bash
#!/usr/bin/env bash
# build-shaders.sh — compile components/shaders/*.frag|*.vert to .qsb with Qt's qsb (not on PATH on Arch).
#   tools/build-shaders.sh           rebuild every shader next to its source
#   tools/build-shaders.sh --check   rebuild into a temp dir and fail (exit 2) if a committed .qsb is stale
# Exit: 0 ok, 2 stale (--check), 3 qsb missing (package qt6-shadertools), other = compile failure.
set -euo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
dir="$here/components/shaders"
qsb="${QSB:-/usr/lib/qt6/bin/qsb}"
if [[ ! -x "$qsb" ]]; then
  qsb="$(command -v qsb || command -v qsb6 || true)"
fi
if [[ -z "$qsb" ]]; then
  echo "[!] qsb not found: install qt6-shadertools" >&2
  exit 3
fi
check=0
[[ "${1:-}" == "--check" ]] && check=1
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
stale=0
shopt -s nullglob
for src in "$dir"/*.frag "$dir"/*.vert; do
  name="$(basename "$src")"
  out="$tmp/$name.qsb"
  "$qsb" --glsl "100 es,120,150" --hlsl 50 --msl 12 -o "$out" "$src"
  if (( check )); then
    if ! cmp -s "$out" "$src.qsb"; then
      echo "[!] stale: components/shaders/$name.qsb (run tools/build-shaders.sh)" >&2
      stale=1
    fi
  else
    cp "$out" "$src.qsb"
    echo "built components/shaders/$name.qsb"
  fi
done
exit $(( stale ? 2 : 0 ))
```

