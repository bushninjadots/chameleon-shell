pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

ColumnLayout {
    id: root
    property QtObject widgetInk: Theme
    spacing: 5

    UsersDemand { service: HerdrService; active: root.visible }

    // Honor the machine filter, including idle terminals. Keep focus targets
    // stationary when the service reorders workspaces by urgency.
    readonly property var rows: {
        const list = []
        if (HerdrService.available) {
            for (const space of HerdrService.allWorkspaces)
                list.push(...space.agents)
        }
        return list.sort((a, b) => a.address.localeCompare(b.address))
    }

    RowLayout {
        Layout.fillWidth: true
        Text {
            text: qsTr("AGENTS · %1").arg(root.rows.length)
            color: root.widgetInk.text
            font { family: Theme.fontMono; pixelSize: Theme.sizeSm; weight: Font.Bold }
        }
        Item { Layout.fillWidth: true }
        Text {
            visible: root.rows.length > 0
            text: qsTr("%1 WORKING · %2 DONE").arg(HerdrService.workingCount).arg(HerdrService.doneCount)
            color: root.widgetInk.textSecondary
            font { family: Theme.fontMono; pixelSize: Theme.sizeXs }
        }
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 1
        color: Theme.hairline
    }

    Text {
        visible: root.rows.length === 0
        Layout.fillWidth: true
        Layout.fillHeight: true
        verticalAlignment: Text.AlignVCenter
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        text: HerdrService.available ? qsTr("No live agents") : qsTr("Herdr offline · Start herdr-app")
        color: root.widgetInk.textSecondary
        font { family: Theme.fontMono; pixelSize: Theme.sizeSm }
    }

    ListView {
        id: listView
        Layout.fillWidth: true
        Layout.fillHeight: true
        visible: count > 0
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        // Updating elapsed time must not recreate delegates or reset scrolling.
        model: root.rows.length
        delegate: Item {
            id: row
            required property int index
            readonly property var agent: root.rows[index] || ({})
            readonly property string status: agent.state || ""
            readonly property string label: status === "fault" ? qsTr("[!] ERROR")
                : status === "needs" ? qsTr("WAITING") : status === "working" ? qsTr("WORKING")
                : status === "done" ? qsTr("DONE") : qsTr("IDLE")
            readonly property color ink: status === "fault" ? root.widgetInk.warning
                : status === "working" ? root.widgetInk.nominal : status === "needs" ? root.widgetInk.signal : root.widgetInk.textSecondary
            width: listView.width
            height: 30

            InkPointerReaction { z: 0; radius: 5; showRail: false }
            RowLayout {
                anchors { fill: parent; leftMargin: 4; rightMargin: 4 }
                spacing: 6
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    Text {
                        Layout.fillWidth: true
                        text: row.agent.appName || ""
                        color: root.widgetInk.text
                        elide: Text.ElideRight
                        font { family: Theme.fontMono; pixelSize: Theme.sizeMd; weight: Font.DemiBold }
                    }
                    Text {
                        Layout.fillWidth: true
                        text: (row.agent.address || "") + " · " + (row.agent.spaceName || "")
                        color: root.widgetInk.textSecondary
                        elide: Text.ElideMiddle
                        font { family: Theme.fontMono; pixelSize: Theme.sizeSm }
                    }
                }
                HazardBar {
                    visible: row.status === "fault"
                    variant: "warning"
                    Layout.preferredWidth: 12
                    Layout.preferredHeight: 8
                }
                Text {
                    text: row.label
                    color: row.ink
                    font { family: Theme.fontMono; pixelSize: Theme.sizeSm; weight: Font.Bold }
                }
                Text {
                    Layout.minimumWidth: 28
                    horizontalAlignment: Text.AlignRight
                    text: row.agent.sinceMs > 0 ? HerdrService.fmtWait(row.agent.waitS) : "—"
                    color: root.widgetInk.textSecondary
                    font { family: Theme.fontMono; pixelSize: Theme.sizeSm }
                }
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                property string pressedAddress: ""
                Accessible.role: Accessible.Button
                Accessible.name: qsTr("Focus %1 %2, %3").arg(row.agent.appName || "").arg(row.agent.address || "").arg(row.label)
                Accessible.onPressAction: HerdrService.jumpToAgent(row.agent.address, false)
                onPressed: pressedAddress = row.agent.address
                onClicked: if (pressedAddress === row.agent.address) HerdrService.jumpToAgent(pressedAddress, false)
            }
        }
    }
}
