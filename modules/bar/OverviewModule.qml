import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.services
import qs.components
import qs.modules.island

// Overview — the 4-dot grid button for the bar's workspace overview bay. Shows the current workspace number, opens the
// horizontal notch-joined overview popup (modules/island/OverviewBody) on click / Space / Return. Works in any bar
// section, notch bay, corner dock or vertical rail; the popup always opens horizontally.
Module {
    id: root
    readonly property var monitor: bar && bar.screen ? Hyprland.monitorFor(bar.screen) : null
    readonly property int wsId: root.monitor && root.monitor.activeWorkspace ? root.monitor.activeWorkspace.id
        : Hypr.activeWorkspace ? Hypr.activeWorkspace.id : -1
    readonly property string wsText: root.wsId > 0 ? String(root.wsId).padStart(2, "0") : "--"
    readonly property var ov: (ShellState.layout.moduleOverrides || {})[moduleKey] || {}
    readonly property string overviewStyle: root.ov.style === "strip" ? "strip" : "pins"
    readonly property bool open: popupHost.open
    readonly property var wsIds: {
        const list = (Hyprland.workspaces.values || []).map(w => w.id).filter(id => id > 0)
        const max = Math.min(10, Math.max(1, root.wsId, ...list))
        const out = []
        for (let id = 1; id <= max; id++) out.push(id)
        return out
    }
    function wsOccupied(id) {
        return (Hyprland.workspaces.values || []).some(w => w.id === id && w.toplevels && w.toplevels.values && w.toplevels.values.length > 0)
    }
    implicitWidth: well.implicitWidth
    implicitHeight: well.implicitHeight
    activeFocusOnTab: root.bar !== null && !Ui.editMode
    Accessible.role: Accessible.Button
    Accessible.name: root.wsId > 0 ? qsTr("Workspace overview, current workspace ") + root.wsId : qsTr("Workspace overview")
    Accessible.onPressAction: root.openPanel()
    Keys.onSpacePressed: root.openPanel()
    Keys.onReturnPressed: root.openPanel()

    function openPanel() { popupHost.toggle() }
    IslandPopupHost { id: popupHost; module: root; pageKey: "overview"; popup: Qt.resolvedUrl("../island/OverviewPopup.qml") }

    // Scriptable: qs ipc call overview toggle|open|close
    IpcHandler {
        target: "overview"
        function toggle(): void { root.openPanel() }
        function open(): void { if (!root.open) root.openPanel() }
        function close(): void { if (root.open) root.openPanel() }
        function style(next: string): string { return root.overviewStyle }
    }

    BarWell {
        id: well
        mod: root
        active: root.open
        hovered: mouse.containsMouse
        pressed: mouse.pressed
        focused: root.activeFocus

        // Workspace switcher, ArchEclipse-style: one pip per workspace, active accented.
        // Click the active pip (or the grid) to expand the overview; click another pip to switch.
        Row {
            spacing: 4
            Repeater {
                model: root.wsIds
                Rectangle {
                    required property int modelData
                    width: root.vertical ? 12 : 3
                    height: root.vertical ? 3 : 12
                    radius: 1
                    color: modelData === root.wsId ? Theme.signal
                        : root.wsOccupied(modelData) ? Theme.text : Qt.rgba(Theme.muted.r, Theme.muted.g, Theme.muted.b, 0.55)
                    Accessible.role: Accessible.Button
                    Accessible.name: qsTr("Workspace ") + modelData + (modelData === root.wsId ? qsTr(", current") : "")
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        enabled: !Ui.editMode
                        onClicked: modelData === root.wsId ? root.openPanel() : Hypr.focusWorkspace(modelData)
                    }
                }
            }
            Rectangle {
                width: 13; height: 13
                color: "transparent"
                Row {
                    anchors.centerIn: parent
                    spacing: 2
                    Repeater {
                        model: 4
                        Rectangle {
                            width: 4; height: 4; radius: 1
                            color: root.open || root.activeFocus ? Theme.signal : Theme.text
                        }
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    enabled: !Ui.editMode
                    onClicked: root.openPanel()
                }
            }
        }
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        enabled: !Ui.editMode
        onClicked: root.openPanel()
    }
}
