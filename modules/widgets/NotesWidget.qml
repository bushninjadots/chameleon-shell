pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// NotesWidget — Arrival Monolith desktop to-do / scratchpad widget with 1-click completion toggle and zero idle timers.
ColumnLayout {
    id: root
    property QtObject widgetInk: Theme
    property color accentPrimary: Theme.contrastFloor(Theme.prismPrimary)
    spacing: 6

    readonly property var rows: (NotesService.items || [])
        .filter(n => n && !n.done && (n.kind === "todo" || n.kind === "scratch"))
        .slice(0, 5)
    readonly property int openCount: (NotesService.items || [])
        .filter(n => n && !n.done && (n.kind === "todo" || n.kind === "scratch")).length

    RowLayout {
        Layout.fillWidth: true
        spacing: 6
        Text {
            text: qsTr("TODAY · NOTES")
            color: root.widgetInk.muted
            font { family: Theme.fontMono; pixelSize: Theme.sizeXs; weight: Font.Bold; letterSpacing: 1.0 }
        }
        Text {
            visible: root.openCount > 0
            text: String(root.openCount)
            color: root.widgetInk.signal
            font { family: Theme.fontMono; pixelSize: Theme.sizeXs; weight: Font.Bold }
        }
        Item { Layout.fillWidth: true }
        Item {
            Layout.preferredWidth: 22
            Layout.preferredHeight: 22
            Text {
                anchors.centerIn: parent
                text: "↗"
                color: openMa.containsMouse ? root.widgetInk.signal : root.widgetInk.textSecondary
                font { family: Theme.fontMono; pixelSize: Theme.sizeMd; weight: Font.Bold }
            }
            MouseArea {
                id: openMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                Accessible.role: Accessible.Button
                Accessible.name: qsTr("Open Notes Side")
                Accessible.onPressAction: Ui.notesSideOpen = true
                onClicked: Ui.notesSideOpen = true
            }
        }
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 1
        color: Qt.rgba(root.widgetInk.text.r, root.widgetInk.text.g, root.widgetInk.text.b, 0.14)
    }

    Text {
        visible: root.rows.length === 0
        Layout.fillWidth: true
        Layout.fillHeight: true
        verticalAlignment: Text.AlignVCenter
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        text: qsTr("Desk clear · Super+T to capture")
        color: root.widgetInk.textSecondary
        font { family: Theme.fontMono; pixelSize: Theme.sizeSm }
    }

    Repeater {
        model: root.rows
        delegate: Item {
            id: rowItem
            required property var modelData
            Layout.fillWidth: true
            Layout.preferredHeight: 24

            InkPointerReaction { z: 0; radius: 5; showRail: false }

            Rectangle {
                anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                width: 2; height: 12; radius: 1
                color: rowItem.modelData.pinned ? root.widgetInk.signal : root.accentPrimary
                opacity: rowItem.modelData.pinned ? 1.0 : 0.55
            }

            RowLayout {
                anchors { fill: parent; leftMargin: 8; rightMargin: 4 }
                spacing: 6
                Text {
                    text: rowItem.modelData.done ? "✓" : "○"
                    color: rowMa.containsMouse ? root.widgetInk.signal : root.widgetInk.textSecondary
                    font { family: Theme.fontMono; pixelSize: Theme.sizeSm }
                }
                Text {
                    Layout.fillWidth: true
                    text: rowItem.modelData.text || ""
                    color: root.widgetInk.text
                    elide: Text.ElideRight
                    font { family: Theme.fontMono; pixelSize: Theme.sizeSm }
                }
                Text {
                    visible: !!rowItem.modelData.day
                    text: String(rowItem.modelData.day || "").slice(5)
                    color: root.widgetInk.muted
                    font { family: Theme.fontMono; pixelSize: Theme.sizeXs }
                }
            }

            MouseArea {
                id: rowMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                Accessible.role: Accessible.CheckBox
                Accessible.name: rowItem.modelData.text || qsTr("Note item")
                Accessible.checked: rowItem.modelData.done === true
                Accessible.onPressAction: NotesService.toggleDone(rowItem.modelData.id)
                onClicked: NotesService.toggleDone(rowItem.modelData.id)
            }
        }
    }

    Item { Layout.fillHeight: true; visible: root.rows.length > 0 }
}
