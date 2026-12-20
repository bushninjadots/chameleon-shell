pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import QtQuick.Effects
import qs.services
import "ReactorGeom.js" as G

// ReactorVinyl — the dial as a record (layout.reactor.dial = "vinyl"): a dark disc with grooves that turns while
// playing, the album art as its label, a fixed light sheen across it and a tonearm whose stylus tracks the song from
// the outer groove to the run-out (it lifts off the record when paused). Click the label to play / pause; the press
// squish, hover lean and open kick follow the host like the HUD dial; hovering the label shows the action and the
// time (the scrub target while the ring is dragged). Rotations are GPU transforms; no repaints.
Item {
    id: vinyl
    required property var host
    readonly property real rad: vinyl.host.r0 * 1.02
    readonly property real s: vinyl.rad * 1.5
    readonly property real dir: vinyl.host.atLeft ? 1 : -1
    // the tonearm pivots above the record, on the side away from the bar
    readonly property real px: -vinyl.dir * vinyl.rad
    readonly property real py: -vinyl.rad
    readonly property real la: vinyl.rad * 1.1
    readonly property real armRest: G.armAngle(vinyl.px, vinyl.py, vinyl.la, vinyl.rad * 1.22)
    readonly property real armPlay: G.armAngle(vinyl.px, vinyl.py, vinyl.la, G.grooveRadius(vinyl.rad, vinyl.host.prog))
    readonly property real armTarget: MprisService.playing && vinyl.swapT >= 1 ? vinyl.armPlay : vinyl.armRest
    // a new track: the arm lifts, the record dips out and back in with the new label, then the arm lands again
    property real swapT: 1
    NumberAnimation { id: swapAnim; target: vinyl; property: "swapT"; from: 0; to: 1; duration: Theme.animMs(700); easing.type: Easing.InOutSine }
    Connections {
        target: MprisService
        function onTitleChanged() { if (vinyl.visible && vinyl.host.animate && Theme.animMs(700) > 0) swapAnim.restart() }
    }
    readonly property real dip: Math.sin(Math.PI * vinyl.swapT)
    // the arm follows its target in a small frame loop: the target moves every frame with the song, which would restart
    // a Behavior's animation each frame so it never moved. Lifts and lands in about half a second; reduced motion jumps.
    property real armNow: vinyl.armRest
    FrameAnimation {
        running: vinyl.visible && vinyl.host.animate && Math.abs(vinyl.armNow - vinyl.armTarget) > 0.05
        onTriggered: vinyl.armNow = G.approach(vinyl.armNow, vinyl.armTarget, 7, Math.min(0.05, frameTime))
    }
    width: vinyl.s * 2
    height: vinyl.s * 2
    x: vinyl.host.cx - vinyl.s + vinyl.host.leanX
    y: vinyl.host.cy - vinyl.s + vinyl.host.leanY
    scale: vinyl.host.rr / vinyl.host.r0 * (1 + 0.04 * vinyl.host.openKick - 0.03 * vinyl.host.swallow)

    Item {
        id: disc
        x: vinyl.s - vinyl.rad
        y: vinyl.s - vinyl.rad
        width: vinyl.rad * 2
        height: vinyl.rad * 2
        rotation: vinyl.host.angle * 4
        scale: 1 - 0.1 * vinyl.dip
        opacity: 1 - 0.45 * vinyl.dip
        Accessible.ignored: true
        Rectangle { anchors.fill: parent; radius: width / 2; color: Qt.darker(Theme.base, 3); antialiasing: true }
        Repeater {                                       // grooves
            model: 10
            Rectangle {
                required property int index
                readonly property real r: vinyl.rad * (0.47 + 0.05 * index)
                x: vinyl.rad - r
                y: vinyl.rad - r
                width: r * 2
                height: r * 2
                radius: r
                color: "transparent"
                border.width: 1
                border.color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, index % 3 === 0 ? 0.11 : 0.05)
                antialiasing: true
            }
        }
        Item {
            id: artSrc
            anchors.centerIn: parent
            width: vinyl.rad * 0.84
            height: width
            visible: false
            layer.enabled: true
            Rectangle { anchors.fill: parent; color: vinyl.host.accent }
            Image {
                anchors.fill: parent
                source: MprisService.artUrl
                sourceSize: Qt.size(200, 200)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
            }
        }
        Rectangle { id: mask; anchors.fill: artSrc; radius: width / 2; visible: false; layer.enabled: true; antialiasing: true }
        MultiEffect {
            anchors.fill: artSrc
            source: artSrc
            maskEnabled: true
            maskSource: mask
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1.0
        }
        Rectangle {                                      // label rim + a marker so the turn reads
            anchors.fill: artSrc
            radius: width / 2
            color: "transparent"
            border.width: 1.5
            border.color: vinyl.host.accent
            antialiasing: true
            Rectangle { x: parent.width / 2 - 2; y: 4; width: 4; height: 4; radius: 2; color: vinyl.host.accent2 }
        }
        Rectangle { anchors.centerIn: parent; width: 7; height: 7; radius: 3.5; color: Theme.text; antialiasing: true }
    }

    Shape {                                              // light sheen: fixed while the record turns under it
        x: disc.x
        y: disc.y
        width: disc.width
        height: disc.height
        preferredRendererType: Shape.CurveRenderer
        Accessible.ignored: true
        ShapePath {
            strokeColor: "transparent"
            fillGradient: ConicalGradient {
                centerX: vinyl.rad
                centerY: vinyl.rad
                angle: 35
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 0.07; color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.13) }
                GradientStop { position: 0.15; color: "transparent" }
                GradientStop { position: 0.5; color: "transparent" }
                GradientStop { position: 0.57; color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.08) }
                GradientStop { position: 0.65; color: "transparent" }
            }
            PathAngleArc { centerX: vinyl.rad; centerY: vinyl.rad; radiusX: vinyl.rad; radiusY: vinyl.rad; startAngle: 0; sweepAngle: 360 }
        }
    }
    Rectangle {                                          // outer edge
        x: disc.x
        y: disc.y
        width: disc.width
        height: disc.height
        radius: width / 2
        color: "transparent"
        border.width: 1
        border.color: Theme.hairline
        antialiasing: true
    }

    // tonearm: a rotated Item at the pivot; the stylus lands on the groove for the current position
    Item {
        id: arm
        x: vinyl.s + vinyl.px
        y: vinyl.s + vinyl.py
        transformOrigin: Item.TopLeft
        rotation: vinyl.host.animate ? vinyl.armNow : vinyl.armTarget
        Accessible.ignored: true
        Rectangle { y: -1.5; width: vinyl.la - 8; height: 3; radius: 1.5; color: Theme.textSecondary; antialiasing: true }
        Rectangle { x: vinyl.la - 12; y: -4; width: 14; height: 8; radius: 1; color: vinyl.host.accent; antialiasing: true }
    }
    Rectangle {
        x: arm.x - 8
        y: arm.y - 8
        width: 16
        height: 16
        radius: 8
        color: Theme.surface
        border.width: 1
        border.color: Theme.hairline
        Rectangle { anchors.centerIn: parent; width: 6; height: 6; radius: 3; color: Theme.textSecondary }
    }

    Item {                                               // the label plays / pauses; hover shows the action and the time
        id: label
        anchors.centerIn: parent
        width: vinyl.rad * 0.84
        height: width
        activeFocusOnTab: true
        readonly property bool hot: labelArea.containsMouse || label.activeFocus || vinyl.host.scrubbing
        Accessible.role: Accessible.Button
        Accessible.name: !MprisService.hasPlayer ? qsTr("No player") : MprisService.playing ? qsTr("Pause") : qsTr("Play")
        Accessible.description: MprisService.hasPlayer ? MprisService.title + (vinyl.host.len > 0 ? " · " + G.fmt(vinyl.host.shownPos) + " / " + G.fmt(vinyl.host.len) : "") : ""
        Accessible.onPressAction: MprisService.togglePlay()
        Keys.onSpacePressed: MprisService.togglePlay()
        Keys.onReturnPressed: MprisService.togglePlay()
        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.62)
            border.width: 1
            border.color: label.activeFocus ? Theme.signal : "transparent"
            opacity: label.hot ? 1 : 0
            visible: opacity > 0.01
            scale: labelArea.pressed ? 0.94 : 1
            Behavior on opacity { NumberAnimation { duration: Theme.animMs(140) } }
            Behavior on scale { NumberAnimation { duration: Theme.animMs(120); easing.type: Easing.OutCubic } }
            Column {
                anchors.centerIn: parent
                spacing: 2
                ReactorGlyph {
                    anchors.horizontalCenter: parent.horizontalCenter
                    visible: MprisService.hasPlayer && !vinyl.host.scrubbing
                    width: 12; height: 12
                    name: MprisService.playing ? "pause" : "play"
                    color: Theme.text
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: label.width * 0.8
                    horizontalAlignment: Text.AlignHCenter
                    text: !MprisService.hasPlayer ? "--:--" : G.fmt(vinyl.host.shownPos) + (vinyl.host.len > 0 ? " / " + G.fmt(vinyl.host.len) : "")
                    color: vinyl.host.scrubbing ? vinyl.host.progInk : Theme.text
                    font.family: Theme.fontMono
                    font.pixelSize: Theme.sizeSm
                    font.features: Theme.fontFeatures
                    fontSizeMode: Text.HorizontalFit
                    minimumPixelSize: Theme.sizeXs
                }
            }
        }
        MouseArea { id: labelArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: MprisService.togglePlay() }
    }
}
