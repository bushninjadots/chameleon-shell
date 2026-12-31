pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services

// CornerRoom — for a desktop whose only bar is its corner pieces (layout.cornerStyles.room): windows stop where the arms of
// a bracket do, and under the first row of the other shapes, so none of them sits on a window's own buttons. Four windows that only reserve room. Off by default.
Variants {
    id: room
    required property var pods               // the CornerPods of this screen
    required property var output
    readonly property bool on: (ShellState.layout.cornerStyles || {}).room === true
    function thick(edge) {
        const flat = edge === "top" || edge === "bottom"
        return Math.round(pods.reduce((most, p) => {
            if (!p.visible || (flat ? p.edge !== edge : p.isRight !== (edge === "right"))) return most
            return Math.max(most, flat ? p.plan.depth + p.marginY : p.kind === "bracket" && p.cells.length > 1 ? p.plan.T + p.marginX : 0)
        }, 0))
    }
    model: room.on ? ["top", "bottom", "left", "right"] : []
    PanelWindow {
        required property string modelData
        readonly property bool flat: modelData === "top" || modelData === "bottom"
        screen: room.output
        visible: exclusiveZone > 0
        anchors { top: modelData !== "bottom"; bottom: modelData !== "top"; left: modelData !== "right"; right: modelData !== "left" }
        implicitWidth: 1; implicitHeight: 1
        exclusiveZone: room.thick(modelData)
        color: "transparent"
        mask: Region {}
        WlrLayershell.namespace: "chameleon-corner-room"
        WlrLayershell.layer: WlrLayer.Overlay
    }
}
