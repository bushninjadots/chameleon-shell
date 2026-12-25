import QtQuick
import "../../services/radio/RadioLogic.js" as Logic

// RadioSheet — one host's three prints under each other, a pixel a dot, for the grains to read (shaders/radio-grains.vert):
// red is the dot's area, green says it is in the second ink. Painted once for each host.
Canvas {
    id: sheet
    property var frames: []
    property int cols: 56
    property int rows: 50
    signal ready()
    width: cols
    height: rows * 3
    onFramesChanged: requestPaint()
    onAvailableChanged: requestPaint()
    onPaint: {
        const g = sheet.getContext("2d")
        if (!g) return
        g.fillStyle = Qt.rgba(0, 0, 0, 1)
        g.fillRect(0, 0, sheet.width, sheet.height)
        const inks = {}
        for (let k = 0; k < 3; k++) for (const d of Logic.dots("", (sheet.frames || [])[k] || "", sheet.cols)) {
            if (d.r <= 0) continue
            const key = (d.second ? "e" : "i") + d.r
            if (!inks[key]) inks[key] = { d: d, at: [] }
            inks[key].at.push([d.x, d.y + k * sheet.rows])
        }
        for (const key in inks) {
            const one = inks[key]
            g.fillStyle = Qt.rgba(one.d.r * one.d.r, one.d.second ? 1 : 0, 0, 1)
            for (const p of one.at) g.fillRect(p[0], p[1], 1, 1)
        }
    }
    onPainted: if ((sheet.frames || []).length) sheet.ready()
}
