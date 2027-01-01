pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components
import "../../services/deck/DeckBoard.js" as Board

// DeckMiniKeys — a small drawn keyboard with one shortcut's keys lit ("SUPER+SHIFT+S"), so you see where they are.
// Hidden for keys that are not on it (mouse, media, F keys).
Item {
    id: mini
    property string combo: ""
    readonly property var lit: combo.split("+")
    readonly property real gap: 3
    readonly property real unit: (width - 14 * gap) / 15
    readonly property real keyH: Math.round(Math.min(24, unit * 0.86))
    visible: Board.drawn(combo)
    height: visible ? 5 * keyH + 4 * gap : 0
    Accessible.role: Accessible.Graphic
    Accessible.name: qsTr("Keyboard with %1 lit").arg(combo)
    Repeater {
        model: mini.visible ? Board.caps(Board.ROWS) : []
        Rectangle {
            id: cap
            required property var modelData
            // one Shift is enough, the left one
            readonly property bool on: mini.lit.indexOf(modelData.id) >= 0 && !(modelData.id === "SHIFT" && modelData.x > 0)
            x: modelData.x * (mini.unit + mini.gap); y: modelData.row * (mini.keyH + mini.gap)
            width: modelData.w * mini.unit + (modelData.w - 1) * mini.gap; height: mini.keyH
            radius: Theme.corner(4)
            color: on ? Theme.prismPrimary : Theme.elevated
            opacity: on ? 1 : 0.55
            Behavior on color { enabled: !Theme.reducedMotion; ColorAnimation { duration: Theme.animMs(140) } }
            ChamLabel {
                visible: cap.on
                anchors.centerIn: parent; width: parent.width - 2; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                text: cap.modelData.legend; color: Theme.base; font.pixelSize: Theme.sizeRead; font.weight: Font.Bold
            }
        }
    }
}
