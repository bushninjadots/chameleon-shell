pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components

Item {
    required property var decals
    id: topRightCluster
    NetDemand { rates: topRightCluster.visible && topRightCluster.decals.visible; scan: rates }
    visible: topRightCluster.decals.dcfg.showTopRight !== false && !topRightCluster.decals.collidesHudFrame(x, y, width, height)
    anchors.right: parent.right
    anchors.rightMargin: Math.round(topRightCluster.decals.sideInset - (((topRightCluster.decals.dcfg.offsets || {}).topRight || {}).dx || 0))
    y: Math.round(topRightCluster.decals.topClearance + (((topRightCluster.decals.dcfg.offsets || {}).topRight || {}).dy || 0))
    scale: topRightCluster.decals.dScale
    transformOrigin: Item.TopRight
    width: 144
    height: trCol.implicitHeight + 12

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
        id: trCol
        x: 8; y: 6
        width: parent.width - 16
        spacing: 2

        Row {
            width: parent.width
            spacing: 6
            DecalText {
                text: "NET // " + NetworkService.state.toUpperCase()
                color: NetworkService.connected ? Theme.nominal : Theme.warning
                opacity: 0.85
                font.weight: Font.Bold
                anchors.verticalCenter: parent.verticalCenter
            }
            HazardBar {
                width: 28; height: 4
                stripeWidth: 3; stripeGap: 3
                variant: NetworkService.connected ? "nominal" : "warning"
                intensity: 0.65
                anchors.verticalCenter: parent.verticalCenter
            }
        }

        Rectangle { width: parent.width; height: 1; color: Theme.hairline }

        Row {
            width: parent.width
            DecalText { text: "TX"; width: 24 }
            DecalText { text: topRightCluster.decals.fmtRate(NetworkService.txRate); color: Theme.textSecondary }
        }

        Row {
            width: parent.width
            DecalText { text: "RX"; width: 24 }
            DecalText { text: topRightCluster.decals.fmtRate(NetworkService.rxRate); color: Theme.textSecondary }
        }

        DecalText {
            text: (topRightCluster.decals.screen ? topRightCluster.decals.screen.name : "OUT") + " · BT " + (NetworkService.btOn ? "ON" : "OFF")
            opacity: 0.7
        }
    }
}
