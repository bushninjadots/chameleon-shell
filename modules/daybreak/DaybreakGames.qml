pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components
import qs.modules.games

// DaybreakGames — your games (modules/games/GamesBody), opening out of the Faultline bar's gamepad: the button takes the
// panel's colour and the panel starts at its edge, so the two read as one shape. It lives in the bar's own window
// (DaybreakBar makes room and takes the keys while `open`). `area` is the room it may use, in the parent's coordinates.
Item {
    id: root
    required property Item host
    property rect area: Qt.rect(0, 0, 1920, 600)

    readonly property Item button: host.rowFace ? host.rowFace.gamesHit : null
    readonly property bool open: DaybreakState.gamesOpen(host.screen ? host.screen.name : "")
    readonly property rect at: {   // the gamepad, in the parent's coordinates (the extra reads keep this following the layout)
        const b = root.button, moved = [host.x, host.y, host.width, host.height, b ? b.x + b.width + b.height : 0, b && b.parent ? b.parent.x + b.parent.width : 0]
        if (!b || !moved.length) return Qt.rect(0, 0, 0, 0)
        const p = b.mapToItem(host, 0, 0)
        return Qt.rect(host.x + p.x, host.y + p.y, b.width, b.height)
    }
    readonly property real pad: 10
    readonly property real screenW: host.screen ? host.screen.width : 1920
    readonly property real maxH: Math.min(520, area.height - pad * 2 - 6)

    visible: root.open
    width: root.open && body.item ? Math.min(body.item.panelW, area.width) : 0
    height: root.open && body.item ? body.item.implicitHeight + pad * 2 : 0
    x: Math.round(host.vertical ? (host.edge === "left" ? at.x + at.width : at.x - width)
                                : Math.max(area.x, Math.min(area.x + area.width - width, at.x + at.width / 2 - width / 2)))
    y: Math.round(!host.vertical ? (host.atBottom ? at.y - height : at.y + at.height)
                                 : Math.max(area.y, Math.min(area.y + area.height - height, at.y)))
    Keys.onEscapePressed: DaybreakState.closeGames()
    Component.onDestruction: if (root.open) DaybreakState.closeGames()

    Rectangle { anchors.fill: parent; color: Theme.surface; radius: Theme.corner(10) }
    MouseArea { anchors.fill: parent }   // a click between the controls stays here
    Loader {
        id: body
        x: root.pad; y: root.pad
        width: root.width - root.pad * 2
        active: root.open
        onLoaded: Qt.callLater(reveal.play)
        sourceComponent: GamesBody {
            screenW: root.screenW
            maxH: root.maxH
            active: root.open
            onDone: DaybreakState.closeGames()
        }
    }
    PixelReveal { id: reveal; anchors.fill: parent; z: 10; cut: 8; color: Theme.surface; fromTop: !root.host.atBottom }
}
