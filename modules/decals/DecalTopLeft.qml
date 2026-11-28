pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import qs.components

Item {
    required property var decals
    id: topLeftCluster
    visible: topLeftCluster.decals.dcfg.showTopLeft !== false && !topLeftCluster.decals.collidesHudFrame(x, y, width, height)
    x: Math.round(topLeftCluster.decals.sideInset + (((topLeftCluster.decals.dcfg.offsets || {}).topLeft || {}).dx || 0))
    y: Math.round(topLeftCluster.decals.topClearance + (((topLeftCluster.decals.dcfg.offsets || {}).topLeft || {}).dy || 0))
    scale: topLeftCluster.decals.dScale
    transformOrigin: Item.TopLeft
    width: 144
    height: tlCol.implicitHeight + 12

    Rectangle {
        anchors.fill: parent
        color: Theme.hudScrim
    }

    CornerBrackets {
        anchors.fill: parent
        bracketSize: 7
        strokeWidth: 1
        chamfer: 0
        color: Theme.hairline
    }

    Column {
        id: tlCol
        x: 8; y: 6
        width: parent.width - 16
        spacing: 2

        Row {
            width: parent.width
            spacing: 6
            DecalText {
                text: "SYS // LIVE"
                color: Theme.textSecondary
                font.weight: Font.Bold
                anchors.verticalCenter: parent.verticalCenter
            }
            HazardBar {
                width: 28; height: 4
                stripeWidth: 3; stripeGap: 3
                variant: SystemStats.cpuTemp > 85 ? "warning" : "signal"
                intensity: 0.7
                anchors.verticalCenter: parent.verticalCenter
            }
        }

        Rectangle { width: parent.width; height: 1; color: Theme.hairline }

        Row {
            width: parent.width
            DecalText { text: "CPU"; width: 30 }
            DecalText {
                text: Math.round(SystemStats.cpu * 100) + "%"
                color: SystemStats.cpu > 0.85 ? Theme.signal : Theme.textSecondary
                font.weight: Font.Bold
            }
            DecalText {
                text: SystemStats.cpuTemp > 0 ? " · " + Math.round(SystemStats.cpuTemp) + "°" : ""
                color: SystemStats.cpuTemp > 85 ? Theme.warning : Theme.muted
            }
        }

        Row {
            width: parent.width
            DecalText { text: "MEM"; width: 30 }
            DecalText {
                text: SystemStats.memTotalGiB > 0
                    ? SystemStats.memUsedGiB.toFixed(1) + "/" + SystemStats.memTotalGiB.toFixed(0) + "G"
                    : "—"
                color: Theme.textSecondary
            }
        }

        DecalText {
            text: "XP " + (topLeftCluster.decals.mon ? Math.round(topLeftCluster.decals.mon.x) : 0) + " / Y " + (topLeftCluster.decals.mon ? Math.round(topLeftCluster.decals.mon.y) : 0)
            opacity: 0.7
        }
    }
}
