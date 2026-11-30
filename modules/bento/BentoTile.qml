import QtQuick
import qs.services
import qs.components

// BentoTile — one quick-setting tile: the body toggles, the `›` (when drill) opens its detail view.
// ON = Theme.nominal sub-label; keyboard focus = Theme.signal bracket; flat at rest.
Item {
    id: tile
    property string label: ""
    property string sub: ""
    property bool on: false
    property bool drill: false
    signal toggled()
    signal drilled()

    implicitHeight: 40
    activeFocusOnTab: true
    Accessible.role: Accessible.CheckBox
    Accessible.name: tile.label
    Accessible.checked: tile.on
    Keys.onSpacePressed: tile.toggled()
    Keys.onReturnPressed: tile.drill ? tile.drilled() : tile.toggled()

    Rectangle {
        anchors.fill: parent
        color: body.containsMouse ? Theme.elevated : (tile.on ? Theme.surface : "transparent")
        border.width: 1
        border.color: tile.activeFocus ? Theme.signal : Theme.hairline
    }
    BentoLabel {
        x: 7; y: 6
        width: parent.width - (tile.drill ? 26 : 12)
        text: tile.label
        font.pixelSize: Theme.sizeXs
        color: Theme.textSecondary
    }
    BentoLabel {
        x: 7; y: 20
        width: parent.width - (tile.drill ? 26 : 12)
        text: tile.sub
        color: tile.on ? Theme.nominal : Theme.text
    }
    PanelAction {
        id: body
        anchors.fill: parent
        anchors.rightMargin: tile.drill ? 20 : 0
        label: qsTr("Toggle %1").arg(tile.label)
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onActivated: tile.toggled()
    }
    Item {
        visible: tile.drill
        anchors.right: parent.right
        width: 20; height: parent.height
        Rectangle { width: 1; height: parent.height - 12; anchors.verticalCenter: parent.verticalCenter; color: Theme.hairline }
        BentoLabel {
            anchors.centerIn: parent
            text: "›"
            font.pixelSize: Theme.sizeLg
            color: drillHit.containsMouse ? Theme.text : Theme.textSecondary
        }
        PanelAction {
            id: drillHit
            anchors.fill: parent
            label: qsTr("Open %1").arg(tile.label)
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onActivated: tile.drilled()
        }
    }
}
