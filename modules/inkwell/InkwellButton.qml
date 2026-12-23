import QtQuick
import qs.services
import qs.components

// InkwellButton — one of Inkwell's icon buttons. `on` is a choice that holds (shuffle, repeat, a favourite), `mark` a
// short note beside the icon ("1", "12 min").
Item {
    id: b
    property string icon: ""
    property string label: ""
    property bool on: false
    property bool solid: false
    property string mark: ""
    property bool big: false
    property real size: 38
    property bool round: false
    signal picked()
    readonly property color ink: b.on ? Theme.nominal : area.containsMouse || b.activeFocus ? Theme.text : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.78)
    implicitWidth: b.mark ? row.implicitWidth + 16 : b.size
    implicitHeight: b.size
    opacity: b.enabled ? 1 : 0.35
    activeFocusOnTab: b.enabled && b.visible
    Accessible.role: Accessible.Button
    Accessible.name: b.label
    Accessible.onPressAction: if (b.enabled) b.picked()
    Keys.onSpacePressed: b.picked()
    Keys.onReturnPressed: b.picked()
    Rectangle {
        anchors.fill: parent
        radius: b.round ? height / 2 : Theme.corner(8)
        color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, area.pressed ? 0.16 : area.containsMouse ? 0.09 : 0)
        border.width: b.activeFocus ? 2 : 0
        border.color: Theme.signal
    }
    Row {
        id: row
        anchors.centerIn: parent
        spacing: 4
        LineIcon {
            width: b.round ? Math.round(b.size * 0.42) : b.big ? 22 : 18
            height: width
            anchors.verticalCenter: parent.verticalCenter
            name: b.icon
            color: b.ink
            fill: b.solid ? b.ink : "transparent"
        }
        Text {
            visible: b.mark !== ""
            anchors.verticalCenter: parent.verticalCenter
            textFormat: Text.PlainText
            text: b.mark
            color: b.ink
            font.family: Theme.font
            font.pixelSize: InkwellState.textSub
        }
    }
    MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: b.picked() }
    ChameleonTooltip { visible: area.containsMouse && b.label !== ""; text: b.label }
}
