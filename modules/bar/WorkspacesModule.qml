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
    readonly property bool concept: bar?.cfg?.conceptStyle === "telemetry"
    readonly property bool padded: density !== "full"          // "01" style only in full density
    implicitWidth: row.implicitWidth

    Row {
        id: row
        anchors.verticalCenter: parent.verticalCenter
        spacing: root.density === "full" ? 2 : 4
        Repeater {
            model: root.count
            Rectangle {
                id: pill
                required property int index
                readonly property int wsId: index + 1
                readonly property bool active: wsId === root.activeId
                readonly property bool occupied: Hyprland.workspaces.values.some(w => w.id === wsId)
                visible: !root.concept || active || occupied || mouse.containsMouse
                width: root.concept && active ? 32 : root.density === "full" ? 18 : 20
                height: root.density === "full" ? 14 : 18
                // follow the bar's corner style: pill bars get round pills, chamfered/square bars get square ones
                readonly property real cr: ShellState.resolve(root.barId, root.moduleKey, "cornerRadius") || 0
                readonly property real ch: ShellState.resolve(root.barId, root.moduleKey, "chamferSize") || 0
                radius: root.concept ? height / 2 : ch > 0 || root.density === "full" ? 0 : cr >= 99 ? height / 2 : Math.min(cr / 2, 2)
                color: active ? root.accentColor : (mouse.containsMouse ? Theme.elevated : Theme.surface)
                border.width: active ? 0 : 1
                border.color: Theme.hairline
                BarLabel {
                    anchors.centerIn: parent
                    text: root.density === "full" ? String(pill.wsId).padStart(2, "0") : pill.wsId
                    strong: true
                    ignoreTextOverride: pill.active
                    font.pixelSize: root.density === "full" ? Theme.sizeXs : Theme.sizeSm
                    baseColor: pill.active ? Theme.base : (pill.occupied ? Theme.text : Theme.muted)
                }
                MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; onClicked: Hypr.focusWorkspace(pill.wsId) }
                Behavior on color { ColorAnimation { duration: Theme.animMs(120) } }
            }
        }
    }
    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: e => Hypr.focusWorkspace(e.angleDelta.y > 0 ? "e-1" : "e+1")
    }
}
