pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services

// PetPeek — the desk pet's head popping over a window's bottom edge (spec: docs/superpowers/specs/2026-12-01-desk-pet-v2-design.md).
// Layer Top over the window, but mask: Region {} so it never takes a click. Rises, looks left and right, ducks back
// (~1.5 s), then emits finished. DeskPet creates it only while PetBrain is in "peek".
PanelWindow {
    id: root

    required property real px              // head centre x on the screen
    required property real edgeY           // the covering window's bottom edge (screen y)
    property color skinColor: Theme.prismTertiary
    property real rise: 0                  // 0 hidden below the edge .. 1 up
    property real look: 0
    signal finished()

    anchors { top: true; left: true }
    margins { left: Math.round(root.px - 40); top: Math.round(root.edgeY - 44) }
    implicitWidth: 80; implicitHeight: 44
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    mask: Region {}
    // attached properties: a WlrLayershell child object would be a second, stray layer window
    WlrLayershell.namespace: "chameleon-pet-peek"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    Item {
        anchors.fill: parent
        clip: true
        PetBody {
            headOnly: true
            skinColor: root.skinColor
            eyeL: root.look; eyeR: root.look
            y: 44 - 34 * root.rise
        }
    }

    SequentialAnimation {
        running: true
        NumberAnimation { target: root; property: "rise"; to: 1; duration: Theme.animMs(220); easing.type: Easing.OutCubic }
        NumberAnimation { target: root; property: "look"; to: Math.PI; duration: Theme.animMs(260); easing.type: Easing.InOutCubic }
        PauseAnimation { duration: Theme.animMs(250) }
        NumberAnimation { target: root; property: "look"; to: 0; duration: Theme.animMs(260); easing.type: Easing.InOutCubic }
        PauseAnimation { duration: Theme.animMs(290) }
        NumberAnimation { target: root; property: "rise"; to: 0; duration: Theme.animMs(220); easing.type: Easing.InCubic }
        ScriptAction { script: root.finished() }
    }
}
