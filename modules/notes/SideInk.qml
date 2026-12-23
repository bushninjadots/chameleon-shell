pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "SideInkLogic.js" as L

// SideInk — the Bento slab's ink grains (once the notes panel's): one Canvas over the panel, Inkform's look (1-2 px squares of Theme.text through
// an alpha ramp, InkformField.paintBursts). Effects call line / burst / fromText / caret / stream in this item's
// coordinates; each returns at once and the grains fade by themselves (SideInkLogic: ≤ 300 alive, ≤ 0.5 s each
// at any speed preset, so no grain sits over the panel's text longer than that).
// The FrameAnimation and the Canvas run only while grains are alive: zero frames at rest and when closed. Nothing spawns
// unless `live` (the host's shown && !Theme.reducedMotion); dropping `live` clears every grain at once.
// Grains are motion only: the panel's text is always the real Text/TextEdit underneath.
Item {
    id: ink
    property bool live: false
    readonly property int count: _count
    readonly property bool running: _count > 0
    property alias clock: clock                                // checks: the frame clock and the canvas idle at rest
    property alias canvas: canvas
    property int _count: 0
    property var _ps: []
    property int _seed: 1
    readonly property real _k: Theme.animMs(1000) / 1000       // lives follow the motion speed; 0 = reduced motion
    readonly property var _ramp: {                              // ink at alpha i / 100, built once per theme
        const c = Theme.text, pre = "rgba(" + Math.round(c.r * 255) + "," + Math.round(c.g * 255) + "," + Math.round(c.b * 255) + ","
        const out = []
        for (let i = 0; i <= 100; i++) out.push(pre + (i / 100) + ")")
        return out
    }
    readonly property var _prismRamp: {                         // Matugen prism accent sparks laced into grains
        const c = Theme.prismPrimary, pre = "rgba(" + Math.round(c.r * 255) + "," + Math.round(c.g * 255) + "," + Math.round(c.b * 255) + ","
        const out = []
        for (let i = 0; i <= 100; i++) out.push(pre + (i / 100) + ")")
        return out
    }
    Accessible.ignored: true

    function _add(fresh) {
        if (!live || !fresh.length) return
        _ps = L.merge(_ps, fresh)
        _count = _ps.length
    }
    function clear() {
        _ps = []
        _count = 0
        canvas.requestPaint()
    }
    // the edge line sprays sideways (dir +1 right, -1 left) along len px from (x, y)
    function line(x, y, len, dir, n) {
        if (live) _add(L.spawnLine({ x: x, y: y, len: len, dir: dir }, n === undefined ? Math.round(Math.abs(len) * 0.44) : n, _seed++, _k))
    }
    // a puff out of a rect {x, y, w, h}
    function burst(rect, n) { if (live) _add(L.spawnBurst(rect, n === undefined ? 48 : n, _seed++, _k)) }
    // grains shed from a caret at (x, y), h px tall (≤ 12 per key)
    function caret(x, y, h) { if (live) _add(L.spawnBurst({ x: x - 1, y: y, w: 2, h: h || Theme.sizeMd }, 12, _seed++, _k)) }
    // grains from all over a rect streaming back into the edge line at edgeX
    function stream(rect, edgeX, n) { if (live) _add(L.spawnStream(rect, edgeX, n === undefined ? 180 : n, _seed++, _k)) }
    // a cloud made of a line of text drawn in rect {x, y, w, h}; font: a QML font or a CSS font string
    function fromText(rect, text, font) {
        if (!live) return
        const mask = _mask(rect, String(text || ""), font)
        _add(L.spawnFromText(rect, mask, Math.min(280, Math.max(32, mask.length)), _seed++, _k))
    }
    // that cloud flying by (dx, dy) and landing on the same glyphs there, fading as it lands (the add-flight, ≤ 0.38 s)
    function flight(rect, text, font, dx, dy) {
        if (!live) return
        const mask = _mask(rect, String(text || ""), font)
        _add(L.spawnFlight(rect, mask, { dx: dx, dy: dy }, Math.min(280, Math.max(32, mask.length)), _seed++, _k))
    }
    function _mask(rect, text, font) {
        if (!text || !sampler.available) return []
        const s = sampler.getContext("2d")
        if (!s) return []
        const w = Math.min(sampler.width, Math.ceil(rect.w)), h = Math.min(sampler.height, Math.ceil(rect.h))
        s.clearRect(0, 0, sampler.width, sampler.height)
        s.font = typeof font === "string" ? font : (font && font.bold ? "600 " : "400 ") + Math.round((font && font.pixelSize) || Theme.sizeMd) + "px " + ((font && font.family) || "sans-serif")
        s.fillStyle = "rgba(0,0,0,1)"
        s.textBaseline = "middle"
        s.fillText(text, 0, h / 2)
        const bytes = s.getImageData(0, 0, w, h).data, pts = []
        for (let y = 0; y < h; y += 2) for (let x = 0; x < w; x += 2) if (bytes[(y * w + x) * 4 + 3] > 95) pts.push([rect.x + x, rect.y + y])
        return pts
    }
    onLiveChanged: if (!live) clear()

    FrameAnimation {
        id: clock
        running: ink.running && ink.live
        onTriggered: {
            L.step(ink._ps, Math.min(0.05, frameTime))
            ink._count = ink._ps.length
            canvas.requestPaint()   // the last one clears the canvas
        }
    }

    Canvas {
        id: canvas
        property bool stale: false     // grains still drawn on it: shown until a paint clears them
        anchors.fill: parent
        visible: ink.running || stale
        renderTarget: Canvas.FramebufferObject
        renderStrategy: Canvas.Cooperative
        onPaint: {
            const c = getContext("2d")
            if (!c) return
            c.clearRect(0, 0, width, height)
            L.paint(c, ink._ps, ink._ramp, ink._prismRamp)
            stale = ink._ps.length > 0
        }
    }

    Canvas {   // glyph sampler for fromText (never shown)
        id: sampler
        visible: false
        width: 360
        height: 48
        renderTarget: Canvas.Image
    }
}
