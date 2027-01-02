pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import qs.modules.bento

// NotificationsBody — the bar's messages page (Inkline). The newest six, each with its actions; the full drawer is a click away.
ColumnLayout {
    id: root
    property var popouts: null
    property bool active: true
    property bool cockpit: false
    property real panelW: 380
    readonly property var list: (NotificationService.notifications || []).filter(n => !n.dismissed)
    readonly property string title: qsTr("Messages")
    readonly property string meta: NotificationService.dnd ? qsTr("Do not disturb") : root.list.length > 0 ? qsTr("%1 new").arg(root.list.length) : ""
    readonly property color metaColor: Theme.textSecondary
    spacing: 6

    RowLayout {
        Layout.fillWidth: true
        spacing: 6
        TacticalToggle { settingsRow: true; resetOffered: false; Layout.fillWidth: true; label: qsTr("Do not disturb"); checked: NotificationService.dnd; onToggled: on => NotificationService.setDnd(on) }
        IslandButton { text: qsTr("Clear all"); enabled: root.list.length > 0; onActivated: NotificationService.dismissAll() }
        IslandButton { text: qsTr("Full list"); onActivated: { if (root.popouts) root.popouts.close(); Ui.notificationsOpen = true } }
    }
    BentoLabel {
        visible: root.list.length === 0
        Layout.fillWidth: true; Layout.topMargin: 8
        text: qsTr("No messages.")
        color: Theme.textSecondary; font.pixelSize: Theme.sizeMd
    }
    Repeater {
        model: root.list.slice(0, 6)
        Rectangle {
            id: row
            required property var modelData
            readonly property bool urgent: row.modelData.urgency === "critical"
            Layout.fillWidth: true
            implicitHeight: col.implicitHeight + 12
            radius: Theme.corner(6)
            color: over.hovered ? Theme.elevated : Theme.surface
            border.width: 1; border.color: row.urgent ? Theme.warning : Theme.outline
            readonly property var buttons: (row.modelData.actions || []).filter(a => a.id !== "default")   // "default" is a click on the row
            HoverHandler { id: over }
            PanelAction { anchors.fill: parent; label: qsTr("Open notification: %1").arg(row.modelData.summary || row.modelData.appName); cursorShape: Qt.PointingHandCursor; onActivated: { if (root.popouts) root.popouts.close(); NotificationService.openAndClear(row.modelData.id) } }
            ColumnLayout {
                id: col
                x: 10; y: 6; width: parent.width - 16
                spacing: 2
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    BentoLabel { Layout.fillWidth: true; text: (row.urgent ? "[!] " : "") + (row.modelData.summary || row.modelData.appName); color: row.urgent ? Theme.warning : Theme.text; font.pixelSize: Theme.sizeMd }
                    BentoLabel { text: NotificationService.formatTime(row.modelData.timestamp); color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
                    IslandButton { text: "×"; label: qsTr("Dismiss"); implicitWidth: 24; implicitHeight: 20; onActivated: NotificationService.dismiss(row.modelData.id) }
                }
                Text {
                    visible: text !== ""
                    Layout.fillWidth: true
                    textFormat: Text.PlainText
                    text: row.modelData.body || ""
                    color: Theme.textSecondary
                    font { family: Theme.font; pixelSize: Theme.sizeRead }
                    wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight
                }
                Flow {
                    visible: row.buttons.length > 0
                    Layout.fillWidth: true
                    spacing: 4
                    Repeater {
                        model: row.buttons
                        IslandButton { required property var modelData; text: modelData.label; implicitHeight: 20; onActivated: NotificationService.invokeAction(row.modelData.id, modelData.id) }
                    }
                }
            }
        }
    }
    BentoLabel {
        visible: root.list.length > 6
        text: qsTr("%1 more in the full list").arg(root.list.length - 6)
        color: Theme.textSecondary; font.pixelSize: Theme.sizeRead
    }
}
