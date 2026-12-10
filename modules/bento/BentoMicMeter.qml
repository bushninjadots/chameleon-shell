import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.components
import qs.services

ColumnLayout {
    id: mic
    property bool testing: false
    property real level: 0
    property string error: ""
    readonly property string sourceName: AudioService.source?.name ?? ""
    visible: sourceName.length > 0
    onSourceNameChanged: { testing = false; level = 0 }
    onEnabledChanged: if (!enabled) testing = false
    Connections {
        target: AudioService
        function onMicMutedChanged() { if (AudioService.micMuted) mic.testing = false }
    }

    TacticalToggle {
        settingsRow: true
        Layout.fillWidth: true
        label: qsTr("MIC")
        labelOff: qsTr("MUTED")
        checked: !AudioService.micMuted
        onToggled: AudioService.toggleMicMute()
    }

    TacticalToggle {
        settingsRow: true
        Layout.fillWidth: true
        label: qsTr("TEST MIC")
        enabled: !AudioService.micMuted
        checked: mic.testing
        onToggled: on => { mic.error = ""; mic.testing = on }
    }

    SegmentedMeter {
        visible: mic.testing && !AudioService.micMuted
        Layout.fillWidth: true
        value: mic.level
    }
    BentoFault { message: mic.error }

    Process {
        command: ["python3", Quickshell.shellDir + "/tools/bento-mic-level.py", mic.sourceName]
        running: mic.visible && mic.enabled && mic.testing && !AudioService.micMuted
        stdout: SplitParser { onRead: line => mic.level = Number(line) || 0 }
        onExited: code => {
            if (mic.visible && mic.enabled && mic.testing && !AudioService.micMuted) {
                mic.testing = false
                mic.error = qsTr("Could not read the microphone level. Check that the microphone is connected, then test again.")
            }
            mic.level = 0
        }
    }
}
