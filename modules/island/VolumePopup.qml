pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import qs.modules.mixer
import qs.modules.bento
import "../bento/BentoLogic.js" as BentoLogic

// VolumePopup — the Volume island's popup: master volume + mute, output device picker, per-app volumes, inputs.
IslandPopup {
    id: pop
    title: qsTr("AUDIO")
    meta: !AudioService.sink ? "[!] " + qsTr("NO OUTPUT") : AudioService.muted ? qsTr("MUTED") : Math.round(AudioService.volume * 100) + "%"
    metaColor: !AudioService.sink ? Theme.warning : Theme.textSecondary
    panelW: 380

    RowLayout {
        Layout.fillWidth: true
        spacing: 8
        ParametricSlider {
            settingsRow: true; Layout.fillWidth: true
            label: "VOL // MASTER"
            value: AudioService.volume; to: 1
            striped: pop.cockpit
            onMoved: v => AudioService.setVolume(v)
        }
        TacticalToggle {
            settingsRow: true
            label: "OUT"; labelOff: "MUT"
            checked: !AudioService.muted
            onToggled: () => AudioService.toggleMute()
        }
    }
    RowLayout {
        readonly property string fault: BentoLogic.audioFault(!!AudioService.sink)
        Layout.fillWidth: true
        visible: fault.length > 0
        spacing: 6
        HazardBar { variant: "warning"; Layout.preferredWidth: 18; Layout.preferredHeight: 10 }
        BentoLabel { Layout.fillWidth: true; text: parent.fault; color: Theme.warning }
    }
    BentoSinkList { Layout.fillWidth: true }
    MixerSectionHeader { title: "APPS"; meta: AudioService.streams.length + " STREAMS" }
    MixerStreamList { drawer: pop; Layout.fillWidth: true }
    BentoSinkList { input: true; Layout.fillWidth: true }
}
