import QtQuick
import qs.services

// WindowsHands — on the open Windows layer: pull the gaps, the corners and the share of the big window.
Item {
    id: root
    required property var sheet
    required property var desk             // WindowsSheet
    readonly property var tiles: desk.plan
    readonly property var a: tiles[0] || ({ x: 0, y: 0, w: 100, h: 100 })
    readonly property var b: tiles[1] || null
    readonly property bool beside: b !== null && b.x > a.x + 1
    readonly property var highest: tiles.reduce((m, t) => t.y < m.y ? t : m, a)
    readonly property string how: desk.layoutName
    readonly property string at: desk.side
    readonly property real px: sheet.px

    Grip {
        visible: root.b !== null
        name: qsTr("Between windows"); px: root.px; from: 0; to: 32; value: root.desk.gapsIn
        along: root.beside ? Qt.point(1, 0) : Qt.point(0, 1)
        x: (root.b ? root.beside ? root.b.x : root.b.x + root.b.w * 0.3 : 0) - width / 2; y: (root.b ? root.beside ? root.b.y + root.b.h * 0.3 : root.b.y : 0) - height / 2
        onMoved: v => Hypr.setHyprOption("decoration.gaps_in", v)
    }
    Grip {
        visible: !Hypr.perimeterManaged
        name: qsTr("At the screen edge"); px: root.px; from: 0; to: 48; value: root.desk.gapsOut; sayBelow: true
        along: Qt.point(0, 1)
        x: root.highest.x + root.highest.w * 0.6 - width / 2; y: root.highest.y - height / 2
        onMoved: v => Hypr.setHyprOption("decoration.gaps_out", v)
    }
    Grip {
        name: qsTr("Rounding"); px: root.px; from: 0; to: 24; value: root.desk.rounding; sayBelow: true
        along: Qt.point(2, 2)
        x: root.a.x + 20 * root.px + 2 * value - width / 2; y: root.a.y + 20 * root.px + 2 * value - height / 2
        onMoved: v => Hypr.setHyprOption("decoration.rounding", v)
    }
    Grip {
        readonly property bool flat: root.at === "top" || root.at === "bottom"
        readonly property bool far: root.at === "right" || root.at === "bottom"
        visible: root.how === "master" && root.b !== null
        name: qsTr("The big window"); unit: "%"; px: root.px; from: 30; to: 70; value: root.desk.main * 100
        along: flat ? Qt.point(0, (far ? -1 : 1) * root.desk.roomH / 100) : Qt.point((far ? -1 : root.at === "center" && root.tiles.length > 2 ? 0.5 : 1) * root.desk.roomW / 100, 0)
        x: (flat ? root.a.x + root.a.w * 0.5 : far ? root.a.x : root.a.x + root.a.w) - width / 2
        y: (flat ? far ? root.a.y : root.a.y + root.a.h : root.a.y + root.a.h * 0.6) - height / 2
        onMoved: v => Hypr.setHyprOption("master.mfact", Math.round(v) / 100)
    }
    Grip {
        visible: root.how === "scrolling"
        name: qsTr("A new column"); unit: "%"; px: root.px; from: 25; to: 100; step: 5; value: root.desk.column * 100
        along: Qt.point(root.desk.roomW / 200, 0)
        x: Math.min(root.width - width, root.a.x + root.a.w - width / 2); y: root.a.y + root.a.h * 0.6 - height / 2
        onMoved: v => Hypr.setHyprOption("scrolling.column_width", Math.round(v) / 100)
    }
}
