import QtQuick
import qs.components
import qs.services

// RelayWingRight — right wing (sandbox .rl-wing-r): messages, fuel-style power cells (hazard hatch runs while
// charging), system load, network link, memory and the menu. Every readout projects its holo card on hover / focus;
// clicks open the Control Hub panel behind it (POWER → home, SYS / MEM → system, NET → wifi).
Item {
    id: root

    required property var host
    readonly property real pct: host.batteryPresent ? Math.round(host.battery * 100) : -1
    readonly property int unread: NotificationService.unreadCount
    readonly property string link: NetworkService.state === "ok" ? (NetworkService.ssid || "ONLINE")
                                   : NetworkService.state === "limited" ? "LIMITED" : "OFFLINE"

    Row {
        id: row
        anchors.right: parent.right
        anchors.rightMargin: 2
        layoutDirection: Qt.LeftToRight

        RelayRd {
            host: root.host
            objectName: "rd-msg"
            label: "MSG"
            cardKey: "msg"
            divider: false
            clickable: true
            accessibleName: qsTr("%1 messages").arg(root.unread)
            onClicked: Ui.notificationsOpen = !Ui.notificationsOpen
            RelayReadout {
                text: root.host.pad2(root.unread)
                color: root.unread > 0 ? root.host.onInk : Theme.text
                spacing: 1.7
            }
        }
        RelayRd {
            id: pwr
            host: root.host
            objectName: "rd-pwr"
            label: "POWER"
            cardKey: "pwr"
            clickable: true
            accessibleName: (root.pct < 0 ? qsTr("Power: mains") : qsTr("Battery %1 %%2").arg(root.pct).arg(root.host.charging ? qsTr(", charging") : ""))
                            + qsTr(". Opens the Control Hub")
            onClicked: Ui.openHub("")
            Row {
                spacing: 2
                Repeater {
                    model: 6
                    Rectangle {
                        required property int index
                        readonly property bool on: root.pct >= 0 && index < Math.ceil(root.pct / (100 / 6))
                        width: 9; height: 9
                        color: on ? root.host.onInk : root.host.dimInk
                        opacity: on && index >= 3 ? [0.85, 0.7, 0.55][index - 3] : 1
                    }
                }
            }
            RelayReadout {
                text: root.pct < 0 ? "AC" : root.pct + "%"
                pixelSize: Theme.sizeLg
                spacing: 1.2
            }
        }
        RelayRd {
            host: root.host
            objectName: "rd-sys"
            label: "SYS"
            cardKey: "sys"
            clickable: true
            accessibleName: qsTr("CPU %1 %. Opens the system panel").arg(Math.round(root.host.cpu * 100))
            onClicked: Ui.openHub("system")
            RelayReadout { text: Math.round(root.host.cpu * 100) + "%"; spacing: 1.7 }
        }
        RelayRd {
            host: root.host
            objectName: "rd-net"
            label: "NET"
            cardKey: "net"
            clickable: true
            accessibleName: qsTr("Network %1. Opens the Wi-Fi panel").arg(root.link)
            onClicked: Ui.openHub("wifi")
            RelayReadout {
                text: root.link.toUpperCase()
                color: NetworkService.state === "ok" ? Theme.text : Theme.muted
                spacing: 1.7
                maxWidth: 120
            }
        }
        RelayRd {
            host: root.host
            objectName: "rd-mem"
            label: "MEM"
            cardKey: "mem"
            clickable: true
            accessibleName: qsTr("Memory %1 % used. Opens the system panel").arg(Math.round(SystemStats.mem * 100))
            onClicked: Ui.openHub("system")
            RelayReadout { text: Math.round(SystemStats.mem * 100) + "%"; spacing: 1.7 }
        }
        Item {                                       // menu: SYS.CFG
            id: menu
            readonly property bool hot: menuMouse.containsMouse || activeFocus
            width: 44; height: 30
            activeFocusOnTab: true
            Accessible.role: Accessible.Button
            Accessible.name: qsTr("Settings")
            Accessible.onPressAction: Ui.settingsOpen = !Ui.settingsOpen
            Keys.onReturnPressed: Ui.settingsOpen = !Ui.settingsOpen
            Keys.onSpacePressed: Ui.settingsOpen = !Ui.settingsOpen
            Column {
                x: 16; y: 6
                spacing: 4
                Repeater {
                    model: [20, 13, 20]
                    Rectangle {
                        required property var modelData
                        width: modelData; height: 1.5
                        transformOrigin: Item.Left
                        scale: menu.hot ? 24 / modelData : 1
                        color: menu.hot ? root.host.onInk : Theme.text
                        Behavior on scale { NumberAnimation { duration: Theme.animMs(220); easing.type: Easing.OutCubic } }
                    }
                }
            }
            MouseArea {
                id: menuMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Ui.settingsOpen = !Ui.settingsOpen
            }
        }
    }

    // charging hatch over the POWER block (sandbox .rl-hatch): accent stripes that run while charging
    Item {
        x: row.x + pwr.x + pwr.width - 14 - 34
        y: 0
        width: 34; height: 8
        clip: true
        visible: root.host.barState === "charging"
        HazardBar {
            id: hatch
            width: 34 + 16; height: 8
            stripeColor: root.host.onInk
            stripeWidth: 3; stripeGap: 4
            NumberAnimation on x { from: 0; to: -14; duration: 800; loops: Animation.Infinite; running: hatch.parent.visible && root.host.motion }
        }
    }
}
