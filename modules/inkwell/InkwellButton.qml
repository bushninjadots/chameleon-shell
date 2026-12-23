import QtQuick
import qs.services
import qs.components

// InkwellButton — one of Inkwell's icon buttons. `on` is a choice that holds (shuffle, repeat, a favourite), `under` a
// short note below the icon ("12 min"), `turn` how far the icon is turned.
Item {
    id: b
    property string icon: ""
    property string label: ""
    property bool on: false
    property bool solid: false
    property string under: ""
    property real turn: 0
    property bool floor: false                   // a dark disc behind it, where nothing dark lies
    property real size: 38
    signal picked()
    readonly property color ink: b.on ? Theme.nominal : area.containsMouse || b.activeFocus ? Theme.text : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.78)
    implicitWidth: b.size
    implicitHeight: b.size
    opacity: b.enabled ? 1 : 0.35
    activeFocusOnTab: b.enabled && b.visible
    Accessible.role: Accessible.Button
    Accessible.name: b.label
    Accessible.onPressAction: if (b.enabled) b.picked()
    Keys.onSpacePressed: b.picked()
    Keys.onReturnPressed: b.picked()
    Rectangle {
        anchors.centerIn: parent
        width: Math.min(parent.width, b.size) - 4; height: width
        radius: width / 2
        color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, area.pressed ? 0.16 : area.containsMouse ? 0.09 : 0)
        border.width: b.activeFocus ? 2 : 0
        border.color: Theme.signal
    }
    Rectangle { z: -1; visible: b.floor; anchors.centerIn: parent; width: b.size - 4; height: width; radius: width / 2; color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.72) }
    LineIcon {
        anchors.centerIn: parent
        width: b.icon === "lens" ? 15 : 17; height: width
        name: b.icon
        color: b.ink
        fill: b.solid ? b.ink : "transparent"
        rotation: b.turn
    }
    Text {
        visible: b.under !== ""
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height / 2 + 10
        textFormat: Text.PlainText
        text: b.under
        color: b.ink
        font.family: Theme.font
        font.pixelSize: Theme.sizeSm
    }
    MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: b.picked() }
    ChameleonTooltip { visible: area.containsMouse && b.label !== ""; text: b.label }
}
