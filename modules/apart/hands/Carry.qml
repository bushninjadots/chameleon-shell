import QtQuick
import qs.services

// Carry — something you hold over a sheet: its name follows the pointer and says what letting go would do.
Item {
    id: carry
    property real px: 1
    property string key: ""                // what you hold; "" = nothing
    property string label: ""
    property string says: ""               // where it would land
    property bool off: false               // letting go puts it away
    property point at: Qt.point(0, 0)
    readonly property bool on: key !== ""
    signal over(point p)
    signal dropped(point p)
    function take(k, name) { label = name; key = k }
    function move(p) { at = p; over(p) }
    function drop() { const p = at; dropped(p); cancel() }
    function cancel() { key = ""; says = ""; off = false }
    anchors.fill: parent
    z: 50
    Rectangle {
        visible: carry.on
        x: carry.at.x + (carry.at.x + width + 14 * carry.px > carry.width ? -width - 14 * carry.px : 14 * carry.px); y: carry.at.y - height / 2
        width: col.implicitWidth + 24 * carry.px; height: col.implicitHeight + 14 * carry.px
        radius: Theme.corner(8) * carry.px; antialiasing: true
        color: Theme.base; border.width: carry.px; border.color: carry.off ? Qt.alpha(Theme.text, 0.3) : Theme.signal
        Column {
            id: col
            anchors.centerIn: parent
            Text { textFormat: Text.PlainText; text: carry.label; color: Theme.text; font { family: Theme.font; pixelSize: Math.round(Theme.sizeTitle * carry.px); weight: Font.DemiBold } }
            Text { textFormat: Text.PlainText; visible: text !== ""; text: carry.says; color: Theme.textSecondary; font { family: Theme.font; pixelSize: Math.round(Theme.sizeText * carry.px) } }
        }
    }
}
