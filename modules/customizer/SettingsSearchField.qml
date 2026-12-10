import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import "SettingsIndex.js" as SettingsIndex

// SettingsSearchField — the Ctrl+K field at the top of SYS.CFG. Writes Ui.settingsQuery; the results
// panel (SettingsSearchPopup) reads it. Enter asks the panel to jump to the selected row.
Rectangle {
    id: root
    Layout.fillWidth: true
    implicitHeight: 24
    color: Theme.base
    border.width: 1
    border.color: input.activeFocus ? Theme.signal : Theme.hairline

    property alias text: input.text
    readonly property int matches: SettingsIndex.search(Ui.settingsQuery).length
    signal accepted()

    function focusInput() { input.forceActiveFocus() }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 7
        anchors.rightMargin: 7
        spacing: 5

        Kbd {
            visible: input.text.length === 0
            text: "CTRL+K"
        }

        CustomizerLabel { text: ">"; color: Theme.signalInk; font.pixelSize: Theme.sizeRead }

        TextInput {
            id: input
            Layout.fillWidth: true
            color: Theme.text
            selectionColor: Theme.signal
            selectedTextColor: Theme.base
            font.family: Theme.font
            font.features: Theme.fontFeatures
            font.pixelSize: Theme.sizeMd
            clip: true
            activeFocusOnTab: true
            Accessible.role: Accessible.EditableText
            Accessible.name: qsTr("Search settings")
            text: Ui.settingsQuery
            onTextChanged: { Ui.settingsQuery = text; Ui.settingsIndex = 0 }

            Keys.onDownPressed: (event) => { if (root.matches > 0) { Ui.settingsIndex = (Ui.settingsIndex + 1) % root.matches; event.accepted = true } }
            Keys.onUpPressed: (event) => { if (root.matches > 0) { Ui.settingsIndex = (Ui.settingsIndex + root.matches - 1) % root.matches; event.accepted = true } }
            Keys.onReturnPressed: (event) => { if (root.matches > 0) { root.accepted(); event.accepted = true } }
            Keys.onEnterPressed: (event) => { if (root.matches > 0) { root.accepted(); event.accepted = true } }
            Keys.onEscapePressed: (event) => {
                if (input.text.length > 0) { Ui.settingsQuery = ""; event.accepted = true }   // keep the text binding
                else Ui.settingsOpen = false
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: input.text.length === 0
                text: qsTr("SEARCH SETTINGS…")
                color: Theme.textSecondary
                font.family: Theme.font
                font.features: Theme.fontFeatures
                font.pixelSize: Theme.sizeRead
            }
        }

        CustomizerLabel {
            visible: input.text.length > 0
            text: "✕"
            color: Theme.textSecondary
            font.pixelSize: Theme.sizeRead
            MouseArea {
                anchors.fill: parent
                anchors.margins: -5
                cursorShape: Qt.PointingHandCursor
                Accessible.role: Accessible.Button
                Accessible.name: qsTr("Clear search")
                onClicked: { Ui.settingsQuery = ""; input.forceActiveFocus() }
            }
        }
    }
}
