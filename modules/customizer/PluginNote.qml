import QtQuick
import Quickshell.Io
import qs.services

// PluginNote — says so when a Hyprland plugin a card controls is not installed (its settings are then saved but do nothing).
CustomizerNote {
    id: note
    property string plugin: ""
    property var paths: []          // the plugin counts as installed when one of these files exists
    property bool missing: false
    visible: note.missing
    color: Theme.warning
    text: qsTr("[!] %1 is not installed, so these settings are saved but do nothing yet.").arg(note.plugin)

    Process {
        running: note.paths.length > 0
        command: ["test"].concat(note.paths.map(p => ["-f", p]).reduce((all, one) => all.concat(all.length ? ["-o"] : [], one), []))
        onExited: code => note.missing = code !== 0
    }
}
