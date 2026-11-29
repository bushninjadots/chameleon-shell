import QtQuick
import qs.services
import qs.components
import qs.modules.bar

// RecordModule — screen recording. Idle: muted "● REC". Recording: signal dot + MM:SS (ticks once a second,
// only while shown). No recorder installed: amber "[!] NO RECORDER" instead of failing silently.
// Left-click: start (focused screen) / stop; right-click: record a region.
Module {
    id: root
    UsersDemand { service: CaptureService; active: root.visible }

    readonly property bool missing: CaptureService.probed && !CaptureService.hasRecorder
    readonly property bool live: CaptureService.recording
    implicitWidth: row.implicitWidth

    Row {
        id: row
        anchors.verticalCenter: parent.verticalCenter
        spacing: 5
        Rectangle {
            visible: !root.missing
            anchors.verticalCenter: parent.verticalCenter
            width: 7; height: 7; radius: 3.5
            color: root.live ? Theme.signal : Theme.muted
        }
        BarLabel {
            anchors.verticalCenter: parent.verticalCenter
            text: root.missing ? (root.density === "icon" ? "[!] REC" : "[!] NO RECORDER")
                : root.live ? CaptureService.clock(CaptureService.elapsed) : (root.density === "icon" ? "" : "REC")
            baseColor: root.missing ? Theme.warning : root.live ? Theme.text : Theme.textSecondary
            font.pixelSize: Theme.sizeSm
            strong: true
        }
    }

    // plain MouseArea: PanelAction fires `activated` for every button, these split left / right / middle
    MouseArea {
        anchors.fill: parent
        Accessible.role: Accessible.Button
        Accessible.name: root.missing ? qsTr("No screen recorder installed (gpu-screen-recorder)") : root.live ? qsTr("Stop recording") : qsTr("Record the screen; right-click for a region")
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: e => CaptureService.recordToggle(e.button === Qt.RightButton ? "region" : "screen")
    }
}
