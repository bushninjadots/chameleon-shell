import QtQuick
import qs.services
import qs.components
import qs.modules.bar
import qs.modules.island

// RecordModule — screen recording inside BarWell. Idle: muted "● REC". Recording: signal dot + MM:SS (ticks once a second,
// only while shown) and the well's active state. No recorder installed: amber "[!] NO RECORDER" with the well's fault
// border instead of failing silently. Left-click / Enter / Space: start (focused screen) / stop; right-click: the menu
// (screen or area, sound, microphone, pointer, frame rate), or stop while recording.
// Stacks into one column on the left / right rails ("[!]" alone there).
Module {
    id: root

    readonly property bool missing: CaptureService.probed && !CaptureService.hasRecorder
    readonly property bool live: CaptureService.recording
    implicitWidth: well.implicitWidth
    implicitHeight: well.implicitHeight
    activeFocusOnTab: root.bar !== null && !Ui.editMode
    Accessible.role: Accessible.Button
    Accessible.name: root.missing ? qsTr("No screen recorder installed (gpu-screen-recorder)") : root.live ? qsTr("Stop recording") : qsTr("Record the screen; right-click for an area and options")
    Accessible.onPressAction: root.toggle("screen")
    Keys.onSpacePressed: root.toggle("screen")
    Keys.onReturnPressed: root.toggle("screen")

    tip: root.missing ? qsTr("Install gpu-screen-recorder to record the screen") : root.live ? qsTr("Recording · click to stop") : qsTr("Record the screen · right-click for an area, sound and microphone")

    readonly property bool open: popupHost.open
    function toggle(mode) { CaptureService.recordToggle(mode) }
    IslandPopupHost { id: popupHost; module: root; pageKey: "record"; popup: Qt.resolvedUrl("../island/RecordPopup.qml") }

    UsersDemand { service: CaptureService; active: root.effectiveVisible }

    BarWell {
        id: well
        mod: root
        active: root.live || root.open
        fault: root.missing
        hovered: mouse.containsMouse
        pressed: mouse.pressed
        focused: root.activeFocus

        Grid {
            columns: root.vertical || root.missing || (root.density === "icon" && !root.live) ? 1 : 2
            rowSpacing: 3
            columnSpacing: 4
            horizontalItemAlignment: Grid.AlignHCenter
            verticalItemAlignment: Grid.AlignVCenter
            LineIcon {
                visible: !root.missing
                name: "record"
                width: 10
                height: 10
                color: root.live ? Theme.signal : Theme.muted
            }
            BarLabel {
                text: root.missing ? (root.density === "icon" || root.vertical ? (root.vertical ? "[!]\n" : "[!] ") + root.word("Rec") : "[!] " + root.word("No recorder"))
                    : root.live ? CaptureService.clock(CaptureService.elapsed) : (root.density === "icon" ? "" : root.word("Record", "REC"))
                visible: text !== ""
                baseColor: root.missing ? Theme.warningInk : root.live ? Theme.text : Theme.textSecondary
                font.pixelSize: root.vertical ? Theme.sizeXs : Theme.sizeSm
                strong: true
            }
        }
    }

    // plain MouseArea: PanelAction fires `activated` for every button, these split left / right
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        enabled: !Ui.editMode
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: e => e.button === Qt.RightButton && !root.live && !root.missing ? popupHost.toggle() : root.toggle("screen")
    }
}
