pragma ComponentBehavior: Bound
import QtQuick
import qs.services

// Shelf — under a sheet (it lies in ApartStage.shelfRoom, in the pixels of the screen): what is not on it yet. Carry one up, or click it.
Column {
    id: shelf
    required property var carry
    required property string title
    property var things: []                // [{ k, t }]
    signal picked(string k)
    // the chips are made anew only when there are others, not on every pull of a bar; the keyboard stays on the shelf
    property var shown: []
    property int from: -1
    function sync() { if (JSON.stringify(things) !== JSON.stringify(shown)) shown = things }
    onThingsChanged: sync()
    Component.onCompleted: sync()
    function take(k, i, keys) { from = keys ? i : -1; picked(k); if (keys) Qt.callLater(back) }
    function back() { const c = chips.itemAt(Math.min(from, chips.count - 1)); if (c && from >= 0) c.forceActiveFocus(); from = -1 }
    property real room: 1000               // how high it may be, in the screen's pixels; what does not fit is in the words
    spacing: 8
    visible: room >= 70 * Theme.textScale
    NumberAnimation on opacity { from: 0; to: 1; duration: Theme.animMs(220); easing.type: Easing.OutCubic }
    Text { text: shelf.title; width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText; color: Theme.textSecondary; font { family: Theme.font; pixelSize: Theme.sizeText } }
    Flow {
        readonly property real row: Math.max(26, 8 + Theme.sizeText * 1.32) + spacing
        width: shelf.width
        height: Math.min(implicitHeight, Math.max(1, Math.floor((shelf.room - 24 * Theme.textScale) / row)) * row)
        clip: true
        spacing: 4
        Repeater {
            id: chips
            model: shelf.shown
            Rectangle {
                id: chip
                required property var modelData
                required property int index
                width: name.implicitWidth + 16; height: Math.max(26, name.implicitHeight + 8)
                radius: Theme.corner(6); antialiasing: true
                color: Qt.alpha(Theme.text, hold.containsMouse ? 0.14 : 0.07)
                opacity: hold.mine ? 0.3 : 1
                border.width: activeFocus ? 1 : 0; border.color: Theme.signal
                activeFocusOnTab: true
                Accessible.role: Accessible.Button
                Accessible.name: qsTr("Add %1").arg(modelData.t)
                Accessible.onPressAction: shelf.take(modelData.k, index, false)
                Keys.onReturnPressed: shelf.take(modelData.k, index, true)
                Keys.onEnterPressed: shelf.take(modelData.k, index, true)
                Keys.onSpacePressed: shelf.take(modelData.k, index, true)
                Text { id: name; anchors.centerIn: parent; textFormat: Text.PlainText; text: chip.modelData.t; color: Theme.text; font { family: Theme.font; pixelSize: Theme.sizeText } }
                Holder { id: hold; anchors.fill: parent; carry: shelf.carry; key: chip.modelData.k; label: chip.modelData.t; Accessible.ignored: true; onPicked: shelf.take(chip.modelData.k, chip.index, false) }
            }
        }
    }
}
