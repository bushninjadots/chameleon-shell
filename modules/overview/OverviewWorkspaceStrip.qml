import QtQuick
import QtQuick.Layouts
import qs.services

// Five compact workspace pills along the island's outer edge plus a secondary + NEW action.
Item {
    id: root
    property int activeId: 1
    property var workspaces: []
    signal workspaceSelected(int id)
    signal newWorkspaceRequested()
    implicitHeight: 34

    Rectangle {
        x: 0; y: 0
        width: parent.width; height: 1
        color: Theme.hairline
        opacity: 0.4
    }

    RowLayout {
        anchors { left: parent.left; right: parent.right; top: parent.top; topMargin: Theme.spaceMd }
        height: 26
        spacing: Theme.spaceMd

        Repeater {
            model: root.workspaces
            delegate: Item {
                id: stripCell
                required property var modelData
                readonly property int wsId: modelData.id
                readonly property bool current: wsId === root.activeId
                Layout.fillWidth: true
                Layout.preferredHeight: 26
                activeFocusOnTab: true
                Accessible.role: Accessible.Button
                Accessible.name: qsTr("Workspace %1%2").arg(wsId).arg(current ? qsTr(", current") : "")
                Accessible.onPressAction: root.workspaceSelected(wsId)
                Keys.onReturnPressed: root.workspaceSelected(wsId)
                Keys.onSpacePressed: root.workspaceSelected(wsId)

                Rectangle {
                    id: cellBg
                    anchors.fill: parent
                    radius: Theme.radiusLg
                    color: stripCell.current
                        ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, cellMouse.containsMouse ? 0.24 : 0.16)
                        : (cellMouse.containsMouse || stripCell.activeFocus) ? Theme.elevated
                        : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.04)
                    border.width: 1
                    border.color: (stripCell.current || stripCell.activeFocus) ? Theme.signal
                        : cellMouse.containsMouse ? Theme.hairline
                        : Qt.rgba(Theme.hairline.r, Theme.hairline.g, Theme.hairline.b, 0.55)
                    Behavior on color { ColorAnimation { duration: Theme.animMs(120) } }
                    Behavior on border.color { ColorAnimation { duration: Theme.animMs(120) } }
                }
                Text {
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: stripCell.current ? -1 : 0
                    text: String(stripCell.wsId)
                    color: stripCell.current ? Theme.signalInk
                        : cellMouse.containsMouse ? Theme.text : Theme.textSecondary
                    font.family: Theme.fontMono
                    font.pixelSize: Theme.sizeSm
                    font.weight: stripCell.current ? Font.Bold : Font.DemiBold
                }
                Rectangle {
                    visible: stripCell.current
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: Theme.spaceXxs
                    width: 16; height: 2; radius: 1
                    color: Theme.signal
                }
                MouseArea {
                    id: cellMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.workspaceSelected(stripCell.wsId)
                }
            }
        }

        Rectangle {
            id: newBtn
            Layout.preferredWidth: 64
            Layout.preferredHeight: 26
            radius: Theme.radiusLg
            color: (newMouse.containsMouse || newBtn.activeFocus) ? Theme.elevated : Theme.surface
            border.width: 1
            border.color: newBtn.activeFocus ? Theme.signal : Theme.hairline
            Behavior on color { ColorAnimation { duration: Theme.animMs(120) } }
            Accessible.role: Accessible.Button
            Accessible.name: qsTr("Create a new workspace")
            Accessible.onPressAction: root.newWorkspaceRequested()
            activeFocusOnTab: true
            Keys.onReturnPressed: root.newWorkspaceRequested()
            Keys.onSpacePressed: root.newWorkspaceRequested()
            Text {
                anchors.centerIn: parent
                text: qsTr("+ NEW")
                color: newMouse.containsMouse ? Theme.text : Theme.textSecondary
                font.family: Theme.fontMono
                font.pixelSize: Theme.sizeSm
                font.weight: Font.DemiBold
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
