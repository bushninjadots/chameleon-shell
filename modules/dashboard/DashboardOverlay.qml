pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services

// DashboardOverlay — full-screen dimmed scrim + downward reveal wrapper for DashboardPanel (chameleon-aej prototype).
PanelWindow {
    id: win
    property bool open: false
    property real progress: 0
    readonly property int topClear: Math.round(ShellState.topBarReservedHeight + 12)

    function syncProgress() {
        reveal.stop()
        if (Theme.reducedMotion) { progress = open ? 1 : 0; return }
        reveal.to = open ? 1 : 0
        reveal.start()
    }
    onOpenChanged: syncProgress()
    Component.onCompleted: syncProgress()
    NumberAnimation { id: reveal; target: win; property: "progress"; duration: Theme.animMs(280); easing.type: Easing.OutCubic }
    Connections { target: Theme; function onReducedMotionChanged() { win.syncProgress() } }

    visible: open || progress > 0.01
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "chameleon-dashboard"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.35 * win.progress)
        MouseArea {
            anchors.fill: parent
            Accessible.role: Accessible.Button
            Accessible.name: qsTr("Dismiss dashboard")
            onClicked: win.open = false
        }
    }

    Item {
        anchors.horizontalCenter: parent.horizontalCenter
        y: win.topClear
        width: Math.min(Number(dash.metrics.pageWidth || 1260), Math.max(0, win.width - 48))
        height: Math.min(760, Math.max(0, win.height - y - 24)) * Math.min(1, win.progress * 1.12)
        clip: true

        DashboardPanel {
            id: dash
            open: win.open
            width: parent.width
            height: Math.min(760, Math.max(0, win.height - parent.y - 24))
            opacity: Math.min(1, win.progress * 1.5)
            transform: Translate { y: (1 - win.progress) * -36 }
            onCloseRequested: win.open = false
        }
    }
}
