import QtQuick
import qs.services
import qs.components
import qs.modules.island

// Live status dot + Wi-Fi LineIcon inside BarWell. Faults switch to warning + [!]. Click opens its popup
// (modules/island/NetPopup: Wi-Fi, networks, VPN, Bluetooth).
Module {
    id: root
    readonly property bool connected: NetworkService.connected
    readonly property bool limited: NetworkService.state === "limited"
    readonly property bool healthy: connected && !limited
    readonly property bool full: density === "full" && !compactPressure
    readonly property string rates: "↑" + mbs(NetworkService.txRate) + " ↓" + mbs(NetworkService.rxRate)
    readonly property bool open: popupHost.open
    implicitWidth: well.implicitWidth
    implicitHeight: well.implicitHeight
    activeFocusOnTab: root.bar !== null && !Ui.editMode
    Accessible.role: Accessible.Button
    Accessible.name: !root.connected ? "Network offline, open Wi-Fi" : root.limited ? "Network limited, open Wi-Fi" : "Network connected, open Wi-Fi"
    Accessible.onPressAction: root.openPanel()
    Keys.onSpacePressed: root.openPanel()
    Keys.onReturnPressed: root.openPanel()

    function openPanel() { popupHost.toggle() }
    IslandPopupHost { id: popupHost; module: root; pageKey: "net"; popup: Qt.resolvedUrl("../island/NetPopup.qml") }
    function mbs(b) { return b >= 1048576 ? (b / 1048576).toFixed(1) + "M" : (b / 1024).toFixed(0) + "K" }

    NetDemand { rates: root.full && root.effectiveVisible }
    BarWell {
        id: well
        mod: root
        active: root.open
        fault: !root.healthy
        hovered: mouse.containsMouse
        pressed: mouse.pressed
        focused: root.activeFocus

        Grid {
            columns: root.vertical ? 1 : 4
            rowSpacing: 3
            columnSpacing: Theme.spaceSm
            horizontalItemAlignment: Grid.AlignHCenter
            verticalItemAlignment: Grid.AlignVCenter
            Rectangle {
                width: 6; height: 6; radius: Theme.radiusSm
                color: root.accentName ? root.accentColor : Theme.nominal
                visible: root.healthy
            }
            LineIcon {
                name: "wifi"
                width: 13; height: 13
                color: root.healthy ? Theme.text : Theme.warning
            }
            BarLabel {
                id: netWord
                visible: root.density !== "icon"
                text: !root.connected ? "[!] OFF" : root.limited ? "[!] LIM" : (root.vertical || root.density === "compact" || root.compactPressure) ? "OK" : "NET // OK"
                ignoreTextOverride: !root.healthy
                baseColor: root.healthy ? Theme.text : Theme.warning
                font.pixelSize: root.vertical ? Theme.sizeXs : Theme.sizeMd
                strong: true
                // R5: a status change drops the new word in where you look (no toast); instant under reduced motion
                transform: Translate { id: netDrop }
                onTextChanged: if (Theme.reducedMotion) { netMorph.stop(); netDrop.y = 0 } else netMorph.restart()
                NumberAnimation { id: netMorph; target: netDrop; property: "y"; from: -5; to: 0; duration: Theme.animMs(180); easing.type: Easing.OutCubic }
            }
            BarLabel {   // icon-only density: the fault still reads as [!] (warnings always carry the marker)
                visible: root.density === "icon" && !root.healthy
                text: "[!]"
                baseColor: Theme.warning
                ignoreTextOverride: true
                font.pixelSize: Theme.sizeXs
                strong: true
            }
            BarLabel {
                visible: !root.vertical && root.full && root.connected
                text: root.rates
                baseColor: Theme.textSecondary
                font.pixelSize: Theme.sizeSm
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
