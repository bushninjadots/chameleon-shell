pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import qs.modules.bento

// RecordBody — the REC module's menu: what a recording holds, then start with the screen or an area.
// The choices are kept (layout.recording) and every other way to start a recording uses them too.
ColumnLayout {
    id: root
    property var popouts: null
    property var closer: null            // the standalone popup, when there is no shared stage
    property bool active: true
    property bool cockpit: false
    property real panelW: 300
    readonly property string title: qsTr("Screen recording")
    readonly property string meta: ""
    readonly property color metaColor: Theme.textSecondary
    readonly property var now: CaptureService.recordChoices
    // in the row itself, so nothing below it moves under the pointer
    readonly property string micLabel: !CaptureService.micSilent ? qsTr("Microphone") : "[!] " + (AudioService.source ? qsTr("Microphone (muted)") : qsTr("Microphone (none found)"))
    spacing: 6

    function start(mode) {
        if (root.popouts) root.popouts.close()
        else if (root.closer) root.closer.close()
        CaptureService.recordStart(mode, Theme.animMs(320) + 80)
    }

    TacticalToggle { settingsRow: true; resetOffered: false; Layout.fillWidth: true; label: qsTr("Sound from the speakers"); checked: root.now.sound; onToggled: on => CaptureService.setRecordChoice("sound", on) }
    TacticalToggle { settingsRow: true; resetOffered: false; Layout.fillWidth: true; label: root.micLabel; checked: root.now.mic; onToggled: on => CaptureService.setRecordChoice("mic", on) }
    TacticalToggle { settingsRow: true; resetOffered: false; Layout.fillWidth: true; label: qsTr("Mouse pointer"); checked: root.now.cursor; onToggled: on => CaptureService.setRecordChoice("cursor", on) }
    RowLayout {
        Layout.fillWidth: true
        spacing: 4
        BentoLabel { Layout.fillWidth: true; Layout.leftMargin: 6; text: qsTr("Frames per second"); font.pixelSize: Theme.sizeRead }
        Repeater {
            model: [30, 60, 120]
            IslandButton { required property int modelData; text: String(modelData); label: qsTr("%1 frames per second").arg(modelData); selected: root.now.fps === modelData; onActivated: CaptureService.setRecordChoice("fps", modelData) }
        }
    }
    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.hairline }
    RowLayout {
        Layout.fillWidth: true
        spacing: 6
        IslandButton { text: qsTr("Record screen"); Layout.fillWidth: true; onActivated: root.start("screen") }
        IslandButton { text: qsTr("Record area"); Layout.fillWidth: true; onActivated: root.start("region") }
    }
}
