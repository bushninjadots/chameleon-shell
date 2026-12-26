import QtQuick
import Quickshell.Widgets
import qs.services
import qs.components
import qs.modules.island
import "../../components/FileUrl.js" as FileUrl

// GamesModule — a gamepad beside the clock; click / Enter / Space opens your games (modules/games/GamesBody). While a game
// runs it shows that game's picture, a green dot and how long you have played; right-click goes to the game.
Module {
    id: root
    readonly property bool open: popupHost.open
    readonly property bool playing: GameLibrary.runId !== ""
    readonly property bool starting: !playing && GameLibrary.starting !== ""
    readonly property var game: playing ? GameLibrary.current : null
    readonly property string words: playing ? qsTr("Playing %1 for %2").arg(game ? game.name : qsTr("a game")).arg(GameLibrary.runTime)
        : starting ? qsTr("Starting %1").arg((GameLibrary.byId(GameLibrary.starting) || {}).name || "") : qsTr("Your games")
    function openPanel() { popupHost.toggle() }

    Connections {
        target: GameLibrary
        function onPanelAsked(output) {
            if (GameLibrary.panelTaken || !root.bar || root.effectiveVisible === false || (root.bar.outputName || "") !== output) return
            GameLibrary.panelTaken = true
            if (!root.open) root.openPanel()
        }
    }

    implicitWidth: well.implicitWidth
    implicitHeight: well.implicitHeight
    activeFocusOnTab: root.bar !== null && !Ui.editMode
    Accessible.role: Accessible.Button
    Accessible.name: root.words
    Accessible.onPressAction: root.openPanel()
    Keys.onSpacePressed: root.openPanel()
    Keys.onReturnPressed: root.openPanel()
    tip: root.open ? "" : root.playing ? root.words + qsTr(" · right-click to go to it") : root.words

    IslandPopupHost { id: popupHost; module: root; pageKey: "games"; popup: Qt.resolvedUrl("../island/GamesPopup.qml") }

    BarWell {
        id: well
        mod: root
        active: root.open
        hovered: mouse.containsMouse
        pressed: mouse.pressed
        focused: root.activeFocus

        Grid {
            columns: root.vertical || !root.playing ? 1 : root.density !== "icon" ? 3 : 2   // no gaps for what is not there
            rowSpacing: 3
            columnSpacing: 6
            horizontalItemAlignment: Grid.AlignHCenter
            verticalItemAlignment: Grid.AlignVCenter
            Item {
                width: cover.visible ? 13 : 16; height: cover.visible ? 18 : 16
                LineIcon {
                    id: pad
                    visible: !cover.visible
                    anchors.centerIn: parent
                    width: 16; height: 16
                    name: "gamepad"
                    color: Theme.text
                    SequentialAnimation on opacity {   // a slow blink while a game starts
                        running: root.starting && root.effectiveVisible && !Theme.reducedMotion
                        loops: Animation.Infinite
                        onRunningChanged: if (!running) pad.opacity = 1
                        NumberAnimation { to: 0.35; duration: Theme.animMs(600); easing.type: Easing.InOutSine }
                        NumberAnimation { to: 1; duration: Theme.animMs(600); easing.type: Easing.InOutSine }
                    }
                }
                ClippingRectangle {
                    id: cover
                    visible: root.playing && art.status === Image.Ready
                    anchors.fill: parent
                    radius: Theme.corner(2)
                    color: "transparent"
                    Image {
                        id: art
                        anchors.fill: parent
                        source: root.game && root.game.cover ? FileUrl.of(root.game.cover) : ""
                        sourceSize: Qt.size(52, 72)
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                    }
                }
            }
            Rectangle { visible: root.playing; width: 5; height: 5; radius: width / 2; color: Theme.nominal }
            BarLabel {
                visible: root.playing && root.density !== "icon"
                text: root.vertical ? GameLibrary.runTime.replace(" ", "\n") : GameLibrary.runTime
                font.pixelSize: root.vertical ? Theme.sizeXs : Theme.sizeSm
                horizontalAlignment: Text.AlignHCenter
            }
        }
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        enabled: !Ui.editMode
        onClicked: e => { if (e.button !== Qt.RightButton || !root.playing || !GameLibrary.goTo()) root.openPanel() }
    }
}
