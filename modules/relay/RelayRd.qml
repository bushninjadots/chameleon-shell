import QtQuick
import qs.services

// RelayRd — one readout block on the right wing (sandbox .rl-rd): micro label over a value, hairline divider on its
// left, label turns accent on hover, projects its holo card (cardKey) on hover or keyboard focus. Optional click
// (Tab reachable either way; Return / Space / click when clickable). stacked: the vertical rail's form, divider on top.
Item {
    id: root

    required property var host
    property string label: ""
    property string cardKey: ""
    property bool divider: true
    property bool clickable: false
    property bool stacked: false
    property string accessibleName: label
    default property alias content: col.data
    signal clicked()

    readonly property bool hot: mouse.containsMouse || activeFocus
    implicitWidth: stacked ? col.implicitWidth : col.implicitWidth + 28
    implicitHeight: stacked ? col.implicitHeight + 16 : Math.max(40, col.implicitHeight)

    activeFocusOnTab: true
    Accessible.role: root.clickable ? Accessible.Button : Accessible.StaticText
    Accessible.name: root.accessibleName
    Accessible.onPressAction: if (root.clickable) root.clicked()
    Keys.onReturnPressed: if (root.clickable) root.clicked()
    Keys.onEnterPressed: if (root.clickable) root.clicked()
    Keys.onSpacePressed: if (root.clickable) root.clicked()
    onActiveFocusChanged: if (cardKey) activeFocus ? host.showCard(cardKey, root) : host.hideCard()

    Rectangle {
        visible: root.divider
        x: 0; y: root.stacked ? 0 : 2
        width: root.stacked ? root.width : 1
        height: root.stacked ? 1 : root.height - 8
        color: root.host.dimInk
    }
    Column {
        id: col
        x: root.stacked ? 0 : 14
        y: root.stacked ? 8 : 0
        spacing: 4
        RelayMicro {
            text: root.label
            color: root.hot ? root.host.onInk : Theme.muted
        }
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: root.clickable ? Qt.PointingHandCursor : Qt.ArrowCursor
        acceptedButtons: root.clickable ? Qt.LeftButton : Qt.NoButton
        onClicked: root.clicked()
        onContainsMouseChanged: if (root.cardKey) containsMouse ? root.host.showCard(root.cardKey, root) : root.host.hideCard()
    }
}
