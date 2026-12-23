import QtQuick
import QtQuick.Shapes
import qs.services

// InklineSheet — where the Inkform search sits (InkformStage). Without a dock its card floats in the middle of the screen. With
// one, the card lies in a panel that grows out of the bar's edge with the same curved shoulders the bar's own panels have, or
// just under a bar of separate islands, and the panel holds the ink in.
Item {
    id: sheet
    property var dock: null                     // InklineState.dockFor()
    property real t: 1                          // 0 in the bar, 1 out
    property real fade: 1
    readonly property alias well: well
    readonly property bool on: sheet.dock !== null
    readonly property bool up: sheet.on && sheet.dock.edge === "bottom"

    readonly property real cardW: sheet.on ? Math.min(1040, Math.max(Math.min(680, sheet.width - 56), sheet.width - 120)) : Math.min(1160, Math.max(680, sheet.width - 72))
    readonly property real cardH: Math.min(sheet.on ? 480 : 548, Math.max(428, sheet.height - 92))
    readonly property real cardX: Math.round((well.width - sheet.cardW) / 2)
    readonly property real cardY: !sheet.on ? Math.round((sheet.height - sheet.cardH) / 2) : sheet.up ? well.height - sheet.sheetH + 12 : 14

    readonly property real sheetW: sheet.cardW + 40
    readonly property real sheetH: sheet.cardH + 28
    readonly property real sheetX: Math.round((sheet.width - sheet.sheetW) / 2)
    readonly property real lipY: sheet.on ? sheet.dock.y + (sheet.up ? -1 : 1) * (sheet.dock.whole ? 2 : 6) : 0
    readonly property string path: {
        const d = sheet.up ? -1 : 1, h = Math.max(1, sheet.sheetH * sheet.t), f = Math.min(16, h / 2), r = Math.min(sheet.on ? sheet.dock.r : 12, h / 2)
        const grow = (1 - sheet.t) * sheet.sheetW * 0.18, a = sheet.sheetX + grow, b = sheet.sheetX + sheet.sheetW - grow, y = sheet.lipY, e = y + d * h
        const far = `L ${b} ${e - d * r} Q ${b} ${e} ${b - r} ${e} L ${a + r} ${e} Q ${a} ${e} ${a} ${e - d * r}`
        return sheet.on && sheet.dock.whole
            ? `M ${b + f} ${y} Q ${b} ${y} ${b} ${y + d * f} ${far} L ${a} ${y + d * f} Q ${a} ${y} ${a - f} ${y}`
            : `M ${a} ${y + d * r} Q ${a} ${y} ${a + r} ${y} L ${b - r} ${y} Q ${b} ${y} ${b} ${y + d * r} ${far} Z`
    }
    Shape {
        anchors.fill: parent
        visible: sheet.on && sheet.t > 0.003
        opacity: sheet.fade
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeWidth: 1
            strokeColor: Theme.hairline
            fillColor: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.96)
            PathSvg { path: sheet.path }
        }
    }
    Item {
        id: well
        x: sheet.on ? sheet.sheetX : 0
        y: !sheet.on ? 0 : sheet.up ? sheet.lipY - height : sheet.lipY
        width: sheet.on ? sheet.sheetW : parent.width
        height: sheet.on ? sheet.sheetH * sheet.t : parent.height
        clip: sheet.on
    }
}
