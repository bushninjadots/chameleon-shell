import QtQuick
import Quickshell.Hyprland
import qs.services
import "Flip.js" as CM

// SectorTabs — slanted workspace tabs (from the Neon Noir rail): click to focus, wheel to step, press-and-drag to scrub.
// Occupied tabs light their number and show up to 4 window pips; the active one is a solid accent slab.
// clients: Hypr.clients — the host holds Hypr.windowUsers while it shows them.
Item {
    id: sec
    property var screen: null
    property var clients: []                   // Hypr.clients (held by the rail while visible)
    property color accentColor: Theme.signal
    readonly property var monitor: screen ? Hyprland.monitorFor(screen) : null
    readonly property int activeId: monitor && monitor.activeWorkspace ? monitor.activeWorkspace.id : 1
    readonly property int count: {
        let n = 5
        for (const ws of Hyprland.workspaces.values) if (ws.id > n && ws.id <= 10) n = ws.id
        return n
    }
    readonly property real cellW: 34
    readonly property real gap: 3
    readonly property real pad: 8
    readonly property real activeCenter: pad + (activeId - 1) * (cellW + gap) + cellW / 2
    implicitWidth: pad * 2 + count * cellW + (count - 1) * gap
    implicitHeight: 28

    function windowsOn(id) {
        let n = 0
        for (const c of sec.clients) if (c && c.workspace && c.workspace.id === id) n++
        return n
    }
    function go(id) {
        const t = Math.max(1, Math.min(sec.count, id))
        if (t !== sec.activeId) Hypr.focusWorkspace(t)
    }
    function idAt(x) { return Math.floor((x - sec.pad) / (sec.cellW + sec.gap)) + 1 }

    MouseArea {   // drag-scrub + wheel for the whole strip; cells handle keyboard
        anchors.fill: parent
        enabled: !Ui.editMode
        cursorShape: Qt.SizeHorCursor
        property bool scrub: false
        onPressed: mouse => { scrub = true; sec.go(sec.idAt(mouse.x)) }
        onPositionChanged: mouse => { if (scrub) { const id = sec.idAt(mouse.x); if (id >= 1 && id <= sec.count) sec.go(id) } }
        onReleased: scrub = false
        onCanceled: scrub = false
        onWheel: wheel => {
            const d = wheel.angleDelta.y !== 0 ? wheel.angleDelta.y : wheel.angleDelta.x
            if (d !== 0) sec.go(sec.activeId + (d > 0 ? -1 : 1))
        }
    }

    Repeater {
        model: sec.count
        Item {
            id: cell
            required property int index
            readonly property int wsId: index + 1
            readonly property bool active: wsId === sec.activeId
            readonly property int wins: sec.windowsOn(wsId)
            readonly property bool lit: cellHover.hovered || activeFocus
            x: sec.pad + index * (sec.cellW + sec.gap)
            y: 2
            width: sec.cellW; height: 22
            activeFocusOnTab: true
            Accessible.role: Accessible.Button
            Accessible.name: "Workspace " + wsId + (active ? ", active" : "") + (wins > 0 ? ", " + wins + " windows" : "")
            Accessible.onPressAction: sec.go(wsId)
            Keys.onPressed: event => {
                if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) { sec.go(cell.wsId); event.accepted = true }
            }
            HoverHandler { id: cellHover }

            Rectangle {   // skewX(-22deg) slab
                anchors.fill: parent
                antialiasing: true
                color: cell.active ? sec.accentColor
                     : cell.lit ? Qt.rgba(sec.accentColor.r, sec.accentColor.g, sec.accentColor.b, 0.12) : "transparent"
                border.width: 1
                border.color: cell.active || cell.lit ? sec.accentColor : Qt.rgba(sec.accentColor.r, sec.accentColor.g, sec.accentColor.b, 0.28)
                transform: Matrix4x4 { matrix: Qt.matrix4x4(1, -0.404, 0, 0.404 * 11, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1) }
                Behavior on color { ColorAnimation { duration: Theme.animMs(120) } }
            }
            Rectangle {   // active glow
                visible: cell.active
                anchors.fill: parent; anchors.margins: -3
                antialiasing: true
                color: "transparent"
                border.width: 3
                border.color: Qt.rgba(sec.accentColor.r, sec.accentColor.g, sec.accentColor.b, 0.25)
                transform: Matrix4x4 { matrix: Qt.matrix4x4(1, -0.404, 0, 0.404 * 14, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1) }
            }
            Text {
                anchors.centerIn: parent
                text: CM.pad2(cell.wsId)
                font.family: Theme.fontMono
                font.pixelSize: Theme.sizeMd
                font.bold: cell.active
                color: cell.active ? Theme.base : cell.wins > 0 ? Theme.text : Theme.textSecondary
            }
            Row {   // window pips
                anchors.horizontalCenter: parent.horizontalCenter
                y: parent.height + 2
                spacing: Theme.spaceXxs
                Repeater {
                    model: Math.min(cell.wins, 4)
                    Rectangle { width: 4; height: 2; color: Theme.nominal }
                }
            }
        }
    }
}
