import QtQuick
import qs.services
import qs.components

// GamesTile — one game in the Continue playing widget: large and first, or small beside it. A click plays it.
Item {
    id: tile
    required property var host
    required property string gameId
    required property bool big
    readonly property var game: GameLibrary.byId(gameId)
    readonly property var place: host.spots[gameId] ?? null
    readonly property bool wide: big && host.style === "picture"
    readonly property bool flying: host.flying.includes(gameId)
    readonly property bool usable: !!game && (game.installed !== false || GameLibrary.runId === gameId) && host.canPlay
    visible: place !== null && !!game
    opacity: flying ? 0 : come
    property real come: 1
    readonly property bool swaps: host.swapped.includes(gameId)      // changes places without ink: fades in where it goes
    onSwapsChanged: if (swaps) fadeIn.restart()
    NumberAnimation { id: fadeIn; target: tile; property: "come"; from: 0; to: 1; duration: Theme.animMs(220); easing.type: Easing.OutCubic }
    z: big ? 0 : 3
    x: place?.x ?? 0; y: place?.y ?? 0; width: place?.w ?? 0; height: place?.h ?? 0
    Behavior on x { enabled: !tile.big && !tile.flying && !tile.swaps && tile.host.sliding; NumberAnimation { duration: Theme.animMs(320); easing.type: Easing.OutCubic } }

    GamesPicture { id: pic; anchors.fill: parent; game: tile.game; wide: tile.wide }
    Rectangle {   // pointed at
        anchors.fill: parent; radius: pic.radius
        color: Theme.text
        opacity: act.containsMouse && tile.usable ? 0.1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.animMs(110) } }
    }
    Rectangle {   // still downloading
        visible: (tile.game?.progress ?? -1) >= 0
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 4 }
        height: 4; radius: height / 2
        color: Theme.scrim
        Rectangle { width: parent.width * Math.max(0, Math.min(1, tile.game?.progress ?? 0)); height: parent.height; radius: height / 2; color: Theme.text }
    }
    Rectangle {   // the play mark
        visible: opacity > 0
        opacity: tile.usable && !tile.wide && GameLibrary.runId !== tile.gameId && (act.containsMouse || act.activeFocus) ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.animMs(110) } }
        anchors.centerIn: parent
        width: Math.round(Math.max(22, Math.min(46, tile.width * 0.38))); height: width; radius: width / 2
        color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.86)
        LineIcon { anchors.centerIn: parent; width: Math.round(parent.width * 0.42); height: width; name: "play"; color: Theme.text; fill: Theme.text }
    }
    PanelAction {
        id: act
        anchors.fill: parent
        enabled: tile.usable && !tile.flying
        hoverEnabled: true
        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        label: GameLibrary.runId === tile.gameId ? qsTr("Go to %1").arg(tile.game?.name ?? "") : qsTr("Play %1").arg(tile.game?.name ?? "")
        onActivated: tile.host.play(tile.gameId)
    }
    readonly property bool pointed: !big && !flying && (act.containsMouse || act.activeFocus)
    onPointedChanged: { if (pointed) host.over = gameId; else if (host.over === gameId) host.over = "" }
    Component.onDestruction: if (host && host.over === gameId) host.over = ""
}
