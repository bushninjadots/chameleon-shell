pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell.Widgets
import qs.services
import qs.components
import qs.modules.bento
import qs.modules.island
import "../../components/FileUrl.js" as FileUrl

// GameHero — the chosen game, large: its picture and your screenshots, when you last played, pin and PLAY. While it runs:
// for how long, GO TO GAME and CLOSE (which asks once more).
ClippingRectangle {
    id: hero
    property var game: null
    signal done()                               // the panel can close: the game starts, or you went to it
    readonly property bool playing: !!game && GameLibrary.runId === game.id
    readonly property bool starting: !!game && !playing && GameLibrary.starting === game.id
    readonly property bool pinned: !!game && GameLibrary.pins.includes(game.id)
    readonly property var pictures: !game ? [] : [game.hero || ""].concat(game.shots || []).filter(p => p)
    property int at: 0
    property bool sure: false
    readonly property string gameId: game ? game.id : ""
    onGameIdChanged: { at = 0; sure = false }
    function step(n) { if (pictures.length > 1) at = (at + n + pictures.length) % pictures.length }
    function play() {
        if (!game || starting) return
        if (playing) { GameLibrary.goTo(); done(); return }
        GameLibrary.play(game.id)
    }

    radius: Theme.corner(8)
    color: Theme.elevated

    Image {   // no wide picture: the cover's colours, far out of focus
        id: wash
        anchors.fill: parent
        visible: false
        source: hero.game && hero.game.cover && hero.pictures.length === 0 ? FileUrl.of(hero.game.cover) : ""
        sourceSize.width: 360
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
    }
    MultiEffect { anchors.fill: wash; source: wash; visible: wash.status === Image.Ready && hero.pictures.length === 0; blurEnabled: true; blur: 1; blurMax: 64; autoPaddingEnabled: false }
    Image {
        anchors.fill: parent
        source: hero.pictures.length ? FileUrl.of(hero.pictures[Math.min(hero.at, hero.pictures.length - 1)]) : ""
        sourceSize.width: 1440
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        retainWhileLoading: true
    }
    Rectangle {   // the words stay readable on any picture
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: Math.max(foot.height + 60, parent.height * 0.6)
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0) }
            GradientStop { position: 0.55; color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.72) }
            GradientStop { position: 1; color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.92) }
        }
    }

    Rectangle {   // ◀ 2 / 5 ▶
        visible: hero.pictures.length > 1
        anchors { right: parent.right; top: parent.top; margins: 10 }
        width: turn.width + 8; height: 26; radius: Theme.corner(6)
        color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.78)
        Row {
            id: turn
            anchors.centerIn: parent
            component Arrow: Item {
                id: arrow
                property int by: 1
                width: 24; height: 24
                LineIcon { anchors.centerIn: parent; width: 12; height: 12; rotation: arrow.by > 0 ? -90 : 90; name: "chevron"; color: Theme.text }
                PanelAction { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; label: arrow.by > 0 ? qsTr("Next picture") : qsTr("Previous picture"); onActivated: hero.step(arrow.by) }
            }
            Arrow { by: -1 }
            BentoLabel { anchors.verticalCenter: parent.verticalCenter; text: (hero.at + 1) + " / " + hero.pictures.length; font.pixelSize: Theme.sizeRead }
            Arrow {}
        }
    }

    RowLayout {
        id: foot
        visible: !!hero.game
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 16 }
        spacing: 8
        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignBottom
            spacing: 4
            RowLayout {
                visible: hero.playing
                spacing: 6
                Rectangle { implicitWidth: 7; implicitHeight: 7; radius: width / 2; color: Theme.nominal }
                BentoLabel { text: qsTr("Playing"); color: Theme.nominal; font.pixelSize: Theme.sizeRead }
            }
            BentoLabel { Layout.fillWidth: true; text: hero.game ? hero.game.name : ""; font.pixelSize: Math.round(Theme.sizeXl * 1.35); wrapMode: Text.Wrap; maximumLineCount: 2; font.letterSpacing: 0 }
            BentoLabel {
                Layout.fillWidth: true
                font.pixelSize: Theme.sizeMd; font.weight: Font.Normal
                text: !hero.game ? "" : hero.playing ? qsTr("Playing for %1").arg(GameLibrary.runTime)
                    : hero.starting ? qsTr("Starting. The first start can take a few minutes.")
                    : hero.game.progress >= 0 ? qsTr("Downloading, %1 % done").arg(Math.round(hero.game.progress * 100))
                    : hero.game.installed === false ? qsTr("Not fully installed yet") : GameLibrary.wordsFor(hero.game)
            }
            RowLayout {   // a folder game with more than one program: which one starts
                visible: !!hero.game && (hero.game.programs || []).length > 1 && !hero.playing
                spacing: 6
                BentoLabel { Layout.maximumWidth: 260; text: qsTr("Starts %1").arg(hero.game && hero.game.program ? hero.game.program.split("/").pop() : ""); color: Theme.textSecondary; font.weight: Font.Normal; elide: Text.ElideMiddle }
                IslandButton { text: qsTr("Use another"); implicitHeight: 20; onActivated: GameLibrary.nextProgram(hero.gameId) }
            }
        }
        IslandButton {
            visible: !hero.playing
            Layout.alignment: Qt.AlignBottom
            implicitWidth: 34; implicitHeight: 34
            label: hero.pinned ? qsTr("Unpin") : qsTr("Pin")
            selected: hero.pinned
            onActivated: GameLibrary.togglePin(hero.gameId)
            LineIcon { anchors.centerIn: parent; width: 15; height: 15; name: "star"; color: hero.pinned ? Theme.signal : Theme.text; fill: hero.pinned ? Theme.signal : "transparent" }
        }
        IslandButton {
            visible: hero.playing
            Layout.alignment: Qt.AlignBottom
            implicitHeight: 34; implicitWidth: 96
            text: hero.sure ? qsTr("Sure? Close") : qsTr("Close")
            onActivated: if (hero.sure) { hero.sure = false; GameLibrary.quit() } else { hero.sure = true; unsure.restart() }
            Timer { id: unsure; interval: 4000; onTriggered: hero.sure = false }
        }
        Rectangle {
            id: main
            readonly property bool can: !!hero.game && !hero.starting && (hero.game.installed !== false || hero.playing)
            Layout.alignment: Qt.AlignBottom
            implicitWidth: Math.max(108, mainRow.implicitWidth + 32); implicitHeight: 34
            radius: Theme.corner(6)
            color: !can ? Theme.surface : mainAct.containsMouse ? Theme.text : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.88)
            Row {
                id: mainRow
                anchors.centerIn: parent
                spacing: 8
                LineIcon { visible: main.can && !hero.playing; anchors.verticalCenter: parent.verticalCenter; width: 12; height: 12; name: "play"; color: Theme.base; fill: Theme.base }
                BentoLabel { text: hero.playing ? qsTr("Go to game") : hero.starting ? qsTr("Starting") : qsTr("Play"); font.pixelSize: Theme.sizeMd; color: main.can ? Theme.base : Theme.textSecondary }
            }
            PanelAction { id: mainAct; anchors.fill: parent; enabled: main.can; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; label: hero.playing ? qsTr("Go to the game") : qsTr("Play"); onActivated: hero.play() }
        }
    }
}
