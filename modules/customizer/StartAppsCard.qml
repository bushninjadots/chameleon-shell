pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.components

// StartAppsCard — SYSTEM › START & MOUSE: the apps that open by themselves after you log in (StartAppsService).
CustomizerCard {
    id: card
    property string query: ""
    readonly property var ids: StartAppsService.ids
    title: qsTr("Apps that start with the computer")
    searchWords: "autostart startup login boot launch automatically open apps"
    badge: ids.length ? qsTr("%1 apps").arg(ids.length) : qsTr("None")
    description: qsTr("They open once after you log in. If your Hyprland settings start one of them too, it opens twice.")
    readonly property var found: {
        const q = query.trim().toLowerCase()
        if (!q) return []
        return (DesktopEntries.applications.values || []).filter(e => e && !e.noDisplay && e.id && e.name && !StartAppsService.has(e.id) && (e.name.toLowerCase().includes(q) || e.id.toLowerCase().includes(q)))
            .sort((a, b) => Number(b.name.toLowerCase().startsWith(q)) - Number(a.name.toLowerCase().startsWith(q)) || a.name.localeCompare(b.name)).slice(0, 8)
    }
    function take(id) { StartAppsService.add(id); query = ""; field.text = ""; field.forceActiveFocus() }

    Repeater {
        model: card.ids
        RowLayout {
            id: row
            required property string modelData
            readonly property string label: AppCatalog.labelFor(modelData)
            Layout.fillWidth: true; spacing: 8
            Image { Layout.preferredWidth: 20; Layout.preferredHeight: 20; sourceSize: Qt.size(40, 40); source: AppCatalog.iconFor(row.modelData); Accessible.ignored: true }
            CustomizerLabel { Layout.fillWidth: true; elide: Text.ElideRight; text: AppCatalog.entryFor(row.modelData) ? row.label : qsTr("%1 (not installed)").arg(row.modelData); color: Theme.text; font.pixelSize: Theme.sizeText }
            CustomizerChoice { text: qsTr("Remove"); hint: qsTr("Do not start %1 any more").arg(row.label); Layout.fillWidth: false; Layout.preferredWidth: Math.max(64, captionWidth + 16); implicitHeight: 26; onPicked: StartAppsService.remove(row.modelData) }
        }
    }
    Rectangle {
        id: box
        visible: card.ids.length < StartAppsService.most
        Component.onCompleted: Ui.registerSettingsControl(box, "text", qsTr("Add an app to start"))
        Component.onDestruction: Ui.unregisterSettingsEntry(box)
        Layout.fillWidth: true
        implicitHeight: Math.max(28, field.implicitHeight + 10)
        radius: Theme.corner(4); color: Theme.base
        border.width: 1; border.color: field.activeFocus ? Theme.signal : Theme.outline
        TextInput {
            id: field
            anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
            verticalAlignment: TextInput.AlignVCenter
            color: Theme.text; selectionColor: Theme.signal; selectedTextColor: Theme.base
            font { family: Theme.font; features: Theme.fontFeatures; pixelSize: Theme.sizeText }
            clip: true; activeFocusOnTab: true
            onTextEdited: card.query = text
            onAccepted: if (card.found.length > 0) card.take(card.found[0].id)
            Accessible.role: Accessible.EditableText
            Accessible.name: qsTr("Add an app to start")
            Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: field.text.length === 0
                text: qsTr("Type the name of an app to add it")
                color: Theme.textSecondary
                font { family: Theme.font; features: Theme.fontFeatures; pixelSize: Theme.sizeText }
            }
        }
    }
    Flow {
        visible: card.query.trim().length > 0
        Layout.fillWidth: true
        spacing: 4
        Repeater {
            model: card.found
            CustomizerChoice {
                required property var modelData
                text: "+ " + modelData.name
                hint: modelData.comment || modelData.id
                implicitWidth: Math.max(60, captionWidth + 14); implicitHeight: 26
                onPicked: card.take(modelData.id)
            }
        }
        CustomizerLabel { visible: card.found.length === 0; text: qsTr("No app with that name."); color: Theme.textSecondary; font.pixelSize: Theme.sizeText }
    }
}
