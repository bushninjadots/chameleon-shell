import QtQuick
import qs.services
import qs.components
import "SettingsIndex.js" as SettingsIndex

// SettingsSearchField — the Ctrl+K field in SYS.CFG. Writes Ui.settingsQuery; SettingsSearchPopup
// reads it. Anchored explicitly (no RowLayout) so dynamic ^K / clear ✕ visibility never shifts items.
Rectangle {
    id: root
    property bool compact: false
    implicitHeight: root.compact ? 28 : 26
    radius: Theme.corner(6)
    color: Theme.base
    border.width: 1
    border.color: input.activeFocus ? Theme.signal : Theme.outline

    property alias text: input.text
    property int indexRevision: 0
    readonly property int matches: Ui.settingsSearchResults.length
    signal accepted()

    function focusInput() { input.forceActiveFocus() }

    Item {
        id: leftSlot
        anchors { left: parent.left; verticalCenter: parent.verticalCenter; leftMargin: 8 }
        height: parent.height
        width: root.compact ? 14 : (fullKbd.visible ? fullKbd.implicitWidth + 14 : 10)

        LineIcon {
            visible: root.compact
            anchors.centerIn: parent
            name: "lens"
            width: 11
            height: 11
            color: input.activeFocus ? Theme.signal : Theme.muted
        }

        Kbd {
            id: fullKbd
            visible: !root.compact && input.text.length === 0
            anchors { left: parent.left; verticalCenter: parent.verticalCenter }
            text: "CTRL+K"
        }

        CustomizerLabel {
            visible: !root.compact
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            text: ">"
            color: Theme.signal
            font.pixelSize: Theme.sizeText
        }
    }

    Item {
        id: rightSlot
        anchors { right: parent.right; verticalCenter: parent.verticalCenter; rightMargin: 8 }
        height: parent.height
        width: input.text.length > 0 ? clearLbl.implicitWidth + 4 : (root.compact ? compactKbd.implicitWidth : 0)

        Kbd {
            id: compactKbd
            visible: root.compact && input.text.length === 0
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            text: "^K"
        }

        CustomizerLabel {
            id: clearLbl
            visible: input.text.length > 0
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            text: "✕"
            color: Theme.textSecondary
            font.pixelSize: Theme.sizeText
            MouseArea {
                anchors.fill: parent
                anchors.margins: -6
                cursorShape: Qt.PointingHandCursor
                Accessible.role: Accessible.Button
                Accessible.name: qsTr("Clear search")
                Accessible.onPressAction: { Ui.settingsQuery = ""; Ui.settingsIndex = 0; input.forceActiveFocus() }
                onClicked: { Ui.settingsQuery = ""; Ui.settingsIndex = 0; Ui.settingsSearchError = ""; input.forceActiveFocus() }
            }
        }
    }

    TextInput {
        id: input
        anchors { left: leftSlot.right; right: rightSlot.left; verticalCenter: parent.verticalCenter; leftMargin: 6; rightMargin: 6 }
        color: Theme.text
        selectionColor: Theme.signal
        selectedTextColor: Theme.base
        font.family: Theme.font
        font.features: Theme.fontFeatures
        font.pixelSize: root.compact ? Theme.sizeText : Theme.sizeText
        clip: true
        activeFocusOnTab: true
        Accessible.role: Accessible.EditableText
        Accessible.name: qsTr("Search settings")
        text: Ui.settingsQuery
        maximumLength: 256
        onTextEdited: { Ui.settingsQuery = text; Ui.settingsIndex = 0; Ui.settingsSearchError = "" }

        Keys.onDownPressed: (event) => { if (root.matches > 0) { Ui.settingsIndex = (Ui.settingsIndex + 1) % root.matches; event.accepted = true } }
        Keys.onUpPressed: (event) => { if (root.matches > 0) { Ui.settingsIndex = ((Ui.settingsIndex % root.matches) + root.matches - 1) % root.matches; event.accepted = true } }
        Keys.onReturnPressed: (event) => { if (root.matches > 0) { root.accepted(); event.accepted = true } }
        Keys.onEnterPressed: (event) => { if (root.matches > 0) { root.accepted(); event.accepted = true } }
        Keys.onEscapePressed: (event) => {
            if (input.text.length > 0) { Ui.settingsQuery = ""; Ui.settingsIndex = 0; event.accepted = true }
            else { Ui.settingsOpen = false; event.accepted = true }
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: input.text.length === 0
            text: root.compact ? qsTr("Search…") : qsTr("Search settings…")
            color: Theme.textSecondary
            font.family: Theme.font
            font.features: Theme.fontFeatures
            font.pixelSize: root.compact ? Theme.sizeText : Theme.sizeText
        }
    }
}
