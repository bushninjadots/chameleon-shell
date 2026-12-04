import QtQuick
import Quickshell.Hyprland
import qs.services
import "../PenWheel.js" as PenWheel

// RelayBanks — the console's two segmented meter banks and their tags (sandbox .rl-bank / .rl-tags):
//   left  "SECTOR METER": one skewed cell per workspace (click, drag to scrub, wheel to step), window pips under it,
//         the active cell fills with the accent and sweeps in when the workspace changes;
//   right "LOAD METER": 8 cells lit by CPU load, the top two hot; while charging a charge pulse runs through them.
Item {
    id: root

    required property var host
    readonly property var g: host.g
    readonly property real bankW: Math.max(40, g.cx - 44 - (g.cL + 10))
    readonly property real cellH: 18
    readonly property real skew: 0.625               // tan(32°): sandbox skewX(-32deg)
    readonly property matrix4x4 skewM: Qt.matrix4x4(1, -skew, 0, skew * cellH / 2, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1)

    // bank labels sit between the screen edge and the wing: only when the thickness leaves room for them
    component Label: RelayMicro {
        visible: root.g.yW >= 11
        y: root.host.yAt(root.g.yW - 11, implicitHeight)
        font.letterSpacing: 1.9
        opacity: root.host.bootIn(1000, 900)
    }
    Label { text: "SECTOR METER"; x: root.g.cL - root.g.sl - 4 - width }
    Label { text: "LOAD METER"; x: root.g.cR + root.g.sl + 4 }

    // ── workspaces ──
    Item {
        id: wsBank
        x: root.g.cL + 10; y: root.host.yAt(root.g.yC + 5, root.cellH)
        width: root.bankW; height: root.cellH
        readonly property int n: root.host.wsCount
        readonly property real step: (width + 4) / n
        function idxAt(px) { return Math.max(0, Math.min(n - 1, Math.floor(px / step))) }

        Repeater {
            model: wsBank.n
            delegate: Item {
                id: cell
                required property int index
                readonly property int wsId: index + 1
                readonly property bool active: root.host.activeWs === wsId
                readonly property int wins: root.host.windowsOn(wsId)
                readonly property bool hot: activeFocus || (wsMouse.containsMouse && wsMouse.hoverIdx === index)
                property real sweep: 1
                x: index * wsBank.step
                width: wsBank.step - 4
                height: root.cellH
                opacity: root.host.bootIn(600 + index * 40, 450)
                transform: Translate { y: -5 * (1 - cell.opacity) }

                activeFocusOnTab: true
                Accessible.role: Accessible.Button
                Accessible.name: qsTr("Workspace %1, %2 windows").arg(wsId).arg(wins)
                Accessible.onPressAction: Hypr.focusWorkspace(wsId)
                Keys.onReturnPressed: Hypr.focusWorkspace(wsId)
                Keys.onSpacePressed: Hypr.focusWorkspace(wsId)

                onActiveChanged: if (active && Theme.animMs(500) > 0) sweepAnim.restart()
                NumberAnimation { id: sweepAnim; target: cell; property: "sweep"; from: 0; to: 1; duration: Theme.animMs(500); easing.type: Easing.OutCubic }

                Rectangle {
                    anchors.fill: parent
                    transform: Matrix4x4 { matrix: root.skewM }
                    color: root.host.a(Theme.text, cell.wins > 0 ? 0.14 : 0.07)
                    border.width: 1
                    border.color: cell.hot ? root.host.onInk : root.host.dimInk
                }
                Rectangle {
                    anchors.fill: parent
                    visible: cell.active
                    color: root.host.onInk
                    transform: [Scale { xScale: cell.sweep }, Matrix4x4 { matrix: root.skewM }]
                }
                Text {
                    anchors.centerIn: parent
                    text: root.host.pad2(cell.wsId)
                    color: cell.active ? Theme.base : cell.wins > 0 ? Theme.text : Theme.muted
                    font.family: Theme.fontMono
                    font.pixelSize: Theme.sizeSm
                    font.weight: cell.active ? Font.Bold : Font.Medium
                    font.letterSpacing: 0.7
                }
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: root.g.flip ? -6 : parent.height + 3
                    spacing: 2
                    Repeater {
                        model: Math.min(cell.wins, 3)
                        Rectangle { width: 3; height: 3; color: root.host.on2Ink }
                    }
                }
            }
        }
        MouseArea {
            id: wsMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.SizeHorCursor
            readonly property int hoverIdx: containsMouse ? wsBank.idxAt(mouseX) : -1
            function go(px) { const id = wsBank.idxAt(px) + 1; if (id !== root.host.activeWs) Hypr.focusWorkspace(id) }
            onPressed: mouse => go(mouse.x)
            onPositionChanged: mouse => { if (pressed) go(mouse.x) }
            property real acc: 0
            onWheel: wheel => { const r = PenWheel.take(acc, wheel); acc = r.acc; if (r.steps) Hypr.focusWorkspace(r.steps < 0 ? "e+1" : "e-1") }
        }
    }

    // ── CPU load ──
    Item {
        id: loadBank
        x: root.g.cx + 44; y: root.host.yAt(root.g.yC + 5, root.cellH)
        width: root.bankW; height: root.cellH
        readonly property int lit: Math.round(root.host.cpu * 8)
        readonly property real step: (width + 4) / 8
        readonly property bool chargeRun: root.host.barState === "charging" && root.host.motion
        property real phase: 0
        NumberAnimation on phase { from: 0; to: 1; duration: Theme.animMs(1600); loops: Animation.Infinite; running: loadBank.chargeRun }

        Accessible.role: Accessible.ProgressBar
        Accessible.name: qsTr("CPU load %1 %").arg(Math.round(root.host.cpu * 100))

        Repeater {
            model: 8
            delegate: Item {
                id: lc
                required property int index
                readonly property bool on: index < loadBank.lit
                readonly property bool hot: on && index >= 6
                readonly property real u: ((loadBank.phase - index * 0.0625) % 1 + 1) % 1
                x: index * loadBank.step
                width: loadBank.step - 4
                height: root.cellH
                opacity: root.host.bootIn(600 + (index + wsBank.n) * 40, 450)
                transform: Translate { y: -5 * (1 - lc.opacity) }
                Rectangle {
                    anchors.fill: parent
                    transform: Matrix4x4 { matrix: root.skewM }
                    color: lc.hot ? root.host.onInk : lc.on ? root.host.on2Ink : root.host.a(Theme.text, 0.07)
                    border.width: 1
                    border.color: lc.hot ? root.host.onInk : lc.on ? root.host.on2Ink : root.host.dimInk
                    Behavior on color { ColorAnimation { duration: Theme.animMs(200) } }
                }
                Rectangle {                              // charge run (sandbox chargeRun keyframes: peak at 40 %)
                    anchors.fill: parent
                    visible: loadBank.chargeRun
                    transform: Matrix4x4 { matrix: root.skewM }
                    color: Theme.signal
                    opacity: lc.u < 0.4 ? lc.u / 0.4 : (1 - lc.u) / 0.6
                }
            }
        }
    }

    // ── keybind tags: binds that exist in ~/.config/hypr/hyprland.lua (◆ = the main modifier, Super by default):
    //   Super+Space launcher · Super+Tab workspace overview · Super+W wallpapers · the media Play/Pause key ──
    Row {
        x: wsBank.x + (root.bankW - width) / 2; y: root.host.yAt(root.g.yC + 32, 17)
        spacing: 10
        opacity: root.host.bootIn(1000, 900)
        RelayTag { label: "LAUNCH"; keys: "◆SPC"; ink: root.host.on2Ink; onActivated: root.host.toggleLauncher() }
        RelayTag { label: "OVERVIEW"; keys: "◆TAB"; ink: root.host.on2Ink; onActivated: Ui.workspaceOverviewOpen = !Ui.workspaceOverviewOpen }
    }
    Row {
        x: loadBank.x + (root.bankW - width) / 2; y: root.host.yAt(root.g.yC + 32, 17)
        spacing: 10
        opacity: root.host.bootIn(1000, 900)
        RelayTag { label: "WALLS"; keys: "◆W"; ink: root.host.onInk; onActivated: Ui.wallpaperOpen = !Ui.wallpaperOpen }
        RelayTag { label: "AUDIO"; keys: "PLAY"; ink: root.host.onInk; onActivated: MprisService.togglePlay() }
    }
}
