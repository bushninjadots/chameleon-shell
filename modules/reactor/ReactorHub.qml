import QtQuick
import qs.services
import "ReactorGeom.js" as G

// ReactorHub — the play / pause hub at the centre of the Monolith and HUD dials (one component for both faces).
// Resting it shows the elapsed time over the action glyph; hovering shows the time left; while the ring is scrubbed it
// shows the target time in the progress ink; with no player it reads "--:--". The time shrinks to fit the hub
// (ReactorState.textSub down to sizeXs) so it never spills out of the circle at small dial sizes.
Rectangle {
    id: hub
    required property var host
    property real d: 30
    property color edge: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.18)
    property color edgeHot: Theme.signal
    property real fill: 0.86
    readonly property bool hot: hubArea.containsMouse || hub.activeFocus
    readonly property bool media: MprisService.hasPlayer
    readonly property bool timed: hub.host.len > 0
    width: hub.d; height: hub.d; radius: hub.d / 2
    color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, hub.fill)
    border.width: 1
    border.color: hub.host.scrubbing ? hub.host.progInk : hub.hot ? hub.edgeHot : hub.edge
    scale: hubArea.pressed ? 0.94 : hubArea.containsMouse ? 1.07 : 1
    Behavior on scale { NumberAnimation { duration: Theme.animMs(160); easing.type: Easing.OutCubic } }
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: !hub.media ? qsTr("No player") : MprisService.playing ? qsTr("Pause") : qsTr("Play")
    Accessible.description: hub.media ? MprisService.title + (hub.timed ? " · " + G.fmt(hub.host.shownPos) + " / " + G.fmt(hub.host.len) : "") : ""
    Accessible.onPressAction: MprisService.togglePlay()
    Keys.onSpacePressed: MprisService.togglePlay()
    Keys.onReturnPressed: MprisService.togglePlay()

    Column {
        anchors.centerIn: parent
        spacing: 1
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            width: hub.d * 0.9
            horizontalAlignment: Text.AlignHCenter
            text: !hub.media ? "--:--"
                : hub.host.scrubbing ? G.fmt(hub.host.shownPos)
                : hub.hot && hub.timed ? "-" + G.fmt(Math.max(0, hub.host.len - hub.host.pos))
                : G.fmt(hub.host.pos)
            color: hub.host.scrubbing ? hub.host.progInk : hub.media ? Theme.text : Theme.textSecondary
            font.family: Theme.fontMono
            font.pixelSize: ReactorState.textSub
            font.weight: Font.DemiBold
            font.features: Theme.fontFeatures
            fontSizeMode: Text.HorizontalFit
            minimumPixelSize: Theme.sizeXs
        }
        ReactorGlyph {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: hub.media
            width: Math.max(7, Math.min(11, hub.d * 0.26)); height: width
            name: MprisService.playing ? "pause" : "play"
            color: hub.hot ? Theme.text : hub.host.ink2
        }
    }
    MouseArea {
        id: hubArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: hub.media ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: MprisService.togglePlay()
    }
}
