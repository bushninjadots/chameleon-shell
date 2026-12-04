pragma ComponentBehavior: Bound
import QtQuick
import qs.services

// DeckRuler — geo-lidar's left vernier, given a job: minor ticks every 6px (4px long), majors every 30px (8px).
// Each group start in the list is a long bone tick at its proportional height (click it to jump there); the
// 2px signal needle with a bone pip marks the selected row and rides a 120ms OutCubic slide. Static marks
// repaint only when the list changes.
Item {
    id: r
    required property var deckWin
    width: 14
    readonly property int n: Math.max(1, r.deckWin.rows.length)
    function yOf(i) { return Math.round((r.height - 2) * i / r.n) }

    Repeater {
        model: Math.max(0, Math.floor(r.height / 6))
        Rectangle {
            required property int index
            readonly property bool major: index % 5 === 0
            y: index * 6; width: major ? 8 : 4; height: 1
            color: major ? Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.45) : Theme.hairline
        }
    }

    Repeater {
        model: r.deckWin.anchorsList
        Item {
            id: anchorTick
            required property var modelData
            Accessible.role: Accessible.Button
            Accessible.name: qsTr("Jump to %1").arg(anchorTick.modelData.sect)
            Accessible.onPressAction: r.deckWin.select(anchorTick.modelData.index)
            y: r.yOf(modelData.index) - 4
            width: r.width; height: 9
            Rectangle { y: 4; width: 12; height: 1; color: Theme.text }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: r.deckWin.select(anchorTick.modelData.index)
            }
        }
    }

    Item {
        id: needle
        y: r.yOf(r.deckWin.sel + 0.5) - 1
        width: r.width; height: 2
        Behavior on y { YAnimator { duration: Theme.animMs(120); easing.type: Easing.OutCubic } }
        Rectangle { width: 12; height: 2; color: Theme.signal }
        Rectangle { x: 12; y: -1; width: 3; height: 4; color: Theme.text }
    }
}
