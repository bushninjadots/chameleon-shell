pragma ComponentBehavior: Bound
import QtQuick
import qs.services

// Shelf — under a sheet: what is not on it yet. Carry one up, or click it.
Column {
    id: shelf
    required property var carry
    required property string title
    property real px: 1
    property var things: []                // [{ k, t }]
    signal picked(string k)
    property real room: 1000               // how high it may be, in the screen's pixels; what does not fit is in the words
    spacing: 8 * px
    visible: room >= 70 * Theme.textScale
    Text { text: shelf.title; textFormat: Text.PlainText; color: Theme.textSecondary; font { family: Theme.font; pixelSize: Math.round(Theme.sizeText * shelf.px) } }
    Flow {
        readonly property real row: Math.max(26 * shelf.px, 8 * shelf.px + Math.round(Theme.sizeText * shelf.px) * 1.32) + spacing
        width: shelf.width
        height: Math.min(implicitHeight, Math.max(1, Math.floor((shelf.room - 24 * Theme.textScale) * shelf.px / row)) * row)
        clip: true
        spacing: 4 * shelf.px
        Repeater {
            model: shelf.things
            Rectangle {
                id: chip
                required property var modelData
                width: name.implicitWidth + 16 * shelf.px; height: Math.max(26 * shelf.px, name.implicitHeight + 8 * shelf.px)
                radius: Theme.corner(6) * shelf.px; antialiasing: true
                color: Qt.alpha(Theme.text, hold.containsMouse ? 0.14 : 0.07)
                opacity: hold.mine ? 0.3 : 1
                border.width: activeFocus ? shelf.px : 0; border.color: Theme.signal
                activeFocusOnTab: true
                Accessible.role: Accessible.Button
                Accessible.name: qsTr("Add %1").arg(modelData.t)
                Accessible.onPressAction: shelf.picked(modelData.k)
                Keys.onReturnPressed: shelf.picked(modelData.k)
                Keys.onSpacePressed: shelf.picked(modelData.k)
                Text { id: name; anchors.centerIn: parent; textFormat: Text.PlainText; text: chip.modelData.t; color: Theme.text; font { family: Theme.font; pixelSize: Math.round(Theme.sizeText * shelf.px) } }
                Holder { id: hold; anchors.fill: parent; carry: shelf.carry; key: chip.modelData.k; label: chip.modelData.t; Accessible.ignored: true; onPicked: shelf.picked(chip.modelData.k) }
            }
        }
    }
}
