pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import Quickshell

// StateFolderCard — SYSTEM › ADVANCED: where live state is written, save errors and retry.
CustomizerCard {
    title: "State folder"
    badge: Object.keys(ShellState.saveErrors).length ? "WRITE FAILED" : ShellState.pendingWrites ? "SAVING" : "JSON"
    description: "Live state is written here by the shell. Read it, back it up; change values from SYS.CFG or Tokens JSON."
    CustomizerLabel { Layout.fillWidth: true; text: ShellState.dir; color: Theme.textSecondary; font.family: Theme.fontMono; font.pixelSize: Theme.sizeRead; wrapMode: Text.WrapAnywhere }
    CustomizerLabel {
        visible: Object.keys(ShellState.saveErrors).length > 0
        Layout.fillWidth: true; wrapMode: Text.Wrap
        color: Theme.warning; font.pixelSize: Theme.sizeRead
        text: qsTr("Unsaved settings: %1. Your live changes are retained; check folder permissions and free space.").arg(Object.keys(ShellState.saveErrors).join(", "))
    }
    CustomizerChoice {
        visible: Object.keys(ShellState.saveErrors).length > 0
        text: qsTr("RETRY SAVING"); hint: qsTr("Retry writing unsaved settings to disk")
        onPicked: ShellState.retryFailedSaves()
    }
    CustomizerChoice { text: "OPEN FOLDER"; hint: "Open the state folder in your file manager"; onPicked: Quickshell.execDetached(["xdg-open", ShellState.dir]) }
}
