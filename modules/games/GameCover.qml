pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Widgets
import qs.services
import qs.components
import "../../components/FileUrl.js" as FileUrl

// GameCover — one upright cover on the shelf. Without a picture it is a plate with the game's name. The chosen one has the
// signal corner brackets; a click chooses, a second click (or a double click) plays.
Item {
    id: tile
    required property var game
    property bool chosen: false
    property bool pinned: false
    property bool playing: false
    signal picked()
    signal played()

    width: 100; height: 150
    Accessible.role: Accessible.Button
    Accessible.name: tile.game.name
    Accessible.onPressAction: tile.picked()

    ClippingRectangle {
        anchors { fill: parent; margins: 4 }
        radius: Theme.corner(6)
        color: Theme.elevated
        opacity: tile.game.installed === false ? 0.5 : 1
        Item {
            anchors.fill: parent
            visible: img.status !== Image.Ready
            LineIcon { x: 8; y: 8; width: 16; height: 16; name: "gamepad"; color: Theme.textSecondary }
            ChamLabel {
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 8 }
                text: tile.game.name
                font.pixelSize: Theme.sizeMd
                wrapMode: Text.Wrap; elide: Text.ElideRight; maximumLineCount: 5
            }
        }
        Image {
            id: img
            anchors.fill: parent
            source: tile.game.cover ? FileUrl.of(tile.game.cover) : ""
            sourceSize: Qt.size(200, 300)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }
        Rectangle {   // hover
            anchors.fill: parent
            color: Theme.text
            opacity: ma.containsMouse && !tile.chosen ? 0.12 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.animMs(110) } }
        }
        Rectangle {   // still downloading
            visible: tile.game.progress >= 0
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            height: 22
            color: Theme.scrim
            ChamLabel { x: 6; y: 3; text: Math.round(tile.game.progress * 100) + " %"; font.pixelSize: Theme.sizeRead }
            Rectangle { y: 18; width: parent.width * Math.max(0, Math.min(1, tile.game.progress)); height: 4; color: Theme.text }
        }
    }
    Rectangle {
        visible: tile.playing || tile.pinned
        x: parent.width - width - 9; y: 9
        width: 18; height: 18; radius: Theme.corner(6)
        color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.78)
        Rectangle { visible: tile.playing; anchors.centerIn: parent; width: 7; height: 7; radius: width / 2; color: Theme.nominal }
        LineIcon { visible: !tile.playing; anchors.centerIn: parent; width: 11; height: 11; name: "star"; color: Theme.text; fill: Theme.text }
    }
    CornerBrackets { anchors.fill: parent; visible: tile.chosen; bracketSize: 14; strokeWidth: 2; chamfer: 0 }
    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: tile.picked()
        onDoubleClicked: tile.played()
    }
}
