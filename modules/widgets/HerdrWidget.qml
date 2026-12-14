pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// HerdrWidget — Arrival Monolith desktop agent pulse widget with refcounted HerdrService demand.
ColumnLayout {
    id: root
    spacing: 6

    UsersDemand { service: HerdrService; active: root.visible }

    readonly property var spaces: (HerdrService.workspaces || []).slice(0, 3)

    function toneOf(st) {
        return st === "needs" ? Theme.signal : st === "fault" ? Theme.warning : st === "working" ? Theme.nominal : Theme.muted
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 6
        Text {
            text: qsTr("AGENTS")
            color: Theme.muted
            font { family: Theme.fontMono; pixelSize: Theme.sizeXs; weight: Font.Bold; letterSpacing: 1.0 }
        }
        Item { Layout.fillWidth: true }
        Text {
            text: qsTr("%1 WAIT · %2 WORK · %3 DONE").arg(HerdrService.needsYouCount).arg(HerdrService.workingCount).arg(HerdrService.doneCount)
            color: HerdrService.needsYouCount > 0 ? Theme.signal : Theme.textSecondary
            font { family: Theme.fontMono; pixelSize: Theme.sizeXs; weight: Font.Bold }
        }
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 1
        color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.14)
    }

    Text {
        visible: root.spaces.length === 0
        Layout.fillWidth: true
        Layout.fillHeight: true
        verticalAlignment: Text.AlignVCenter
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        text: HerdrService.available ? qsTr("Herdr idle · No active workspaces") : qsTr("Herdr offline · Start herdr-app")
        color: Theme.textSecondary
        font { family: Theme.fontMono; pixelSize: Theme.sizeSm }
    }

    Repeater {
        model: root.spaces
        delegate: Item {
            id: spRow
            required property var modelData
            readonly property var topAgent: modelData.top || ({})
            readonly property string st: modelData.state || topAgent.state || "idle"
            readonly property color ink: root.toneOf(st)
            Layout.fillWidth: true
            Layout.preferredHeight: 30

            InkPointerReaction { z: 0; radius: 5; showRail: false }

            Rectangle {
                anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                width: 2; height: 18; radius: 1; color: spRow.ink
            }

            RowLayout {
                anchors { fill: parent; leftMargin: 8; rightMargin: 4 }
                spacing: 6
                Rectangle {
                    width: 6; height: 6; radius: 3; color: spRow.ink
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1
                    Text {
                        Layout.fillWidth: true
                        text: spRow.modelData.name || qsTr("Workspace")
                        color: Theme.text; elide: Text.ElideRight
                        font { family: Theme.fontMono; pixelSize: Theme.sizeSm; weight: Font.DemiBold }
                    }
                    Text {
                        Layout.fillWidth: true
                        text: spRow.topAgent.title || spRow.topAgent.appName || spRow.st
                        color: Theme.textSecondary; elide: Text.ElideRight
                        font { family: Theme.fontMono; pixelSize: Theme.sizeXs }
                    }
                }
                Text {
                    text: spRow.st === "needs" || spRow.st === "fault"
                        ? HerdrService.fmtWait(spRow.topAgent.waitS || 0) : (spRow.topAgent.ageText || "")
                    color: spRow.ink
                    font { family: Theme.fontMono; pixelSize: Theme.sizeXs }
                }
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: spRow.topAgent.address ? Qt.PointingHandCursor : Qt.ArrowCursor
                Accessible.role: Accessible.Button
                Accessible.name: qsTr("Jump to %1 workspace").arg(spRow.modelData.name || "agent")
                Accessible.onPressAction: if (spRow.topAgent.address) HerdrService.jumpToAgent(spRow.topAgent.address, false)
                onClicked: if (spRow.topAgent.address) HerdrService.jumpToAgent(spRow.topAgent.address, false)
            }
        }
    }

    Item { Layout.fillHeight: true; visible: root.spaces.length > 0 }
}
