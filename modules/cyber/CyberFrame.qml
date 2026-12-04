import QtQuick
import QtQuick.Shapes
import qs.services
import "CyberMath.js" as CM

// CyberFrame — the rail's chassis (sandbox .cb-frame / .cb-scan): filled band with chamfered ends and an optional socket
// dropping below it, glowing accent edge, vernier ticks, a data packet that rides the edge to the active sector with a
// velocity trail, the elastic tether while the rail is pulled, scanlines and the periodic light sweep. Boot draws the edge.
Item {
    id: frame
    property real thick: 40                       // rail thickness
    property real socketWidth: 0              // 0 = no socket
    property real packetX: 0
    property real trail: 0                    // px the trail streams behind the packet (signed)
    property real pull: 0                     // tether sag while pulling (px)
    property real pullX: width / 2
    property bool motion: true
    readonly property var p: CM.framePaths(width, thick, socketWidth)
    property real drawT: 1                    // boot: 0 → 1 draws the edge from the left

    function boot() {
        if (!frame.motion) { frame.drawT = 1; return }
        drawAnim.restart()
    }
    NumberAnimation { id: drawAnim; target: frame; property: "drawT"; from: 0; to: 1; duration: Theme.animMs(1100); easing.type: Easing.InOutQuart }

    Shape {   // fill (sandbox .cb-fill: surface at 90 %)
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        opacity: frame.motion ? Math.min(1, 0.25 + frame.drawT * 1.2) : 1
        ShapePath {
            strokeWidth: -1
            fillColor: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.9)
            PathSvg { path: frame.p.fill }
        }
    }

    Item {   // scanlines + sweep, clipped to the band
        width: frame.width; height: frame.thick
        clip: true
        Column {
            Repeater {
                model: Math.ceil(frame.thick / 3)
                Item {
                    width: frame.width; height: 3
                    Rectangle { y: 2; width: parent.width; height: 1; color: Qt.rgba(Theme.base.r * 0.4, Theme.base.g * 0.4, Theme.base.b * 0.4, 0.3) }
                }
            }
        }
        Rectangle {
            id: sweep
            width: 140; height: frame.thick; x: -160
            visible: frame.motion
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: "transparent" }
                GradientStop { position: 0.5; color: Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.22) }
                GradientStop { position: 1; color: "transparent" }
            }
            SequentialAnimation on x {   // 7 s loop, sweeping only in its last 30 %
                running: frame.motion
                loops: Animation.Infinite
                PropertyAction { value: -160 }
                PauseAnimation { duration: Theme.animMs(4900) }
                NumberAnimation { from: -160; to: frame.width; duration: Theme.animMs(2100) }
            }
        }
    }

    Shape {   // strokes: dashes need the geometry renderer
        anchors.fill: parent
        ShapePath {   // ticks (stroke-dasharray 1 23 at width 3)
            strokeColor: Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.45)
            strokeWidth: 3
            fillColor: "transparent"
            strokeStyle: ShapePath.DashLine
            dashPattern: [1 / 3, 23 / 3]
            PathSvg { path: frame.p.ticks }
        }
        ShapePath {   // edge glow halo (stands in for the sandbox's gaussian glow filter)
            strokeColor: Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.22)
            strokeWidth: 5
            fillColor: "transparent"
            joinStyle: ShapePath.MiterJoin
            strokeStyle: frame.drawT < 1 ? ShapePath.DashLine : ShapePath.SolidLine
            dashPattern: [frame.p.edgeLength / 5, frame.p.edgeLength / 5]
            dashOffset: (1 - frame.drawT) * frame.p.edgeLength / 5
            PathSvg { path: frame.p.edge }
        }
        ShapePath {   // edge
            strokeColor: Theme.signal
            strokeWidth: 1.4
            fillColor: "transparent"
            joinStyle: ShapePath.MiterJoin
            strokeStyle: frame.drawT < 1 ? ShapePath.DashLine : ShapePath.SolidLine
            dashPattern: [frame.p.edgeLength / 1.4, frame.p.edgeLength / 1.4]
            dashOffset: (1 - frame.drawT) * frame.p.edgeLength / 1.4
            PathSvg { path: frame.p.edge }
        }
        ShapePath {   // socket (dashed second accent)
            strokeColor: frame.socketWidth > 0 ? Theme.nominal : "transparent"
            strokeWidth: 2
            fillColor: "transparent"
            strokeStyle: ShapePath.DashLine
            dashPattern: [5, 2, 1, 2]
            PathSvg { path: frame.p.socket || "M0 0" }
        }
        ShapePath {   // elastic tether while pulling
            strokeColor: frame.pull > 0.5 ? Theme.nominal : "transparent"
            strokeWidth: 1.5
            fillColor: "transparent"
            PathSvg { path: "M14 " + frame.thick + " Q" + frame.pullX + " " + (frame.thick + frame.pull * 2) + " " + (frame.width - 14) + " " + frame.thick }
        }
    }

    Rectangle {   // packet trail
        readonly property real len: Math.abs(frame.trail)
        visible: len > 1
        x: frame.trail > 0 ? frame.packetX - len : frame.packetX
        y: frame.thick - 1
        width: len; height: 2; radius: 1
        color: Theme.signal
        opacity: 0.9
    }
    Rectangle {   // packet glow + core
        x: frame.packetX - 5; y: frame.thick - 5
        width: 10; height: 10; radius: 5
        color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.22)
        Rectangle { anchors.centerIn: parent; width: 5.2; height: 5.2; radius: 2.6; color: Theme.text }
    }
}
