import QtQuick
import QtQuick.Shapes
import QtQuick.Effects
import qs.services
import qs.components
import "InkMath.js" as IM

// MusicDisc — Inkform Music's record (HANDOVER §3.1): circle-masked art that is the only rotating layer (rotation is
// a plain binding to host.angle), grooves, a fixed two-lobe sheen, edge + inner shadow, and the hub. Paused art
// desaturates; a track change dips the disc to 0.9. Drag around the centre to scratch (8 s per turn), release
// keeps the speed; double-click toggles play.
Item {
    id: disc
    required property var host               // MusicStage
    property real size: 340
    readonly property real r: size / 2
    width: size
    height: size + gapBelow + readout.height
    readonly property real gapBelow: Math.min(54, size * 0.16)

    Item {
        id: face
        width: disc.size
        height: disc.size
        transformOrigin: Item.Center

        Item {
            id: artSrc
            anchors.fill: parent
            visible: false
            layer.enabled: true
            Rectangle { anchors.fill: parent; color: Theme.surface }
            LineIcon {
                visible: art.status !== Image.Ready
                anchors.centerIn: parent
                width: disc.size * 0.18; height: width
                name: "note"
                color: Theme.muted
                rotation: disc.host.angle * 180 / Math.PI
            }
            Image {
                id: art
                anchors.centerIn: parent
                width: parent.width * 1.02
                height: width
                source: disc.host.artUrl || CoverService.url(disc.host.player.artist, disc.host.player.album)
                sourceSize: Qt.size(512, 512)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                smooth: true
                rotation: disc.host.angle * 180 / Math.PI
            }
        }
        Rectangle { id: circle; anchors.fill: parent; radius: width / 2; visible: false; layer.enabled: true; antialiasing: true }
        MultiEffect {
            anchors.fill: parent
            source: artSrc
            maskEnabled: true
            maskSource: circle
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1.0
            saturation: disc.host.playing ? 0 : -0.45
            brightness: disc.host.playing ? 0 : -0.25
            Behavior on saturation { NumberAnimation { duration: Theme.animMs(600) } }
            Behavior on brightness { NumberAnimation { duration: Theme.animMs(600) } }
        }

        // grooves every 4 px, faint
        Repeater {
            model: Math.max(0, Math.floor((disc.r - 36) / 4))
            Rectangle {
                required property int index
                readonly property real gr: disc.r - 6 - index * 4
                x: disc.r - gr; y: disc.r - gr
                width: gr * 2; height: gr * 2
                radius: gr
                color: "transparent"
                border.width: 1
                border.color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.12)
                antialiasing: true
            }
        }
        // fixed two-lobe sheen (does not rotate: the record looks lit from one side) + inner shadow
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: "transparent"
                fillGradient: ConicalGradient {
                    centerX: disc.r; centerY: disc.r; angle: 35
                    GradientStop { position: 0.0; color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.0) }
                    GradientStop { position: 0.12; color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.09) }
                    GradientStop { position: 0.25; color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.0) }
                    GradientStop { position: 0.5; color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.0) }
                    GradientStop { position: 0.62; color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.07) }
                    GradientStop { position: 0.75; color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.0) }
                    GradientStop { position: 1.0; color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.0) }
                }
                PathAngleArc { centerX: disc.r; centerY: disc.r; radiusX: disc.r; radiusY: disc.r; startAngle: 0; sweepAngle: 360 }
            }
            ShapePath {
                strokeColor: "transparent"
                fillGradient: RadialGradient {
                    centerX: disc.r; centerY: disc.r; centerRadius: disc.r
                    focalX: disc.r; focalY: disc.r; focalRadius: 0
                    GradientStop { position: 0.82; color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0) }
                    GradientStop { position: 1.0; color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.45) }
                }
                PathAngleArc { centerX: disc.r; centerY: disc.r; radiusX: disc.r; radiusY: disc.r; startAngle: 0; sweepAngle: 360 }
            }
        }
        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: "transparent"
            border.width: 1
            border.color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.22)
            antialiasing: true
        }
        // hub
        Rectangle {
            anchors.centerIn: parent
            width: 64; height: 64; radius: 32
            color: Theme.base
            antialiasing: true
            Rectangle { anchors.centerIn: parent; width: 8; height: 8; radius: Theme.radiusMd; color: Theme.signal; antialiasing: true }
        }

        SequentialAnimation {
            id: swap
            NumberAnimation { target: face; property: "scale"; to: 0.9; duration: Theme.animMs(220); easing.type: Easing.OutCubic }
            NumberAnimation { target: face; property: "scale"; to: 1; duration: Theme.animMs(220); easing.type: Easing.OutCubic }
        }

        // scratch: the art follows the pointer angle; each full turn seeks 8 s
        MouseArea {
            anchors.fill: parent
            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
            property real lx: 0
            property real ly: 0
            property real lt: 0
            Accessible.role: Accessible.Button
            Accessible.name: disc.host.playing ? qsTr("Pause (double-click the record)") : qsTr("Play (double-click the record)")
            Accessible.onPressAction: disc.host.player.togglePlay()
            onPressed: m => { lx = m.x; ly = m.y; lt = Date.now(); disc.host.scratchBegin() }
            onPositionChanged: m => {
                if (!pressed) return
                const now = Date.now(), d = IM.angleDelta(disc.r, disc.r, lx, ly, m.x, m.y)
                disc.host.scratchBy(d, Math.max(1, now - lt) / 1000)
                lx = m.x; ly = m.y; lt = now
            }
            onReleased: disc.host.scratchEnd()
            onCanceled: disc.host.scratchEnd()
            onDoubleClicked: disc.host.player.togglePlay()
        }
    }

    Connections {
        target: disc.host
        function onTrackKeyChanged() { if (!Theme.reducedMotion) swap.restart() }
    }

    Text {
        id: readout
        anchors { horizontalCenter: face.horizontalCenter; top: face.bottom; topMargin: disc.gapBelow }
        text: disc.host.rpmText
        color: Theme.textSecondary
        font { family: Theme.fontMono; pixelSize: disc.host.tLabel; letterSpacing: 1.6 }
    }
}
