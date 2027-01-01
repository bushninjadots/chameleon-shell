import QtQuick
import QtQuick.Layouts
import qs.services

// ShortcutsCard — SYSTEM › ABOUT: the ways to what lives in the Command Deck, so search finds them from here too.
CustomizerCard {
    title: qsTr("Keyboard shortcuts and updates")
    searchWords: "keyboard shortcuts keys keybinds hotkeys update upgrade version new language english translate"
    description: qsTr("The Command Deck lists every keyboard shortcut and lets you change it. Update gets the newest Chameleon and starts it again. Chameleon speaks English only for now.")
    RowLayout {
        Layout.fillWidth: true; spacing: 6
        CustomizerChoice { text: qsTr("Keyboard shortcuts"); hint: qsTr("Opens the Command Deck on your keys"); onPicked: { Ui.settingsOpen = false; Ui.openDeck("KEYS", "") } }
        CustomizerChoice { text: qsTr("Update Chameleon"); hint: qsTr("Opens the Command Deck on Update Chameleon; press Enter there to start"); onPicked: { Ui.settingsOpen = false; Ui.openDeck("COMMANDS", "Update Chameleon") } }
    }
}
