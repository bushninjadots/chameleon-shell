pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import qs.components

// DriveToastWindow — 5s arrival toast window rendered lazily when a removable drive connects.
PanelWindow {
    id: win
    property var host: null
    readonly property var drive: host ? host.drive : null
    readonly property var screenNow: {
        const m = Hyprland.focusedMonitor
        return Quickshell.screens.find(s => m && s.name === m.name) || Quickshell.screens[0]
    }
    visible: host !== null && host.toastVisible && drive !== null
    screen: screenNow
    readonly property bool playerBottomRight: (ShellState.layout.inkwell || {}).enabled === true && ShellState.layout.inkwell.place === "bottom-right" && ShellState.layout.inkwell.closed !== "hidden"
    anchors { bottom: true; left: win.playerBottomRight; right: !win.playerBottomRight }
    margins { bottom: ShellState.bottomBarReservedHeight + 18 + Ui.petLift(win.screenNow) - room; left: 16 - room; right: 16 - room }
    readonly property real room: Shadows.room      // around the panel, for its shadow
    implicitWidth: 344 + 2 * room
    implicitHeight: Math.max(66, Math.ceil(col.implicitHeight + 24)) + 2 * room
    mask: Region { item: card }
    exclusiveZone: 0
    color: "transparent"
    WlrLayershell.namespace: "chameleon-drive-toast"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    Timer {
        interval: 100; repeat: true
        running: win.visible && !hov.hovered && win.host !== null
        onTriggered: { win.host.remainingMs -= 100; if (win.host.remainingMs <= 0) win.host.dismiss() }
    }

    PanelShadows { part: "notes" }
    AdaptiveContainer {
        id: card; casts: true
        anchors { fill: parent; margins: win.room }
        contrastZone: win.playerBottomRight ? "bl" : "br"
        barId: "top"; fillMode: "glass"
        radius: Theme.corner(10)
        chamfer: Math.min(inh("chamferSize", 0), 8)
        panelOpacity: inh("opacity", 0.86)
        borderMode: "hairline"

        HoverHandler { id: hov }

        ColumnLayout {
            id: col
            anchors { fill: parent; margins: 12 }
            spacing: 8

            RowLayout {
                Layout.fillWidth: true; spacing: 8
                Rectangle {
                    width: 24; height: 24; radius: Theme.corner(6)
                    color: Qt.rgba(Theme.nominal.r, Theme.nominal.g, Theme.nominal.b, 0.16)
                    border.width: 1; border.color: Qt.rgba(Theme.nominal.r, Theme.nominal.g, Theme.nominal.b, 0.5)
                    LineIcon { anchors.centerIn: parent; name: "usb"; width: 12; height: 12; color: Theme.nominal }
                }
                ColumnLayout {
                    Layout.fillWidth: true; spacing: 1
                    Text { text: qsTr("Drive connected"); color: Theme.nominal; font { family: Theme.fontDisplay; pixelSize: Theme.sizeRead; weight: Font.Bold; letterSpacing: 0.5 } }
                    Text { Layout.fillWidth: true; elide: Text.ElideRight; textFormat: Text.PlainText; text: win.drive ? (win.drive.label + " · " + win.drive.sizeText) : ""; color: Theme.text; font { family: Theme.font; pixelSize: Theme.sizeRead; weight: Font.Bold } }
                }
                Rectangle {
                    width: 22; height: 22; radius: Theme.corner(5)
                    color: clMa.containsMouse ? Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.14) : "transparent"
                    LineIcon { anchors.centerIn: parent; name: "close"; width: 10; height: 10; color: Theme.textSecondary }
                    MouseArea { id: clMa; anchors.fill: parent; anchors.margins: -1; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; Accessible.role: Accessible.Button; Accessible.name: qsTr("Dismiss"); onClicked: if (win.host) win.host.dismiss() }
                }
            }

            RowLayout {
                Layout.fillWidth: true; spacing: 6
                Text { textFormat: Text.PlainText; text: win.drive ? (win.drive.fstype + " · " + (win.drive.mounted ? qsTr("Mounted") : qsTr("Unmounted"))) : ""; color: Theme.textSecondary; font { family: Theme.font; pixelSize: Theme.sizeRead } }
                Item { Layout.fillWidth: true }
                Rectangle {
                    width: openLbl.implicitWidth + 16; height: 24; radius: Theme.corner(5)
                    color: openMa.containsMouse ? Theme.signal : Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.2)
                    border.width: 1; border.color: Theme.signal
                    Text { id: openLbl; anchors.centerIn: parent; text: (win.drive && win.drive.mounted) ? qsTr("Open folder") : qsTr("Mount & Open"); color: openMa.containsMouse ? Theme.base : Theme.text; font { family: Theme.font; pixelSize: Theme.sizeRead; weight: Font.Bold } }
                    MouseArea {
                        id: openMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        Accessible.role: Accessible.Button; Accessible.name: openLbl.text
                        onClicked: {
                            const d = win.drive
                            if (win.host) win.host.dismiss()
                            if (!d) return
                            if (d.mounted) DriveService.open(d.mountPoint)
                            else DriveService.mount(d.devPath, true)
                        }
                    }
                }
                Rectangle {
                    width: mLbl.implicitWidth + 14; height: 24; radius: Theme.corner(5)
                    color: mMa.containsMouse ? Theme.surface : "transparent"
                    border.width: 1; border.color: Theme.outline
                    Text { id: mLbl; anchors.centerIn: parent; text: qsTr("Manage"); color: Theme.textSecondary; font { family: Theme.font; pixelSize: Theme.sizeRead; weight: Font.Bold } }
                    MouseArea { id: mMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; Accessible.role: Accessible.Button; Accessible.name: qsTr("Manage drives"); onClicked: { if (win.host) win.host.dismiss(); Ui.drivesOpen = true } }
                }
            }
        }
    }
}
