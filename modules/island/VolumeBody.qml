pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import qs.modules.mixer
import qs.modules.bento
import "../bento/BentoLogic.js" as BentoLogic

// VolumeBody — shared body for Volume popout (BarPopoutStage & standalone VolumePopup).
ColumnLayout {
    id: root
    property var popouts: null
    property bool active: true
    property bool cockpit: false
    property real panelW: 380
    property int streamDragCount: 0
    readonly property string title: qsTr("AUDIO")
    readonly property string meta: !AudioService.sink ? "[!] " + qsTr("NO OUTPUT")
                                 : AudioService.muted ? qsTr("MUTED")
                                 : Math.round(AudioService.volume * 100) + "%"
    readonly property color metaColor: !AudioService.sink ? Theme.warning : Theme.textSecondary
    readonly property bool isBusy: root.active && (masterSlider.dragging || root.streamDragCount > 0)
    signal changed()

    function noteDragging(on) {
        root.streamDragCount = Math.max(0, root.streamDragCount + (on ? 1 : -1))
    }

    onIsBusyChanged: if (root.popouts && root.popouts.setBusy) root.popouts.setBusy("volume", root.isBusy)
    onActiveChanged: if (!active && root.popouts && root.popouts.setBusy) {
        root.streamDragCount = 0
        root.popouts.setBusy("volume", false)
    }
    Component.onDestruction: if (root.popouts && root.popouts.setBusy) root.popouts.setBusy("volume", false)
    spacing: 7

    RowLayout {
        Layout.fillWidth: true
        spacing: 8
        ParametricSlider {
            id: masterSlider
            settingsRow: true
            Layout.fillWidth: true
            label: "VOL // MASTER"
            value: AudioService.volume
            to: 1
            striped: root.cockpit
            onMoved: v => AudioService.setVolume(v)
        }
        TacticalToggle {
            settingsRow: true
            label: "OUT"
            labelOff: "MUT"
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
    MixerStreamList { drawer: root; Layout.fillWidth: true }
    BentoSinkList { input: true; Layout.fillWidth: true }
}
