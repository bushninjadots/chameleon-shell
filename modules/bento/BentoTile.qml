import QtQuick
import qs.services
import qs.components

// BentoTile — separate toggle and detail targets with one focus stop per action.
// ON = Theme.nominal sub-label; keyboard focus = Theme.signal bracket; flat at rest.
Item {
    id: tile
    property string label: ""
    property string sub: ""
    property bool on: false
    property bool drill: false
    property bool busy: false
    property bool canToggle: true
    property bool checkable: true
    readonly property alias bodyAction: body
    readonly property alias detailsAction: drillHit
    signal toggled()
    signal drilled()

    implicitHeight: 40

    Rectangle {
        anchors.fill: parent
        color: body.containsMouse ? Theme.elevated : (tile.on ? Theme.surface : "transparent")
        border.width: 1
        border.color: Theme.hairline
        Behavior on color { ColorAnimation { duration: Theme.animMs(110) } }
    }
    BentoLabel {
        x: 7; y: 6
        width: body.width - 12
        text: tile.label
        font.pixelSize: Theme.sizeMd
        color: Theme.textSecondary
    }
    BentoLabel {
        x: 7; y: 20
        width: body.width - 12
        text: tile.busy ? qsTr("WORKING") : tile.sub
        color: tile.on ? Theme.nominalInk : Theme.text
    }
    PanelAction {
        id: body
        anchors.fill: parent
        anchors.rightMargin: tile.drill ? detail.width : 0
        label: tile.label
        enabled: tile.canToggle && !tile.busy
        Accessible.role: tile.checkable ? Accessible.CheckBox : Accessible.Button
        Accessible.checked: tile.checkable && tile.on
        Accessible.description: tile.busy ? qsTr("Changing state") : tile.sub
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onActivated: tile.toggled()
    }
    Item {
        id: detail
        visible: tile.drill
        anchors.right: parent.right
        width: 48; height: parent.height
        Rectangle { width: 1; height: parent.height - 12; anchors.verticalCenter: parent.verticalCenter; color: Theme.hairline }
        BentoLabel {
            anchors.centerIn: parent
            text: qsTr("OPEN ›")
            font.pixelSize: Theme.sizeSm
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
