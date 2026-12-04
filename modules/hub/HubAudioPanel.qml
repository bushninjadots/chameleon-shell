pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.modules.mixer
import qs.modules.bento

// HubAudioPanel — the Control Hub's sound panel (Ui.controlHubView "audio"), the same pieces as Bento's audio view:
// output + input volume and mute, per-app streams (modules/mixer/MixerStreamList, reused as-is) and the output /
// input device pickers (BentoSinkList). Host contract for MixerStreamList: this item is its `drawer` (cockpit =
// no stripes on the stream sliders, noteDragging is a no-op here).
HubSection {
    id: audio
    required property var host
    readonly property string panelKind: "audio"
    readonly property bool cockpit: false
    function noteDragging(dragging) {}

    readonly property var source: AudioService.source
    readonly property real micVolume: audio.source && audio.source.audio && !isNaN(audio.source.audio.volume) ? audio.source.audio.volume : 0

    faultline: audio.host.faultline
    title: qsTr("Sound")

    Item { width: 1; height: 8 }
    Item {
        width: parent.width
        height: 30
        HubLevel {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - outMute.width - 10
            icon: AudioService.muted ? "volMute" : "vol"
            title: qsTr("Output")
            value: AudioService.volume
            enabled: !!AudioService.sink
            onMoved: v => AudioService.setVolume(v)
        }
        HubButton {
            id: outMute
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: 84
            text: AudioService.muted ? qsTr("Unmute") : qsTr("Mute")
            label: AudioService.muted ? qsTr("Unmute output") : qsTr("Mute output")
            pixelSize: Theme.sizeMd
            enabled: !!AudioService.sink
            onClicked: AudioService.toggleMute()
        }
    }
    Item {
        width: parent.width
        height: 30
        visible: !!audio.source
        HubLevel {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - micMute.width - 10
            icon: "mic"
            title: qsTr("Input")
            value: audio.micVolume
            onMoved: v => AudioService.setNodeVolume(audio.source, v)
        }
        HubButton {
            id: micMute
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: 84
            text: AudioService.micMuted ? qsTr("Unmute") : qsTr("Mute")
            label: AudioService.micMuted ? qsTr("Unmute microphone") : qsTr("Mute microphone")
            pixelSize: Theme.sizeMd
            onClicked: AudioService.toggleMicMute()
        }
    }
    HubFault { width: parent.width; message: AudioService.sink ? "" : qsTr("No output device") }
    Item { width: 1; height: 12 }
    MixerSectionHeader {
        width: parent.width
        title: qsTr("APPS")
        meta: qsTr("%1 STREAMS").arg(AudioService.streams.length)
    }
    Item { width: 1; height: 4 }
    MixerStreamList { width: parent.width; drawer: audio }
    Item { width: 1; height: 12 }
    BentoSinkList { width: parent.width }
    Item { width: 1; height: 10 }
    BentoSinkList { width: parent.width; input: true }
}
