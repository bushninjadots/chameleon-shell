import QtQuick
import qs.services
import "./InkformGpu.js" as IG

// InkformGpuField — the Inkform launcher's field drawn on the GPU in one ShaderEffect (shaders/inkform-field.vert):
// arcs, tendrils, dust, morphing grains (anti-aliased ellipses of seeded shape, streaked by their motion and combed
// around the pointer) and their pointer push. Per frame the CPU only sets uniforms; per morph it
// writes a 160×46 data texture (InkformGpu.write). The morph's uniforms switch only once that texture is painted,
// so a frame never mixes new flags with old data. Seeds are quantised to bytes (InkformGpu.quantize).
ShaderEffect {
    id: field
    required property var host                 // InkformCanvas
    required property var ground               // InkformGround: the screen behind, or the wallpaper
    property real formed: 0
    property real hasIcon: 0
    property real glyphStart: 0
    property var _pending: null

    function commit(parts, formedNow, iconNow, start) {
        field._pending = { parts: parts, formed: formedNow ? 1 : 0, hasIcon: iconNow ? 1 : 0, start: start }
        dataCanvas.requestPaint()
    }

    readonly property real cols: 3 * 3845 - 1   // 1024 arc + 960 tendril + 48 dot + 1450 particle + 363 trail quads
    mesh: GridMesh { resolution: Qt.size(field.cols, 1) }
    blending: true
    // ?v=: Qt caches a shader by URL for the life of the process, so bump it with the shader or a hot reload keeps the old one
    vertexShader: Qt.resolvedUrl("../../components/shaders/inkform-field.vert.qsb") + "?v=6"
    fragmentShader: Qt.resolvedUrl("../../components/shaders/inkform-field.frag.qsb") + "?v=6"
    Accessible.ignored: true

    readonly property vector2d res: Qt.vector2d(Math.max(1, width), Math.max(1, height))
    readonly property vector2d ringC: Qt.vector2d(host.ringCx, host.ringCy)
    readonly property real ringR: host.ringR
    readonly property real t: host.liveMotion ? host._time : 0
    readonly property real live: host.liveMotion ? 1 : 0
    readonly property real reduced: InkLevel.plain ? 1 : 0
    readonly property real elapsed: Math.max(0, host._now - field.glyphStart)
    readonly property real dropDust: host.lowPower ? 1 : 0
    readonly property real mStr: host._mouseStrength
    readonly property real wakeStr: host._wakeStrength
    readonly property real hasBg: ground.ready ? 1 : 0
    readonly property real soak: ground.real ? 1 : 0
    readonly property real slow: host.gathering ? 1 : 0
    readonly property vector2d mouse: Qt.vector2d(host._mx, host._my)
    readonly property vector2d wake: Qt.vector2d(host._wx, host._wy)
    readonly property vector2d mvel: Qt.vector2d(host._mvx, host._mvy)
    readonly property vector2d streamFrom: (field.formed > 0.5 || field.hasIcon > 0.5)
        ? Qt.vector2d(host.iconX + host.iconSize * 0.44, host.iconY) : Qt.vector2d(host.ringCx + host.ringR * 0.84, host.ringCy + host.ringR * 0.12)
    readonly property var _rows: host.rowYs || []
    readonly property vector4d rowsA: Qt.vector4d(_rows[0] || 0, _rows[1] || 0, _rows[2] || 0, _rows[3] || 0)
    readonly property vector4d rowsB: Qt.vector4d(_rows[4] || 0, _rows[5] || 0, Math.min(6, _rows.length), host.selectedRowIndex)
    readonly property real focusY: host.liveMotion && host._focusY > 0 ? host._focusY : (_rows[host.selectedRowIndex] || host.ringCy)
    readonly property real rowStartX: host.rowStartX
    readonly property color textCol: host.ink
    readonly property color primary: host.hue(0)
    readonly property color secondary: host.hue(1)
    readonly property color tertiary: host.hue(2)
    readonly property color accent: IG.toColor(host._iconAccent, Theme.prismPrimary)
    readonly property color idleCol: Qt.rgba(Theme.textSecondary.r, Theme.textSecondary.g, Theme.textSecondary.b, 0.22)
    readonly property var pdata: dataSrc
    readonly property var bgTex: field.ground.fieldTexture

    Canvas {
        id: dataCanvas
        width: IG.TEX_W; height: IG.TEX_H
        renderTarget: Canvas.Image
        property var image: null
        onPaint: {
            const c = getContext("2d"), m = field._pending
            if (!c || !m) return
            if (!image) image = c.createImageData(IG.TEX_W, IG.TEX_H)
            IG.write(image.data, m.parts)
            c.drawImage(image, 0, 0)            // Qt draws nothing with putImageData(image, 0, 0)
        }
        onPainted: {
            const m = field._pending; if (!m) return
            field.formed = m.formed; field.hasIcon = m.hasIcon; field.glyphStart = m.start
        }
    }
    ShaderEffectSource {
        id: dataSrc
        sourceItem: dataCanvas
        hideSource: true
        live: true
        smooth: false
        textureSize: Qt.size(IG.TEX_W, IG.TEX_H)
    }
}
