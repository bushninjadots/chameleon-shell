pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import Quickshell

// StateFolderCard — SYSTEM › ABOUT: where live state is written, save errors and retry.
CustomizerCard {
    title: "State folder"
    open: Object.keys(ShellState.saveErrors).length > 0
    badge: Object.keys(ShellState.saveErrors).length ? "Write failed" : ShellState.pendingWrites ? "Saving" : "JSON"
    description: "The shell keeps your settings in this folder. Copy it as a backup, but change values here in Settings or in Tokens JSON above, not in the files."
    CustomizerLabel { Layout.fillWidth: true; text: ShellState.dir; color: Theme.textSecondary; font.family: Theme.fontMono; font.pixelSize: Theme.sizeText; wrapMode: Text.WrapAnywhere }
    CustomizerLabel {
        visible: Object.keys(ShellState.saveErrors).length > 0
        Layout.fillWidth: true; wrapMode: Text.Wrap
        color: Theme.warning; font.pixelSize: Theme.sizeText
        text: qsTr("Unsaved settings: %1. Your live changes are retained; check folder permissions and free space.").arg(Object.keys(ShellState.saveErrors).join(", "))
    }
    CustomizerChoice {
        visible: Object.keys(ShellState.saveErrors).length > 0
        text: qsTr("Retry saving"); hint: qsTr("Retry writing unsaved settings to disk")
        onPicked: ShellState.retryFailedSaves()
    }
    CustomizerChoice { text: "Open folder"; hint: "Open the state folder in your file manager"; onPicked: AppCatalog.open(ShellState.dir) }
}
