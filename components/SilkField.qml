pragma ComponentBehavior: Bound
import QtQuick
import qs.services

// SilkField — GPU particle-wave backdrop: twisting silk ribbons stippled into a Matugen dot field.
// Host drives time/pointer/pulse; kick(dir) sends a travelling wave; swatch (CSS colour strings,
// e.g. a wallpaper swatch) previews a candidate's colours before it is applied. colors ({ crest, body, glow, base })
// overrides both when set (the Silk desktop wallpaper); wallpaperTint: false drops the image pigment.
ShaderEffect {
    id: root

    // Hosts supply their own visible bindings. Restore those bindings when the profile releases the field.
    property bool standing: false            // it is the wallpaper itself: no ink (InkLevel) must not take that away
    readonly property bool suspended: ContextProfile.suspendInkBackdrop || (InkLevel.off && !root.standing)
    Binding { target: root; property: "visible"; when: root.suspended; value: false }
    onSuspendedChanged: if (suspended) {
        kickAnim.stop()
        kickT = 0
        _flowTarget = flow
        _flowVel = 0
        _lastStep = 0
    }

    property real time: 0
    property real mouseStrength: 0
    property vector2d mousePos: Qt.vector2d(-999, -999)
    property real pulse: 0
    // smoothed pointer velocity (px/frame), sampled once per frame as time advances; decays ~0.4s
    property vector2d mouseVel: Qt.vector2d(0, 0)
    property vector2d _lastMouse: Qt.vector2d(-999, -999)
    property var swatch: []
    property var colors: null
    property real avoidHue: -1      // 0..1 hue the colours steer away from (Theme.signal behind selectable UI); -1 = off
    property real chroma: 1         // saturation scale (below 1 = calmer, for a backdrop behind content)
    property bool wallpaperTint: true
    property vector4d audio: Qt.vector4d(0, 0, 0, 0)    // x bass, y mids, z highs (host-smoothed)
    // "ribbons" | "sea" | "threads" | "aurora" | "contours" | "vortex" (shaders/silk-<look>.frag); ContextProfile adapts it
    property string look: ContextProfile.effectiveInkBackdrop
    property real flow: 0                                // sideways glide in screen widths; glide(dir) pushes it
    // glide: a critically damped spring toward _flowTarget, stepped once per frame from onTimeChanged, so a switch
    // starts gently, coasts, and settles over ~3 s; quick repeated switches just move the target further
    property real _flowTarget: 0
    property real _flowVel: 0
    property double _lastStep: 0
    readonly property bool _gliding: Math.abs(root._flowTarget - root.flow) > 0.0005 || Math.abs(root._flowVel) > 0.0005
    readonly property bool moving: kickAnim.running || root._gliding || root.mouseStrength > 0.01
    readonly property bool settling: kickAnim.running || root._gliding   // a kick or glide is still playing out

    function kick(dir) {
        if (Theme.reducedMotion) return
        root.kickDir = dir < 0 ? -1 : 1
        kickAnim.restart()
    }

    // a slow sideways glide of the whole field (workspace switch) plus one long, soft swell
    function glide(dir) {
        if (Theme.reducedMotion) return
        root._flowTarget += dir < 0 ? -0.22 : 0.22
        root.kick(dir)
    }

    // Brightest/most chromatic swatch entry lights the crests; a mid entry tints the ribbon body.
    function _rank(c) { return Math.max(c.r, c.g, c.b) - Math.min(c.r, c.g, c.b) + 0.35 * (0.3 * c.r + 0.59 * c.g + 0.11 * c.b) }
    readonly property var _ranked: {
        const out = []
        for (let i = 0; i < (root.swatch || []).length; i++) out.push(Qt.color(String(root.swatch[i])))
        return out.sort((a, b) => root._rank(b) - root._rank(a))
    }

    readonly property vector2d res: Qt.vector2d(Math.max(1, width), Math.max(1, height))
    property real kickT: 0
    property real kickDir: 1
    readonly property real hasBgTex: root.wallpaperTint && wallTex.ready ? 1.0 : 0.0
    readonly property var bgTex: wallTex
    readonly property color _baseTo: root.colors ? root.colors.base : Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, Math.max(0.22, Math.min(0.46, Theme.glassFloor * 0.55)))
    // a vector, not a color: Qt multiplies a color by its alpha before a shader gets it, and the shaders do that themselves. Twice
    // made this veil nearly black: unseen on a dark theme, a grey haze over a light one.
    readonly property vector4d baseColor: Qt.vector4d(_baseTo.r, _baseTo.g, _baseTo.b, _baseTo.a)
    // the shader's colours glide to a new palette through OKLab (OkTween), not an RGB ColorAnimation
    readonly property color _bodyTo: root._tame(root.colors ? root.colors.body : root._ranked.length >= 3 ? root._ranked[2] : Theme.prismSecondary)
    readonly property color _crestTo: root._tame(root.colors ? root.colors.crest : root._ranked.length ? root._ranked[0] : Theme.prismPrimary)
    readonly property color _glowTo: root._tame(root.colors ? root.colors.glow : Theme.prismTertiary)
    function _tame(c) {
        if (root.avoidHue < 0 && root.chroma === 1) return c
        // near the avoided hue the colour fades toward grey instead of rotating: a rotation lands on another
        // semantic hue (amber = warning, chartreuse = nominal) for typical Matugen palettes
        const h = c.hslHue
        let s = c.hslSaturation * root.chroma
        if (h >= 0 && root.avoidHue >= 0) {
            let d = h - root.avoidHue; d -= Math.round(d)            // signed hue distance, -0.5..0.5
            s *= 0.15 + 0.85 * Math.min(1, Math.abs(d) / 0.14)
        }
        return Qt.hsla(Math.max(0, h), Math.min(1, s), c.hslLightness, c.a)
    }

    // the sea's dots and the aurora's curtains are soft, so they render at 70% and scale up (about half the GPU
    // cost); the stippled and line looks need native pixels
    readonly property real renderScale: (root.look === "sea" || root.look === "aurora") ? 0.7 : 1
    layer.enabled: !root.suspended && root.renderScale < 1
    layer.smooth: true
    layer.textureSize: Qt.size(Math.max(1, Math.round(root.width * root.renderScale)), Math.max(1, Math.round(root.height * root.renderScale)))
    readonly property var _shaders: ({ sea: "shaders/silk-sea.frag.qsb", threads: "shaders/silk-threads.frag.qsb", aurora: "shaders/silk-aurora.frag.qsb",
        contours: "shaders/silk-contours.frag.qsb", vortex: "shaders/silk-vortex.frag.qsb" })
    fragmentShader: Qt.resolvedUrl(root._shaders[root.look] || "shaders/particle-wave.frag.qsb")
    Accessible.ignored: true

    property OkTween _bodyTw: OkTween { to: root._bodyTo }
    property OkTween _crestTw: OkTween { to: root._crestTo }
    property OkTween _glowTw: OkTween { to: root._glowTo }
    readonly property color bodyColor: _bodyTw.value
    readonly property color crestColor: _crestTw.value
    readonly property color glowColor: _glowTw.value

    onTimeChanged: {
        if (root.suspended) return
        const m = root.mousePos, l = root._lastMouse
        const fresh = l.x > -500 && m.x > -500 && root.mouseStrength > 0.01
        const dx = fresh ? m.x - l.x : 0, dy = fresh ? m.y - l.y : 0
        root.mouseVel = Qt.vector2d(root.mouseVel.x * 0.88 + dx * 0.12 * 2.0, root.mouseVel.y * 0.88 + dy * 0.12 * 2.0)
        root._lastMouse = m
        const now = Date.now()
        root.stepGlide(root._lastStep > 0 ? Math.min(0.1, (now - root._lastStep) / 1000) : 0)
        root._lastStep = now
    }

    // critically damped spring (omega 1.5/s): no overshoot, smooth start and end
    function stepGlide(dt) {
        if (dt <= 0 || !root._gliding) return
        const w = 1.5, x = root.flow - root._flowTarget
        const acc = -w * w * x - 2 * w * root._flowVel
        root._flowVel += acc * dt
        root.flow += root._flowVel * dt
        if (!root._gliding) { root.flow = root._flowTarget; root._flowVel = 0 }
    }

    NumberAnimation { id: kickAnim; target: root; property: "kickT"; from: 1; to: 0; duration: Theme.animMs(2800); easing.type: Easing.InOutSine }

    WallpaperTex { id: wallTex; wallpaperPath: !root.suspended && root.wallpaperTint ? WallpaperService.current : "" }
}
