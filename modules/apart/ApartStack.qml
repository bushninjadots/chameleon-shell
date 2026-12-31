pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import qs.services
import "ApartMath.js" as AM

// ApartStack — the seven layers, small, at the left while one of them lies flat: go straight to another.
Column {
    id: root
    required property var stage
    spacing: 2
    Accessible.role: Accessible.PageTabList
    Accessible.name: qsTr("Layers")
    Repeater {
        model: AM.LAYERS.length
        Item {
            id: row
            required property int index
            readonly property int which: AM.LAYERS.length - 1 - index        // the front one on top
            readonly property bool on: root.stage.cur === which
            width: 136 * Theme.textScale; height: Math.max(36, name.implicitHeight + 12)
            activeFocusOnTab: true
            Accessible.role: Accessible.PageTab
            Accessible.name: AM.LAYERS[which].t
            Accessible.selected: on
            Accessible.onPressAction: root.stage.go(which)
            Keys.onReturnPressed: root.stage.go(which)
            Keys.onEnterPressed: root.stage.go(which)
            Keys.onSpacePressed: root.stage.go(which)
            Rectangle { anchors.fill: parent; radius: Theme.corner(4); color: Qt.alpha(Theme.text, area.containsMouse ? 0.07 : 0); border.width: row.activeFocus ? 1 : 0; border.color: Theme.signal }
            Shape {
                x: 8; anchors.verticalCenter: parent.verticalCenter
                width: 34; height: 18
                ShapePath {
                    strokeColor: row.on ? Theme.signal : Theme.textSecondary; strokeWidth: 1.2
                    fillColor: row.on ? Qt.alpha(Theme.signal, 0.35) : Qt.alpha(Theme.text, 0.05)
                    startX: 1; startY: 11
                    PathLine { x: 21; y: 1 } PathLine { x: 33; y: 7 } PathLine { x: 13; y: 17 } PathLine { x: 1; y: 11 }
                }
            }
            Text { id: name; x: 50; width: parent.width - x; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideRight; text: AM.LAYERS[row.which].t; color: row.on ? Theme.text : Theme.textSecondary; font { family: Theme.font; pixelSize: Theme.sizeText; weight: row.on ? Font.Bold : Font.Normal } }
            MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; Accessible.ignored: true; onContainsMouseChanged: root.stage.soon(containsMouse ? row.which : -1); onClicked: root.stage.go(row.which) }
        }
    }
}
