import QtQuick
import qs.services
import "../../services/radio/RadioLogic.js" as Logic

// RadioFace — the portrait without moving ink (less motion, ink off, no GPU; else RadioGrains): a radio host as printed dots in the theme's own inks, on a dark wall in light themes too. The mouth has three
// positions; moving it repaints only the dots that differ, so talking costs little and silence costs nothing.
Canvas {
    id: face
    property var frames: []              // three prints of the same host: mouth shut, half open, open
    property int cols: 56
    property real cell: 4
    property int mouth: 0
    property color ink: Theme.isLight ? Theme.base : Theme.text
    property color edge: Theme.isLight ? Theme.elevated : Theme.muted
    readonly property string sheet: (face.frames || [])[Theme.reducedMotion ? 0 : face.mouth] || ""
    property string _drawn: ""
    width: cols * cell
    height: 50 * cell
    renderStrategy: Canvas.Cooperative
    function redraw() { face._drawn = ""; face.requestPaint() }
    onFramesChanged: redraw()            // another host: a clean wall
    onSheetChanged: requestPaint()
    onInkChanged: redraw()
    onEdgeChanged: redraw()
    onCellChanged: redraw()
    onAvailableChanged: redraw()
    onVisibleChanged: if (visible) redraw()
    onPaint: {
        const g = face.getContext("2d"), c = face.cell
        if (!g) return
        if (!face._drawn) g.clearRect(0, 0, face.width, face.height)
        const list = Logic.dots(face._drawn, face.sheet, face.cols), moved = face._drawn !== ""
        for (const second of [false, true]) {
            g.fillStyle = second ? face.edge : face.ink
            g.beginPath()
            for (const d of list) {
                if (moved && !second) g.clearRect(d.x * c, d.y * c, c, c)
                if (d.second !== second || d.r <= 0) continue
                const r = d.r * c * 0.62, x = (d.x + 0.5) * c, y = (d.y + 0.5) * c
                g.moveTo(x + r, y)
                g.arc(x, y, r, 0, 2 * Math.PI)
            }
            g.fill()
        }
        face._drawn = face.sheet
    }
}
