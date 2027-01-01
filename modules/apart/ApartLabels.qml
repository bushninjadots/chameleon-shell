pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "ApartMath.js" as AM

// ApartLabels — the names of the layers beside the stack, each tied to the corner of its sheet by a thin line.
Item {
    id: root
    required property var stage
    readonly property var sums: ApartSums { active: root.visible }
    readonly property bool on: stage.mode === "apart"
    property real widest: 150
    function measure() { let w = 120; for (let i = 0; i < rep.count; i++) { const l = rep.itemAt(i); if (l) w = Math.max(w, l.implicitWidth) } widest = Math.min(320, Math.ceil(w)) }
    // the arrow keys move on from a name that has the keyboard
    function follow(i) { for (let n = 0; n < rep.count; n++) if (rep.itemAt(n) && rep.itemAt(n).activeFocus) { rep.itemAt(i).forceActiveFocus(); return } }
    readonly property var corners: AM.LAYERS.map((l, i) => AM.corner(i, stage.hot, stage.room, stage.width, stage.height))
    readonly property real lineEnd: Math.max(...corners.map(c => c.x)) + 44
    readonly property var ys: AM.spread(corners.map(c => c.y), 2 * Theme.sizeTitle + 18)
    opacity: on ? 1 : 0
    visible: opacity > 0.01
    Behavior on opacity { NumberAnimation { duration: root.on ? Theme.animPanel : Theme.animQuick; easing.type: Easing.OutCubic } }

    Repeater {
        id: rep
        model: AM.LAYERS
        onItemAdded: Qt.callLater(root.measure)
        Item {
            id: label
            required property var modelData
            required property int index
            readonly property bool lit: root.stage.hot === index
            readonly property point from: Qt.point(root.corners[index].x, root.corners[index].y)
            implicitWidth: Math.max(title.implicitWidth, sum.implicitWidth) + 12
            width: Math.min(implicitWidth, root.width - x - 8)
            height: Math.max(28, col.implicitHeight + 8)
            x: root.lineEnd + 8
            y: Math.round(root.ys[index] - 6 - title.implicitHeight / 2)
            onImplicitWidthChanged: Qt.callLater(root.measure)
            Behavior on y { NumberAnimation { duration: Theme.animPanel; easing.type: Easing.OutCubic } }
            activeFocusOnTab: root.on
            onActiveFocusChanged: if (activeFocus) root.stage.hot = index
            Accessible.role: Accessible.Button
            Accessible.name: modelData.t
            Accessible.description: modelData.d + " " + sum.text
            Accessible.onPressAction: root.stage.go(index)
            Keys.onReturnPressed: root.stage.go(index)
            Keys.onEnterPressed: root.stage.go(index)
            Keys.onSpacePressed: root.stage.go(index)

            Rectangle {        // the line: level at the label, sloped where the names had to move apart
                readonly property real dx: root.lineEnd - label.from.x - 6
                readonly property real dy: label.y + 6 + title.implicitHeight / 2 - label.from.y
                x: label.from.x + 6 - label.x; y: label.from.y - label.y
                width: Math.max(0, Math.hypot(dx, dy)); height: 1
                transformOrigin: Item.Left
                rotation: Math.atan2(dy, dx) * 180 / Math.PI
                antialiasing: rotation !== 0
                color: label.lit ? Theme.signal : Theme.hairline
            }
            Rectangle { anchors.fill: parent; anchors.leftMargin: -6; visible: label.activeFocus; color: "transparent"; radius: Theme.corner(4); border.width: 1; border.color: Theme.signal }
            Column {
                id: col
                y: 4
                width: parent.width
                Text { id: title; text: label.modelData.t; color: label.lit ? Theme.signal : Theme.text; font { family: Theme.fontDisplay; pixelSize: Theme.sizeXl; weight: Font.Medium } }
                Text { id: sum; textFormat: Text.PlainText; width: Math.min(implicitWidth, label.width); elide: Text.ElideRight; text: root.sums.all[label.index]; color: Theme.textSecondary; font { family: Theme.font; pixelSize: Theme.sizeText } }
            }
            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                Accessible.ignored: true
                onEntered: root.stage.hot = label.index
                onExited: if (root.stage.hot === label.index) root.stage.hot = -1
                onClicked: root.stage.go(label.index)
            }
        }
    }
}
