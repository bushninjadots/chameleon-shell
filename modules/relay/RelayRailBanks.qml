import QtQuick
import qs.services
import "RelayGeom.js" as RG
import "../PenWheel.js" as PenWheel

// RelayRailBanks — the vertical console's meter banks (RelayRail, left / right edge): the workspace bank stacked above
// the dip (click, drag to scrub, wheel to step, Tab + Return per cell), the 8-cell CPU load bank below it (lit from the
// dip outward, the last two hot, charge run while charging) and the play / pause key in the dip (right click: music).
Item {
    id: root

    required property var host
    required property var v                           // RG.vframe
    readonly property real c0: v.cC + 6               // banks start this far from the screen edge
    readonly property real bw: Math.max(16, v.T - c0 - 4)
    readonly property real bx: RG.vx(v, c0, bw)

    // ── workspaces ──
    Item {
        id: wsBank
        x: root.bx; y: root.v.cL + 10
        width: root.bw; height: Math.max(40, root.v.cx - 44 - y)
        readonly property int n: root.host.wsCount
        readonly property real step: (height + 4) / n
        function idxAt(py) { return Math.max(0, Math.min(n - 1, Math.floor(py / step))) }

        Repeater {
            model: wsBank.n
            delegate: Item {
                id: cell
                required property int index
                readonly property int wsId: index + 1
                readonly property bool active: root.host.activeWs === wsId
                readonly property int wins: root.host.windowsOn(wsId)
                readonly property bool hot: activeFocus || (wsMouse.containsMouse && wsMouse.hoverIdx === index)
                y: index * wsBank.step
                width: wsBank.width
                height: wsBank.step - 4
                opacity: root.host.bootIn(600 + index * 40, 450)

                activeFocusOnTab: true
                Accessible.role: Accessible.Button
                Accessible.name: qsTr("Workspace %1, %2 windows").arg(wsId).arg(wins)
                Accessible.onPressAction: Hypr.focusWorkspace(wsId)
                Keys.onReturnPressed: Hypr.focusWorkspace(wsId)
                Keys.onEnterPressed: Hypr.focusWorkspace(wsId)
                Keys.onSpacePressed: Hypr.focusWorkspace(wsId)

                Rectangle {
                    anchors.fill: parent
                    color: cell.active ? root.host.onInk : root.host.a(Theme.text, cell.wins > 0 ? 0.14 : 0.07)
                    border.width: 1
                    border.color: cell.hot ? root.host.onInk : cell.active ? root.host.onInk : root.host.dimInk
                    Behavior on color { ColorAnimation { duration: Theme.animMs(200) } }
                }
                Text {
                    anchors.centerIn: parent
                    text: root.host.pad2(cell.wsId)
                    color: cell.active ? Theme.base : cell.wins > 0 ? Theme.text : Theme.muted
                    font.family: Theme.fontMono
                    font.pixelSize: cell.height >= 14 ? Theme.sizeSm : Theme.sizeXs
                    font.weight: cell.active ? Font.Bold : Font.Medium
                }
                Row {                                  // window pips along the cell's inner end
                    x: root.v.right ? 3 : parent.width - width - 3
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2
                    Repeater {
                        model: Math.min(cell.wins, 3)
                        Rectangle { width: 3; height: 3; color: cell.active ? Theme.base : root.host.on2Ink }
                    }
                }
            }
        }
        MouseArea {
            id: wsMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.SizeVerCursor
            readonly property int hoverIdx: containsMouse ? wsBank.idxAt(mouseY) : -1
            function go(py) { const id = wsBank.idxAt(py) + 1; if (id !== root.host.activeWs) Hypr.focusWorkspace(id) }
            onPressed: mouse => go(mouse.y)
            onPositionChanged: mouse => { if (pressed) go(mouse.y) }
            property real acc: 0
            onWheel: wheel => { const r = PenWheel.take(acc, wheel); acc = r.acc; if (r.steps) Hypr.focusWorkspace(r.steps < 0 ? "e+1" : "e-1") }
        }
    }

    // ── play / pause in the dip ──
    Item {
        id: play
        objectName: "relay-play"
        readonly property bool hot: playMouse.containsMouse || activeFocus
        readonly property real room: Math.max(18, root.v.T - root.v.dip - 6)
        x: RG.vx(root.v, root.v.dip + 4, room); y: root.v.cx - 14
        width: room; height: 28
        opacity: root.host.bootIn(1000, 900)
        activeFocusOnTab: true
        Accessible.role: Accessible.Button
        Accessible.name: (MprisService.hasPlayer ? MprisService.title : qsTr("No player")) + qsTr(", play or pause")
        Accessible.onPressAction: MprisService.togglePlay()
        Keys.onReturnPressed: MprisService.togglePlay()
        Keys.onEnterPressed: MprisService.togglePlay()
        Keys.onSpacePressed: MprisService.togglePlay()
        onActiveFocusChanged: activeFocus ? root.host.showCard("audio", play) : root.host.hideCard()
        Rectangle {
            anchors.centerIn: parent
            width: 9; height: 9; rotation: 45
            color: MprisService.playing ? root.host.onInk : "transparent"
            border.width: 1
            border.color: play.hot || MprisService.playing ? root.host.onInk : Theme.muted
        }
        MouseArea {
            id: playMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: mouse => mouse.button === Qt.RightButton ? Ui.openHub("music") : MprisService.togglePlay()
            onContainsMouseChanged: containsMouse ? root.host.showCard("audio", play) : root.host.hideCard()
        }
    }

    // ── CPU load ──
    Item {
        id: loadBank
        x: root.bx; y: root.v.cx + 44
        width: root.bw; height: Math.max(40, root.v.cR - 10 - y)
        readonly property int lit: Math.round(root.host.cpu * 8)
        readonly property real step: (height + 4) / 8
        readonly property bool chargeRun: root.host.barState === "charging" && root.host.motion
        property real phase: 0
        NumberAnimation on phase { from: 0; to: 1; duration: Theme.animMs(1600); loops: Animation.Infinite; running: loadBank.chargeRun }
        Accessible.role: Accessible.ProgressBar
        Accessible.name: qsTr("CPU load %1 %").arg(Math.round(root.host.cpu * 100))
        Repeater {
            model: 8
            delegate: Rectangle {
                id: lc
                required property int index
                readonly property bool on: index < loadBank.lit
                readonly property bool hot: on && index >= 6
                readonly property real u: ((loadBank.phase - index * 0.0625) % 1 + 1) % 1
                y: index * loadBank.step
                width: loadBank.width; height: loadBank.step - 4
                opacity: root.host.bootIn(600 + (index + wsBank.n) * 40, 450)
                color: hot ? root.host.onInk : on ? root.host.on2Ink : root.host.a(Theme.text, 0.07)
                border.width: 1
                border.color: hot ? root.host.onInk : on ? root.host.on2Ink : root.host.dimInk
                Behavior on color { ColorAnimation { duration: Theme.animMs(200) } }
                Rectangle {
                    anchors.fill: parent
                    visible: loadBank.chargeRun
                    color: Theme.signal
                    opacity: lc.u < 0.4 ? lc.u / 0.4 : (1 - lc.u) / 0.6
                }
            }
        }
    }
}
