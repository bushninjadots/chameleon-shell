pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell.Services.Mpris
import qs.services
import qs.components
import qs.modules.bento

// ShardPlayerCard — the pen.dev shell sandbox's expanded media island, on Chameleon tokens and real MPRIS:
// chamfered cover (a slowly turning disc while playing with no art), large title, artist, seek line,
// prev / play / next with a cut-corner play key, elapsed / length, live spectrum and the player picker.
// Picked with the player module override `playerStyle: "shard"` (PlayerBody).
ColumnLayout {
    id: root
    required property var panel
    readonly property var player: MprisService.activePlayer
    readonly property bool loaded: MprisService.hasPlayer
    readonly property bool playing: MprisService.playing
    readonly property bool busy: seek.scrubbing
    readonly property string trackKey: JSON.stringify([player?.dbusName, MprisService.title, MprisService.artist, MprisService.length])
    spacing: 10

    function playerName(item) { return item?.identity || item?.desktopEntry || qsTr("Media player") }

    RowLayout {
        spacing: 12
        Layout.fillWidth: true

        Item {
            id: art
            visible: root.panel.inkCover !== true
            clip: true
            readonly property bool hasArt: cover.status === Image.Ready
            readonly property real c: width * 16 / 60
            Layout.preferredWidth: 104
            Layout.preferredHeight: 104
            Layout.alignment: Qt.AlignTop

            Image {
                id: cover
                visible: false
                source: root.loaded ? MprisService.artUrl : ""
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                sourceSize: Qt.size(160, 160)
                width: art.width; height: art.height
            }
            Shape {   // the cut-corner frame stays still; only the disc inside it turns
                id: frame
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeColor: Theme.hairline
                    strokeWidth: 1
                    fillColor: art.hasArt ? "transparent" : Theme.elevated
                    fillItem: art.hasArt ? cover : null
                    startX: 0; startY: 0
                    PathLine { x: art.width - art.c; y: 0 }
                    PathLine { x: art.width; y: art.c }
                    PathLine { x: art.width; y: art.height }
                    PathLine { x: art.c; y: art.height }
                    PathLine { x: 0; y: art.height - art.c }
                    PathLine { x: 0; y: 0 }
                }
            }
            Shape {   // no art: a hub and a groove arc, so the turn reads; it stops where it is when paused
                id: disc
                visible: !art.hasArt
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeWidth: 0
                    strokeColor: "transparent"
                    fillColor: Theme.base
                    PathAngleArc { centerX: art.width / 2; centerY: art.height / 2; radiusX: art.width * 0.15; radiusY: art.width * 0.15; startAngle: 0; sweepAngle: 360 }
                }
                ShapePath {
                    strokeWidth: 1.5
                    strokeColor: Theme.hairline
                    fillColor: "transparent"
                    capStyle: ShapePath.RoundCap
                    PathAngleArc { centerX: art.width / 2; centerY: art.height / 2; radiusX: art.width * 0.3; radiusY: art.width * 0.3; startAngle: -20; sweepAngle: 70 }
                }
                RotationAnimator on rotation {
                    from: 0; to: 360; duration: Theme.animMs(8000) || 8000; loops: Animation.Infinite
                    running: !art.hasArt && root.playing && root.visible && !Theme.reducedMotion
                }
            }
        }

        ColumnLayout {
            spacing: 3
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            BentoLabel {
                text: !root.loaded ? qsTr("Media") : root.playing ? qsTr("Playing · %1").arg(root.playerName(root.player)) : qsTr("Paused · %1").arg(root.playerName(root.player))
                color: root.playing ? Theme.nominal : Theme.textSecondary
                font.pixelSize: Theme.sizeRead
                Layout.fillWidth: true
            }
            BentoLabel {
                text: root.loaded ? MprisService.title : qsTr("Nothing playing")
                font.pixelSize: Theme.sizeXl
                font.weight: Font.Bold
                maximumLineCount: 2
                wrapMode: Text.Wrap
                elide: Text.ElideRight
                Layout.fillWidth: true
            }
            BentoLabel {
                visible: root.loaded && text !== ""
                text: MprisService.artist
                font.pixelSize: Theme.sizeMd
                color: Theme.textSecondary
                Layout.fillWidth: true
            }
            Item { Layout.fillHeight: true; Layout.minimumHeight: 4 }
            BentoMediaSeek {
                id: seek
                visible: root.loaded && MprisService.length > 0
                Layout.fillWidth: true
                trackKey: root.trackKey
                position: MprisService.position
                duration: MprisService.length
                seekable: MprisService.canSeek && duration > 0
                onSeekRequested: seconds => MprisService.seekTo(seconds)
            }
            RowLayout {
                visible: root.loaded
                spacing: 4
                Layout.fillWidth: true
                TransportKey { glyph: "prev"; label: qsTr("Previous track"); enabled: !!root.player?.canGoPrevious; onActivated: MprisService.previous() }
                TransportKey { glyph: root.playing ? "pause" : "play"; primary: true; label: root.playing ? qsTr("Pause") : qsTr("Play"); enabled: !!root.player?.canTogglePlaying; onActivated: MprisService.togglePlay() }
                TransportKey { glyph: "next"; label: qsTr("Next track"); enabled: !!root.player?.canGoNext; onActivated: MprisService.next() }
                Item { Layout.fillWidth: true }
                BentoLabel {
                    visible: MprisService.length > 0
                    text: qsTr("%1 / %2").arg(seek.formatTime(seek.displayPosition)).arg(seek.formatTime(MprisService.length))
                    font.pixelSize: Theme.sizeRead
                    color: Theme.textSecondary
                }
            }
        }
    }

    // a fixed 26 px row while a player is loaded: play/pause fades the bars instead of resizing the island
    Loader {
        active: root.loaded
        visible: active
        Layout.fillWidth: true
        Layout.preferredHeight: active ? 26 : 0
        opacity: root.playing ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.animMs(180); easing.type: Easing.OutCubic } }
        sourceComponent: SpectrumVis {
            implicitHeight: 26
            wanted: root.visible && root.panel.visible && root.playing
        }
    }

    Loader {
        active: MprisService.players.length > 1
        visible: active
        Layout.fillWidth: true
        Layout.preferredHeight: active ? 26 : 0
        sourceComponent: ChameleonSelect {
            model: [qsTr("Automatic")].concat(MprisService.players.map(p => root.playerName(p)))
            currentIndex: MprisService.players.findIndex(p => p.dbusName === MprisService.selectedPlayer) + 1
            displayText: currentIndex > 0 ? currentText : qsTr("Auto · %1").arg(root.playerName(root.player))
            Accessible.name: qsTr("Playback source")
            onActivated: index => MprisService.select(index > 0 ? MprisService.players[index - 1] : null)
        }
    }

    // One transport key: 30×26 hit area, glyph on the 14 grid. The primary key is a filled block with its
    // bottom-right corner cut (the sandbox's play button).
    component TransportKey: Item {
        id: key
        required property string glyph
        required property string label
        property bool primary: false
        signal activated()
        readonly property color ink: !key.enabled ? Theme.muted : key.primary ? Theme.base : hit.containsMouse || hit.activeFocus ? Theme.signal : Theme.text
        Layout.preferredWidth: key.primary ? 38 : 30
        Layout.preferredHeight: 26
        Shape {
            visible: key.primary
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeWidth: hit.activeFocus ? 1 : 0
                strokeColor: hit.activeFocus ? Theme.signal : "transparent"
                fillColor: !key.enabled ? Theme.elevated : hit.pressed ? Theme.textSecondary : Theme.text
                startX: 0; startY: 0
                PathLine { x: key.width; y: 0 }
                PathLine { x: key.width; y: key.height * 0.65 }
                PathLine { x: key.width * 0.75; y: key.height }
                PathLine { x: 0; y: key.height }
                PathLine { x: 0; y: 0 }
            }
        }
        Shape {
            anchors.centerIn: parent
            width: 12; height: 12
            preferredRendererType: Shape.CurveRenderer
            Accessible.ignored: true
            ShapePath {
                strokeColor: key.ink
                strokeWidth: 1.25
                fillColor: key.ink
                joinStyle: ShapePath.RoundJoin
                scale: Qt.size(12 / 14, 12 / 14)
                PathSvg {
                    path: key.glyph === "play" ? "M 3 1.5 L 12 7 L 3 12.5 Z"
                        : key.glyph === "pause" ? "M 3 2 L 6 2 L 6 12 L 3 12 Z M 8 2 L 11 2 L 11 12 L 8 12 Z"
                        : key.glyph === "next" ? "M 2 2 L 9 7 L 2 12 Z M 11.5 2 L 11.5 12"
                        : "M 12 2 L 5 7 L 12 12 Z M 2.5 2 L 2.5 12"
                }
            }
        }
        PanelAction {
            id: hit
            anchors.fill: parent
            label: key.label
            enabled: key.enabled
            hoverEnabled: true
            cursorShape: key.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            Accessible.role: Accessible.Button
            onActivated: key.activated()
        }
    }
}
