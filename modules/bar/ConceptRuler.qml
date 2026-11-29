pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import Quickshell
import qs.services
import qs.components

Item {
    id: rail
    required property var bar
    required property bool fused
    property real edgeInset: 4
    property bool holdsStats: false
    readonly property real centerSpan: Math.min(315, width * 0.37)

    function holdStats() {
        if (visible === holdsStats) return
        SystemStats.users += visible ? 1 : -1
        holdsStats = visible
    }
    Component.onCompleted: holdStats()
    onVisibleChanged: holdStats()
    Component.onDestruction: if (holdsStats) SystemStats.users--

    SystemClock { id: clock; precision: SystemClock.Minutes }

    Rectangle { visible: !rail.fused; anchors.fill: parent; color: Theme.base }
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: Theme.surface
            strokeColor: Theme.hairline
            strokeWidth: 1
            PathSvg {
                path: {
                    if (rail.fused) return ""
                    const left = Math.round((rail.width - rail.centerSpan) / 2)
                    const right = Math.round((rail.width + rail.centerSpan) / 2)
                    const h = rail.height - 0.5
                    return "M 0 .5 H " + left + " L " + (left + 18) + " " + h + " H " + (right - 18)
                        + " L " + right + " .5 H " + rail.width + " V " + h + " H 0 Z"
                }
            }
        }
        ShapePath {
            fillColor: "transparent"
            strokeColor: Theme.textSecondary
            strokeWidth: 1
            PathSvg {
                path: {
                    let path = ""
                    for (let i = -12; i <= 12; i++) {
                        const x = Math.floor(rail.width / 2 + i * (rail.centerSpan - 44) / 24) + 0.5
                        path += "M " + x + " 6 V " + (i % 4 === 0 ? 12 : 9) + " "
                    }
                    return path
                }
            }
        }
    }
    BarLabel {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom; anchors.bottomMargin: 1
        text: "▾"; font.pixelSize: Theme.sizeSm; baseColor: Theme.text
    }

    Row {
        anchors.left: parent.left; anchors.leftMargin: rail.edgeInset
        anchors.verticalCenter: parent.verticalCenter; spacing: 5
        RulerButton { width: 23; height: 20; label: "⊞"; hint: "Open launcher"; onActivated: Ui.launcherOpen = !Ui.launcherOpen }
        AdaptiveContainer {
            width: clockLabel.implicitWidth + 22; height: 20
            chamfer: 6; radius: 0; fillMode: rail.fused ? "none" : "solid"
            borderMode: rail.fused ? "none" : "hairline"
            BarLabel { id: clockLabel; anchors.centerIn: parent; text: Qt.formatDateTime(clock.date, "hh:mm AP"); strong: true; font.pixelSize: Theme.sizeLg }
        }
        RulerButton { visible: rail.width > 650; width: 21; height: 20; label: AudioService.muted ? "×" : "◖"; hint: "Toggle audio mute"; onActivated: AudioService.toggleMute() }
        RulerButton { visible: rail.width > 800; width: 21; height: 20; label: "▣"; hint: "Open notifications"; onActivated: Ui.notificationsOpen = !Ui.notificationsOpen }
    }
    Row {
        anchors.right: parent.right; anchors.rightMargin: rail.edgeInset + 2
        anchors.verticalCenter: parent.verticalCenter; spacing: 9
        BarLabel { visible: rail.width > 850; anchors.verticalCenter: parent.verticalCenter; text: "CPU " + Math.round(SystemStats.cpu * 100) + "%"; font.pixelSize: Theme.sizeXs }
        BarLabel { visible: rail.width > 980; anchors.verticalCenter: parent.verticalCenter; text: "MEM " + Math.round(SystemStats.mem * 100) + "%"; font.pixelSize: Theme.sizeXs }
        BarLabel { visible: rail.width > 720; anchors.verticalCenter: parent.verticalCenter; text: SystemStats.cpuTemp > 0 ? Math.round(SystemStats.cpuTemp) + "°C" : "TEMP —"; font.pixelSize: Theme.sizeXs }
        SpectrumVis { visible: rail.width > 1100; width: 64; height: 14; anchors.verticalCenter: parent.verticalCenter; wanted: rail.visible && MprisService.playing && !Theme.reducedMotion }
        RulerButton { width: 21; height: 20; label: "⚙"; hint: "Open Chameleon settings"; onActivated: Ui.settingsOpen = !Ui.settingsOpen }
    }
}
