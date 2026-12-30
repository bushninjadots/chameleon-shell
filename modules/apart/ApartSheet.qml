pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.modules.apart.sheets
import "ApartMath.js" as AM

// ApartSheet — one of the seven layers: a sheet as large as the screen, lying in space, flat beside its words, or out of
// sight (ApartMath.pose). Only its transform and its opacity move.
Item {
    id: sheet
    required property var stage
    required property int index
    readonly property string kind: AM.LAYERS[index].v
    readonly property var want: AM.pose(stage.mode, index, stage.cur, stage.hot, stage.room)
    readonly property bool mine: stage.mode === "one" && stage.cur === index
    readonly property real flatPx: 1 / Math.max(0.05, stage.room.one.s)     // one pixel of the screen while it lies flat
    readonly property real px: flatPx / stage.lens.near                       // and in the picture, which may be looked at closer
    readonly property point closeAt: body.item && body.item.closeAt !== undefined ? body.item.closeAt : Qt.point(0.5, 0.5)

    // the free room under it while it lies flat, down to the thread, in the screen's pixels
    readonly property real under: stage.room.narrow ? 0 : stage.height - 64 - (stage.room.one.y + stage.height * stage.room.one.s / 2)

    property real mx: want.x; property real my: want.y; property real scaleNow: want.s
    property real tip: want.tip; property real lift: want.z
    component Glide: NumberAnimation { duration: Theme.animMs(sheet.stage.mode === "apart" && sheet.stage.settledApart ? 220 : 520); easing.type: Easing.InOutCubic }
    Behavior on mx { Glide {} }
    Behavior on my { Glide {} }
    Behavior on scaleNow { Glide {} }
    Behavior on tip { Glide {} }
    Behavior on lift { Glide {} }
    Behavior on opacity { NumberAnimation { duration: Theme.animMs(320); easing.type: Easing.OutCubic } }

    width: stage.width; height: stage.height
    opacity: want.o
    visible: opacity > 0.01
    transform: Matrix4x4 {
        readonly property var m: AM.matrix({ x: sheet.mx, y: sheet.my, s: sheet.scaleNow, tip: sheet.tip, z: sheet.lift }, sheet.width, sheet.height)
        matrix: Qt.matrix4x4(m.a, m.b, 0, m.x, m.c, m.d, 0, m.y, 0, 0, 1, 0, 0, 0, 0, 1)
    }

    // the sheet itself: a film you see through, with an edge
    Rectangle {
        anchors.fill: parent
        visible: opacity > 0
        opacity: sheet.stage.mode === "apart" && sheet.kind !== "wall" && sheet.kind !== "machine" ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.animMs(320) } }
        color: Qt.alpha(Theme.text, sheet.stage.hot === sheet.index ? 0.09 : 0.035)
        antialiasing: true
    }
    readonly property bool starting: stage.section === "start" && stage.cur === index && kind === "machine"
    Component { id: machine; MachineSheet { sheet: sheet_ } }
    Component { id: start; StartSheet { sheet: sheet_ } }
    Component { id: wall; WallSheet { sheet: sheet_ } }
    Component { id: widgets; WidgetsSheet { sheet: sheet_ } }
    Component { id: windows; WindowsSheet { sheet: sheet_ } }
    Component { id: bar; BarSheet { sheet: sheet_ } }
    Component { id: panels; PanelsSheet { sheet: sheet_ } }
    Component { id: light; LightSheet { sheet: sheet_ } }
    readonly property Item sheet_: sheet
    // what the hand can do here: the sheet says it itself where that depends on your settings
    readonly property string hint: body.item && body.item.hint !== undefined ? body.item.hint : AM.LAYERS[index].h
    ApartNear {
        sheet: sheet_
        anchors.fill: parent
        Loader {
            id: body
            anchors.fill: parent
            asynchronous: sheet.kind === "widgets"
            sourceComponent: sheet.starting ? start : [machine, wall, widgets, windows, bar, panels, light][sheet.index]
        }
    }
    Binding { target: sheet.stage; property: "closeAt"; value: sheet.closeAt; when: sheet.mine; restoreMode: Binding.RestoreNone }
    Rectangle {
        anchors.fill: parent
        visible: sheet.tip > 0.02 || sheet.stage.mode === "one"
        color: "transparent"
        antialiasing: true
        border.width: Math.max(1, 1.2 / Math.max(0.1, sheet.scaleNow))
        border.color: sheet.stage.hot === sheet.index && sheet.stage.mode === "apart" ? Theme.signal : Qt.alpha(Theme.text, 0.26)
    }
    Text {
        visible: sheet.mine && text !== "" && sheet.under >= 40
        y: sheet.height + 14 * sheet.flatPx
        textFormat: Text.PlainText
        text: sheet.stage.lens.closer && sheet.hint !== "" ? qsTr("Scroll to look closer or further away, pull the picture to move about.") : sheet.hint
        width: parent.width - (sheet.stage.closerRoom + 16) * sheet.flatPx; wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight
        color: Theme.textSecondary
        font { family: Theme.font; pixelSize: Math.round(Theme.sizeText * sheet.flatPx) }
    }
    MouseArea {
        anchors.fill: parent
        enabled: sheet.stage.mode === "apart"
        hoverEnabled: enabled
        cursorShape: Qt.PointingHandCursor
        Accessible.role: Accessible.Button
        Accessible.name: AM.LAYERS[sheet.index].t
        Accessible.onPressAction: sheet.stage.go(sheet.index)
        onEntered: sheet.stage.hot = sheet.index
        onExited: if (sheet.stage.hot === sheet.index) sheet.stage.hot = -1
        onClicked: sheet.stage.go(sheet.index)
    }
}
