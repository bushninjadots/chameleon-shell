import QtQuick
import QtQuick.Shapes
import qs.services

// HerdrMark — one agent / workspace status mark (herdr-notch StatusMark): square = needs you / fault, open ring =
// working (a short arc turns), dot = done / idle. "needs" breathes a halo outward so it reads first in a list.
// Motion only while visible and motion is on; reduced motion leaves the static glyph.
Item {
    id: root
    property string status: "idle"            // needs · fault · working · done · idle
    property real size: 7
    property color ink: status === "needs" ? Theme.signal : status === "fault" ? Theme.warning
                      : status === "working" ? Theme.nominal : Theme.muted
    readonly property bool square: status === "needs" || status === "fault"
    readonly property bool live: visible && !!Window.window && Window.window.visible && !Theme.reducedMotion

    implicitWidth: size; implicitHeight: size
    width: size; height: size

    Rectangle {   // needs: the halo expands and fades behind the square
        id: halo
        anchors.centerIn: parent
        width: root.size; height: root.size
        color: "transparent"
        border { width: 1; color: root.ink }
        visible: root.status === "needs" && root.live
        opacity: 0
    }
    ParallelAnimation {
        running: halo.visible
        loops: Animation.Infinite
        ScaleAnimator { target: halo; from: 1; to: 2.2; duration: Theme.animMs(1400); easing.type: Easing.OutCubic }
        OpacityAnimator { target: halo; from: 0.7; to: 0; duration: Theme.animMs(1400); easing.type: Easing.OutCubic }
    }

    Rectangle {   // needs / fault / done / idle
        anchors.fill: parent
        visible: root.status !== "working"
        radius: root.square ? 0 : width / 2
        color: root.ink
    }

    Shape {   // working: faint full ring plus a turning 120° arc
        id: ring
        anchors.fill: parent
        visible: root.status === "working"
        preferredRendererType: Shape.CurveRenderer
        readonly property real r: (root.size - 1.5) / 2
        ShapePath {
            strokeColor: Qt.rgba(root.ink.r, root.ink.g, root.ink.b, 0.35); strokeWidth: 1.5; fillColor: "transparent"
            PathAngleArc { centerX: root.size / 2; centerY: root.size / 2; radiusX: ring.r; radiusY: ring.r; startAngle: 0; sweepAngle: 360 }
        }
        ShapePath {
            strokeColor: root.ink; strokeWidth: 1.5; fillColor: "transparent"; capStyle: ShapePath.RoundCap
            PathAngleArc { centerX: root.size / 2; centerY: root.size / 2; radiusX: ring.r; radiusY: ring.r; startAngle: -90; sweepAngle: 120 }
        }
    }
    RotationAnimator {
        target: ring; from: 0; to: 360
        duration: Theme.animMs(1100)
        loops: Animation.Infinite
        running: root.status === "working" && root.live
        onRunningChanged: if (!running) ring.rotation = 0
    }

    Accessible.ignored: true
}
