import QtQuick
import Quickshell.Io
import Quickshell.Hyprland
import qs.services
import qs.components
import qs.modules.island

// Ten thin workspace bars in the notch. Selecting the active bar opens previews.
Module {
    id: root
    readonly property var monitor: bar && bar.screen ? Hyprland.monitorFor(bar.screen) : null
    readonly property int wsId: root.monitor && root.monitor.activeWorkspace ? root.monitor.activeWorkspace.id
        : Hypr.activeWorkspace ? Hypr.activeWorkspace.id : -1
    readonly property var ov: (ShellState.layout.moduleOverrides || {})[moduleKey] || ({})
    readonly property string overviewStyle: root.ov.style === "strip" ? "strip" : "pins"
    readonly property bool open: popupHost.open
    readonly property int firstWorkspaceId: Math.max(1, root.wsId - 2)
    implicitWidth: strip.implicitWidth
    implicitHeight: strip.implicitHeight
    activeFocusOnTab: root.bar !== null && !Ui.editMode

    function wsOccupied(id) {
        return (Hyprland.workspaces.values || []).some(w => w.id === id && w.toplevels
            && w.toplevels.values && w.toplevels.values.length > 0)
    }
    function selectWorkspace(id) {
        if (id === root.wsId) root.openPanel()
        else Hypr.focusWorkspace(id)
    }
    function openPanel() { popupHost.toggle() }

    IslandPopupHost { id: popupHost; module: root; pageKey: "overview"; popup: Qt.resolvedUrl("../island/OverviewPopup.qml") }

    IpcHandler {
        target: "overview"
        function toggle(): void { root.openPanel() }
        function open(): void { if (!root.open) root.openPanel() }
        function close(): void { if (root.open) root.openPanel() }
        function style(next: string): string { return root.overviewStyle }
    }

    Grid {
        id: strip
        columns: root.vertical ? 1 : 5
        spacing: 4
        Repeater {
            model: 5
            delegate: Item {
                id: workspaceCell
                required property int index
                readonly property int workspaceId: root.firstWorkspaceId + workspaceCell.index
                readonly property bool current: workspaceCell.workspaceId === root.wsId
                width: root.vertical ? 20 : 22
                height: root.vertical ? 22 : 20
                activeFocusOnTab: !Ui.editMode
                Accessible.role: Accessible.Button
                Accessible.name: qsTr("Workspace %1%2").arg(workspaceCell.workspaceId).arg(workspaceCell.current ? qsTr(", current") : "")
                Accessible.onPressAction: root.selectWorkspace(workspaceCell.workspaceId)
                Keys.onReturnPressed: root.selectWorkspace(workspaceCell.workspaceId)
                Keys.onSpacePressed: root.selectWorkspace(workspaceCell.workspaceId)

                Rectangle {
                    anchors.centerIn: parent
                    width: root.vertical ? 2 : 22
                    height: root.vertical ? 22 : 2
                    radius: 1
                    color: workspaceCell.current ? Theme.signal : root.wsOccupied(workspaceCell.workspaceId) ? Theme.text : Theme.muted
                    opacity: workspaceCell.current ? 1 : 0.3
                }
                MouseArea {
                    anchors.fill: parent
                    enabled: !Ui.editMode
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.selectWorkspace(workspaceCell.workspaceId)
                }
            }
        }
    }
}
