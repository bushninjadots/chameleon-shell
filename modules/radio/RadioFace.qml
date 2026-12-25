import QtQuick
import qs.services
import "../../services/radio/RadioLogic.js" as Logic

// RadioFace — the portrait without moving ink (less motion, ink off, no GPU; else RadioGrains): a radio host as printed dots in
// the theme's own inks, on a dark wall in light themes too. The mouth has three positions; moving it repaints only the dots that
// differ, so talking costs little and silence costs nothing.
Canvas {
    id: face
    property url sheet: ""               // three prints under each other, a pixel a dot: red is its size, green the second ink
    property int cols: 108
    property int rows: 100
    property real cell: 2.5
    property int mouth: 0
    property color ink: Theme.isLight ? Theme.base : Theme.text
    property color edge: Theme.prismPrimary
    readonly property int page: Theme.reducedMotion ? 0 : face.mouth
    property var _pages: null            // the sheet's pixels, read once for each host
    property int _drawn: -1
    width: cols * cell
    height: rows * cell
    renderStrategy: Canvas.Cooperative
    function redraw() { face._drawn = -1; face.requestPaint() }
    onSheetChanged: { face._pages = null; if (isImageLoaded(sheet)) redraw(); else loadImage(sheet) }
    onImageLoaded: redraw()
    onPageChanged: requestPaint()
    onInkChanged: redraw()
    onEdgeChanged: redraw()
    onCellChanged: redraw()
    onAvailableChanged: if (available) { if (!isImageLoaded(sheet)) loadImage(sheet); redraw() }
    onVisibleChanged: if (visible) redraw()
    onPaint: {
        const g = face.getContext("2d"), c = face.cell
        if (!g || !face.isImageLoaded(face.sheet)) return
        if (!face._pages) face._pages = Logic.pages(g.createImageData(String(face.sheet)).data, face.cols * face.rows)
        if (face._drawn < 0) g.clearRect(0, 0, face.width, face.height)
        const list = Logic.dots(face._pages[face._drawn], face._pages[face.page], face.cols), moved = face._drawn >= 0
        if (moved) for (const d of list) g.clearRect(d.x * c, d.y * c, c, c)
        for (const second of [false, true]) {
            g.fillStyle = second ? face.edge : face.ink
            g.beginPath()
            for (const d of list) {
                if (d.second !== second || d.r <= 0) continue
                const r = d.r * c * 0.62, x = (d.x + 0.5) * c, y = (d.y + 0.5) * c
                g.moveTo(x + r, y)
                g.arc(x, y, r, 0, 2 * Math.PI)
            }
            g.fill()
        }
        face._drawn = face.page
    }
}
