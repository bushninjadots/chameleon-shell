import QtQuick
import QtQuick.Shapes
import qs.services
import "RelayGeom.js" as RG

// RelayWingLine — the console silhouette: hairline wing (draws itself on boot), vernier ticks, the dotted floor
// shadow, a glow under the line in focus lock, a stepped pulse in critical, and a runner dot that travels the
// wing while the bar is live (playing / charging / focus / critical). At rest (idle) nothing moves.
Item {
    id: root

    required property var host
    readonly property var g: host.g
    readonly property var pts: RG.wingPoints(g)
    readonly property string wingPath: RG.svg(pts)
    readonly property real len: Math.max(1, RG.length(pts))
    readonly property real draw: {
        const t = host.bootIn(0, 1400)
        return t < 0.5 ? 4 * t * t * t : 1 - Math.pow(-2 * t + 2, 3) / 2
    }

    property real pulse: 1
    SequentialAnimation {
        running: root.host.critical && root.host.motion
        loops: Animation.Infinite
        onRunningChanged: if (!running) root.pulse = 1
        PropertyAction { target: root; property: "pulse"; value: 0.35 }
        PauseAnimation { duration: Theme.animMs(600) || 600 }   // `|| 600`: never a zero-length infinite loop
        PropertyAction { target: root; property: "pulse"; value: 1 }
        PauseAnimation { duration: Theme.animMs(600) || 600 }
    }

    Shape {
        anchors.fill: parent
        opacity: root.pulse

        ShapePath {                               // focus lock glow (sandbox drop-shadow on the wing)
            strokeColor: root.host.focusLock ? root.host.a(Theme.signal, 0.28) : "transparent"
            strokeWidth: 4
            fillColor: "transparent"
            joinStyle: ShapePath.MiterJoin
            PathSvg { path: root.wingPath }
        }
        ShapePath {                               // the wing
            strokeColor: root.host.lineInk
            strokeWidth: 1.3
            fillColor: "transparent"
            joinStyle: ShapePath.MiterJoin
            strokeStyle: root.draw < 1 ? ShapePath.DashLine : ShapePath.SolidLine
            dashPattern: [root.len / 1.3, root.len / 1.3]
            dashOffset: (1 - root.draw) * root.len / 1.3
            Behavior on strokeColor { ColorAnimation { duration: Theme.animMs(220) } }
            PathSvg { path: root.wingPath }
        }
    }
    Shape {
        anchors.fill: parent
        opacity: root.host.bootIn(600, 600)
        ShapePath {                               // vernier ticks
            strokeColor: root.host.dimInk
            strokeWidth: 1
            fillColor: "transparent"
            PathSvg { path: RG.ticks(root.g) }
        }
        ShapePath {                               // dotted console floor
            strokeColor: root.host.dimInk
            strokeWidth: 1
            fillColor: "transparent"
            strokeStyle: ShapePath.DashLine
            dashPattern: [1, 4]
            PathSvg { path: RG.shadow(root.g) }
        }
    }

    // runner: a dot in the second accent travelling the wing at 140 px/s
    PathInterpolator {
        id: interp
        path: Path { PathSvg { path: root.wingPath } }
    }
    NumberAnimation {
        id: run
        target: interp; property: "progress"; from: 0; to: 1
        duration: Math.round(root.len / 140 * 1000)
        loops: Animation.Infinite
        running: root.host.motion && root.host.barState !== "idle" && root.host.boot >= 1
    }
    Rectangle {
        visible: run.running
        x: interp.x - 4; y: interp.y - 4
        width: 8; height: 8; radius: 4
        color: root.host.a(root.host.on2Ink, 0.25)
        Rectangle { anchors.centerIn: parent; width: 4; height: 4; radius: 2; color: root.host.on2Ink }
    }
}
