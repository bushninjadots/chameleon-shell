pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell.Services.Mpris
import qs.services
import qs.components
import "ReactorGeom.js" as G

// ReactorMain — the panel's player column (sandbox .rx-main): NOW PLAYING header, title / artist — album, a bar
// spectrum (SpectrumVis), the scrub bar, transport (shuffle · prev · play · next · loop) and the player list where the
// sandbox kept its queue (MPRIS has no queue: picking a row makes that player the active one).
ColumnLayout {
    id: main
    required property var host
    spacing: 0
    readonly property var players: MprisService.players
    readonly property int playerIndex: main.players.indexOf(MprisService.activePlayer)

    component Key: Text {
        color: Qt.rgba(main.host.ink.r, main.host.ink.g, main.host.ink.b, 0.85)
        font.family: Theme.fontMono
        font.pixelSize: Theme.sizeXs
        font.letterSpacing: 1.4
        elide: Text.ElideRight
    }
    component Time: Text { color: Theme.textSecondary; font.family: Theme.fontMono; font.pixelSize: Theme.sizeSm; font.features: Theme.fontFeatures }
    component Btn: Item {
        id: btn
        property string glyph: "play"
        property string label: ""
        property bool on: false
        property bool primary: false
        property bool chip: false
        signal activated()
        implicitWidth: btn.primary ? 40 : 30
        implicitHeight: 28
        activeFocusOnTab: true
        Accessible.role: Accessible.Button
        Accessible.name: btn.label
        Accessible.onPressAction: btn.activated()
        Keys.onSpacePressed: btn.activated()
        Keys.onReturnPressed: btn.activated()
        Shape {
            anchors.fill: parent
            visible: btn.primary
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: "transparent"
                fillColor: btnArea.containsMouse ? main.host.ink2 : main.host.ink
                PathSvg { path: "M 0 0 L " + btn.width + " 0 L " + btn.width + " " + btn.height * 0.65 + " L " + btn.width * 0.75 + " " + btn.height + " L 0 " + btn.height + " Z" }
            }
        }
        ReactorGlyph {
            x: btn.chip ? 8 : (btn.width - width) / 2
            y: (btn.height - height) / 2
            width: btn.primary ? 15 : 14
            height: width
            name: btn.glyph
            color: btn.primary ? Theme.base : (btn.on || btnArea.containsMouse ? main.host.ink : Theme.textSecondary)
        }
        Rectangle { anchors.fill: parent; color: "transparent"; border.width: 1; border.color: Theme.signal; visible: btn.activeFocus }
        MouseArea { id: btnArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: btn.activated() }
    }

    RowLayout {
        Layout.fillWidth: true
        Key { text: qsTr("AUD.SYS // NOW PLAYING"); Layout.fillWidth: true }
        Key { text: "SRC " + G.pad2(main.playerIndex + 1) + "/" + G.pad2(main.players.length); visible: main.players.length > 0 }
    }
    Text {
        Layout.fillWidth: true
        Layout.topMargin: 8
        text: MprisService.title
        color: Theme.text
        font.family: Theme.fontDisplay
        font.pixelSize: Theme.sizeXl
        font.weight: main.host.relay ? Font.Medium : Font.Bold
        font.letterSpacing: main.host.relay ? 2 : 0.4
        elide: Text.ElideRight
    }
    Text {
        Layout.fillWidth: true
        text: [MprisService.artist, MprisService.album].filter(s => s).join(" — ") || (MprisService.hasPlayer ? "" : qsTr("Start a player to light the reactor"))
        color: Theme.textSecondary
        font.family: Theme.font
        font.pixelSize: Theme.sizeMd
        font.letterSpacing: 0.6
        elide: Text.ElideRight
    }
    SpectrumVis {
        Layout.fillWidth: true
        Layout.preferredHeight: 24
        Layout.topMargin: 9
        Layout.bottomMargin: 5
        style: "bars"
        wanted: main.host.panelOpen && MprisService.playing
    }

    // scrub
    RowLayout {
        Layout.fillWidth: true
        spacing: 8
        Time { text: G.fmt(main.host.pos) }
        Item {
            id: scrub
            Layout.fillWidth: true
            implicitHeight: 12
            activeFocusOnTab: MprisService.canSeek
            Accessible.role: Accessible.Slider
            Accessible.name: qsTr("Track position")
            Keys.onLeftPressed: MprisService.seek(-5)
            Keys.onRightPressed: MprisService.seek(5)
            Rectangle { y: 5; width: parent.width; height: 2; color: main.host.dim }
            Rectangle { y: 5; width: parent.width * main.host.prog; height: 2; color: main.host.progInk }
            Rectangle { x: parent.width * main.host.prog - 1; y: 1; width: 3; height: 10; color: scrub.activeFocus ? Theme.signal : Theme.text }
            MouseArea {
                anchors.fill: parent
                enabled: MprisService.canSeek
                preventStealing: true
                cursorShape: Qt.PointingHandCursor
                function seekAt(mx) { MprisService.seekTo(Math.max(0, Math.min(1, mx / width)) * MprisService.length) }
                onPressed: mouse => seekAt(mouse.x)
                onPositionChanged: mouse => { if (pressed) seekAt(mouse.x) }
            }
        }
        Time { text: "-" + G.fmt(Math.max(0, main.host.len - main.host.pos)) }
    }

    // transport
    RowLayout {
        Layout.fillWidth: true
        Layout.topMargin: 6
        spacing: 4
        Btn { glyph: "shuffle"; label: qsTr("Shuffle"); on: MprisService.shuffle; onActivated: MprisService.toggleShuffle() }
        Btn { glyph: "prev"; label: qsTr("Previous"); onActivated: MprisService.previous() }
        Btn { glyph: MprisService.playing ? "pause" : "play"; primary: true; label: MprisService.playing ? qsTr("Pause") : qsTr("Play"); onActivated: MprisService.togglePlay() }
        Btn { glyph: "next"; label: qsTr("Next"); onActivated: MprisService.next() }
        Item { Layout.fillWidth: true }
        Btn {
            id: loopBtn
            readonly property string mode: MprisService.loopStatus === MprisLoopState.Track ? "ONE" : MprisService.loopStatus === MprisLoopState.Playlist ? "ALL" : "OFF"
            glyph: "loop"
            chip: true
            label: qsTr("Repeat: ") + loopBtn.mode
            on: loopBtn.mode !== "OFF"
            implicitWidth: loopRow.implicitWidth + 16
            onActivated: MprisService.cycleLoop()
            Rectangle { anchors.fill: parent; color: loopBtn.on ? Qt.rgba(main.host.ink.r, main.host.ink.g, main.host.ink.b, 0.14) : "transparent"; border.width: 1; border.color: loopBtn.on ? main.host.ink : main.host.dim; z: -1 }
            Row { id: loopRow; x: 8; anchors.verticalCenter: parent.verticalCenter; spacing: 6; Item { width: 14; height: 14 } Text { text: "LOOP " + loopBtn.mode; color: loopBtn.on ? main.host.ink : Theme.textSecondary; font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs; font.letterSpacing: 1.2; anchors.verticalCenter: parent.verticalCenter } }
        }
    }

    Item { Layout.fillHeight: true }

    // players (the sandbox queue)
    Repeater {
        model: main.players.slice(0, 3)
        Item {
            id: row
            required property var modelData
            readonly property bool current: row.modelData === MprisService.activePlayer
            Layout.fillWidth: true
            implicitHeight: 20
            activeFocusOnTab: true
            Accessible.role: Accessible.Button
            Accessible.name: qsTr("Use player ") + (row.modelData.identity || "")
            Accessible.onPressAction: MprisService.select(row.modelData)
            Keys.onSpacePressed: MprisService.select(row.modelData)
            Keys.onReturnPressed: MprisService.select(row.modelData)
            Rectangle { width: 2; height: parent.height; color: main.host.ink2; visible: row.current }
            Rectangle { anchors.fill: parent; color: "transparent"; border.width: 1; border.color: Theme.signal; visible: row.activeFocus }
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 6
                anchors.rightMargin: 4
                spacing: 8
                Rectangle { implicitWidth: 10; implicitHeight: 10; radius: 5; color: row.modelData.isPlaying ? main.host.ink2 : "transparent"; border.width: 1; border.color: main.host.ink2 }
                Text { text: row.modelData.identity || "?"; color: row.current || rowArea.containsMouse ? Theme.text : Theme.textSecondary; font.family: Theme.font; font.pixelSize: Theme.sizeMd; font.weight: Font.Medium }
                Text { Layout.fillWidth: true; text: row.modelData.trackTitle || ""; color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: Theme.sizeSm; elide: Text.ElideRight }
                Text { text: row.modelData.isPlaying ? "PLAY" : "IDLE"; color: Theme.textSecondary; font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs }
            }
            MouseArea { id: rowArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: MprisService.select(row.modelData) }
        }
    }
}
