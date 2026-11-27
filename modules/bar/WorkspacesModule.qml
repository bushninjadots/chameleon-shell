import QtQuick
import Quickshell.Hyprland
import qs.services

// Workspace pills 1–N. Active = solid vermilion square with dark text. Click to switch, scroll to step.
Module {
    id: root
    readonly property var monitor: bar ? Hyprland.monitorFor(bar.screen) : null
    readonly property int activeId: monitor && monitor.activeWorkspace ? monitor.activeWorkspace.id : 1
    readonly property int count: {
        let n = 4
        for (const ws of Hyprland.workspaces.values) if (ws.id > n && ws.id <= 10) n = ws.id
        return n
    }
    readonly property bool padded: density !== "full"          // "01" style only in full density
    implicitWidth: row.implicitWidth

    Row {
        id: row
        anchors.verticalCenter: parent.verticalCenter
        spacing: root.density === "full" ? 4 : 12
        Repeater {
            model: root.count
            Rectangle {
                id: pill
                required property int index
                readonly property int wsId: index + 1
                readonly property bool active: wsId === root.activeId
                readonly property bool occupied: Hyprland.workspaces.values.some(w => w.id === wsId)
                width: root.density === "full" ? 30 : 42
                height: root.density === "full" ? 20 : 32
                radius: root.density === "full" ? 0 : 3
                color: active ? Theme.signal : (mouse.containsMouse ? Theme.elevated : Theme.surface)
                border.width: active ? 0 : 1
                border.color: Theme.hairline
                BarLabel {
                    anchors.centerIn: parent
                    text: root.density === "full" ? String(pill.wsId).padStart(2, "0") : pill.wsId
                    strong: true
                    font.pixelSize: root.density === "full" ? Theme.sizeSm : Theme.sizeMd
                    color: pill.active ? Theme.base : (pill.occupied ? Theme.text : Theme.muted)
                }
                MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; onClicked: Hyprland.dispatch("workspace " + pill.wsId) }
                Behavior on color { ColorAnimation { duration: 120 } }
            }
        }
    }
    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: e => Hyprland.dispatch(e.angleDelta.y > 0 ? "workspace e-1" : "workspace e+1")
    }
}
