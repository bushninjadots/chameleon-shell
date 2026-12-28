import QtQuick
import QtQuick.Window
import "OverviewInkMarks.js" as M

// OverviewInkMarks — curves and dots of ink drawn by the graphics card in one go (shaders/overview-ink.vert). Between
// begin() and end() the owner names every mark with OverviewInkMarks.js's curve() and dot() on `sheet`; they travel as a
// 128 x 24 picture instead of a canvas the size of the screen, painted and uploaded on every tick.
ShaderEffect {
    id: root
    readonly property var sheet: M.sheet()
    function begin() {                       // false: not ready yet
        if (!sheet.data) {
            const ctx = packed.available ? packed.getContext("2d") : null
            if (!ctx) return false
            packed.image = ctx.createImageData(M.W, M.H)
            sheet.data = packed.image.data
            for (let i = 3; i < M.W * M.H * 4; i += 4) sheet.data[i] = 255
        }
        M.begin(sheet)
        return true
    }
    function end() { if (M.end(sheet)) packed.requestPaint() }

    readonly property real px: 1 / Math.max(1, Screen.devicePixelRatio)
    readonly property var pdata: src
    mesh: GridMesh { resolution: Qt.size(3 * 3328 - 1, 1) }     // 64 curves x 32 segments, 640 streaks, 640 dots
    blending: true
    // ?v=: Qt keeps a shader by its address, so bump it with the shader or a hot reload shows the old one
    vertexShader: Qt.resolvedUrl("../../../components/shaders/overview-ink.vert.qsb") + "?v=1"
    fragmentShader: Qt.resolvedUrl("../../../components/shaders/overview-ink.frag.qsb") + "?v=1"
    Accessible.ignored: true

    Canvas {
        id: packed
        property var image: null
        width: M.W; height: M.H
        renderTarget: Canvas.Image
        onPaint: { const ctx = getContext("2d"); if (ctx && image) ctx.drawImage(image, 0, 0) }    // Qt draws nothing with putImageData(image, 0, 0)
    }
    ShaderEffectSource { id: src; sourceItem: packed; hideSource: true; smooth: false; textureSize: Qt.size(M.W, M.H) }
}
