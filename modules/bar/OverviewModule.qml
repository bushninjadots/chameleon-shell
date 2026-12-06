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

        Grid {
            columns: root.vertical ? 1 : 2
            rowSpacing: 3
            columnSpacing: 6
            horizontalItemAlignment: Grid.AlignHCenter
            verticalItemAlignment: Grid.AlignVCenter
            LineIcon {
                name: "apps"
                width: 13; height: 13
                color: root.open || root.activeFocus ? Theme.signal : Theme.text
            }
            BarLabel {
                visible: root.density !== "icon"
                text: root.density === "full" && !root.vertical ? "WS " + root.wsText : root.wsText
                baseColor: root.open ? Theme.signal : Theme.text
                font.pixelSize: root.vertical ? Theme.sizeXs : Theme.sizeMd
                strong: true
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
