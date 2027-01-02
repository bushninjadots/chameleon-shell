import QtQuick
import qs.services
import qs.components
import qs.modules.island

// Live status dot + Wi-Fi or cable LineIcon inside BarWell. Faults switch to warning + [!]. Click opens its popup
// (modules/island/NetPopup: Wi-Fi, networks, VPN, Bluetooth).
Module {
    id: root
    readonly property bool connected: NetworkService.connected
    readonly property bool limited: NetworkService.state === "limited"
    readonly property bool healthy: connected && !limited
    readonly property bool wired: connected && NetworkService.wired
    // a fault keeps its [!]; on a rail that mark sits over the short word
    readonly property string said: !connected ? (vertical ? "[!]\n" + root.word("Off") : "[!] " + root.word("Offline")) : limited ? (vertical ? "[!]\n" + root.word("Net") : "[!] " + root.word("No internet"))
        : wired ? (vertical ? "LAN" : root.word("Wired")) : full && !vertical && NetworkService.ssid ? NetworkService.ssid : root.word(vertical ? "Wifi" : "Wi-Fi")
    tip: bar && bar.popouts ? "" : (!connected ? qsTr("No network") : limited ? qsTr("Connected, but no internet") : wired ? qsTr("Wired network") : qsTr("Wi-Fi: %1").arg(NetworkService.ssid || qsTr("connected"))) + qsTr(" · click for networks")
    readonly property bool full: density === "full" && !compactPressure
    readonly property string rates: "↑" + mbs(NetworkService.txRate) + " ↓" + mbs(NetworkService.rxRate)
    readonly property bool open: popupHost.open
    implicitWidth: well.implicitWidth
    implicitHeight: well.implicitHeight
    activeFocusOnTab: root.bar !== null && !Ui.editMode
    Accessible.role: Accessible.Button
    Accessible.name: !root.connected ? "Network offline, open Wi-Fi" : root.limited ? "Connected without internet, open Wi-Fi" : (root.wired ? "Wired network" : "Wi-Fi " + NetworkService.ssid) + " connected, open Wi-Fi"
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
            columns: root.vertical ? 1 : Math.max(1, (root.healthy ? 1 : 0) + 1 + (root.density !== "icon" || !root.healthy ? 1 : 0) + (root.full && root.connected ? 1 : 0))   // Grid still spaces out hidden columns
            rowSpacing: 3
            columnSpacing: 6
            horizontalItemAlignment: Grid.AlignHCenter
            verticalItemAlignment: Grid.AlignVCenter
            Rectangle {
                width: 6; height: 6; radius: 3
                color: root.accentName ? root.accentColor : Theme.nominal
                visible: root.healthy
            }
            LineIcon {
                name: root.wired ? "ethernet" : "wifi"
                width: 13; height: 13
                color: root.healthy ? Theme.text : Theme.warning
            }
            BarLabel {
                id: netWord
                property bool settled: false                                     // an animation started before the item is built would stop short of its end
                Component.onCompleted: settled = true
                visible: root.density !== "icon"
                text: root.said
                width: root.vertical ? implicitWidth : Math.min(implicitWidth, 150)
                elide: Text.ElideRight
                horizontalAlignment: Text.AlignHCenter
                ignoreTextOverride: !root.healthy
                baseColor: root.healthy ? Theme.text : Theme.warningInk
                font.pixelSize: root.vertical ? Theme.sizeXs : Theme.sizeMd
                strong: true
                // R5: a status change drops the new word in where you look (no toast); instant under reduced motion
                transform: Translate { id: netDrop }
                onTextChanged: if (Theme.reducedMotion) { netMorph.stop(); netDrop.y = 0 } else if (netWord.settled) netMorph.restart()
                NumberAnimation { id: netMorph; target: netDrop; property: "y"; from: -5; to: 0; duration: Theme.animMs(180); easing.type: Easing.OutCubic }
            }
            BarLabel {   // icon-only density: the fault still reads as [!] (warnings always carry the marker)
                visible: root.density === "icon" && !root.healthy
                text: "[!]"
                baseColor: Theme.warningInk
                ignoreTextOverride: true
                font.pixelSize: Theme.sizeXs
                strong: true
            }
            BarLabel {
                visible: !root.vertical && root.full && root.connected
                text: root.rates
                width: Math.max(implicitWidth, rateSpace.advanceWidth)   // the usual rates fit without moving the neighbours
                TextMetrics { id: rateSpace; font.family: Theme.font; font.pixelSize: Theme.sizeSm; font.letterSpacing: 0.5; text: "↑000K ↓000K" }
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
