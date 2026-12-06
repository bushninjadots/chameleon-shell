import QtQuick
import qs.services

// Five compact workspace bars on the island's outer edge.
Item {
    id: root
    property int activeId: 1
    property var workspaces: []
    signal workspaceSelected(int id)
    signal newWorkspaceRequested()
    implicitHeight: 26

    Row {
        anchors.fill: parent
        spacing: 4
        Repeater {
            model: root.workspaces
            delegate: Item {
                required property var modelData
                width: Math.max(12, (root.width - 44 - 5 * 4) / 5)
                height: root.height
                readonly property int wsId: modelData.id
                activeFocusOnTab: true
                Accessible.role: Accessible.Button
                Accessible.name: qsTr("Workspace %1%2").arg(wsId).arg(wsId === root.activeId ? qsTr(", current") : "")
                Accessible.onPressAction: root.workspaceSelected(wsId)
                Keys.onReturnPressed: root.workspaceSelected(wsId)
                Keys.onSpacePressed: root.workspaceSelected(wsId)
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 1
                    width: parent.width - 4
                    height: 3
                    radius: 2
                    color: parent.wsId === root.activeId ? Theme.signal : Theme.hairline
                }
                Text {
                    anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom }
                    text: String(parent.wsId)
                    color: parent.wsId === root.activeId ? Theme.signal : Theme.muted
                    font.family: Theme.fontMono
                    font.pixelSize: Theme.sizeXs
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.workspaceSelected(parent.wsId)
                }
            }
        }
        Rectangle {
            width: 44
            height: root.height
            radius: 4
            color: newMouse.containsMouse ? Theme.elevated : Theme.surface
            border.width: 1
            border.color: Theme.hairline
            Accessible.role: Accessible.Button
            Accessible.name: qsTr("Create a new workspace")
            Accessible.onPressAction: root.newWorkspaceRequested()
            activeFocusOnTab: true
            Keys.onReturnPressed: root.newWorkspaceRequested()
            Keys.onSpacePressed: root.newWorkspaceRequested()
            Text {
                anchors.centerIn: parent
                text: "+ NEW"
                color: Theme.text
                font.family: Theme.fontMono
                font.pixelSize: Theme.sizeXs
            }
            MouseArea {
                id: newMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.newWorkspaceRequested()
            }
        }
    }
}
