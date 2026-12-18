import QtQuick
import QtQuick.Shapes
import qs.services

// Concentric orbital reticle (Figma Herdr/Reticle): segmented tick ring, 3 index pips, crosshair.
// mode: "idle" (muted, static) | "working" (nominal, slow breath) | "needs" (signal, quicker breath) | "fault" (warning, static).
// The breath runs on the render thread and only while visible; reduced motion keeps it static. It is a finite cue, not a
// loop (DESIGN.md: zero continuous animation at rest): 3 breaths when work starts, ~9 s of quicker breaths when an agent
// needs you, then the glyph holds still. Agents often work for hours; a forever breath kept the bar rendering every frame.
Item {
    id: root

    property string mode: "idle"
    property real size: 16
    readonly property color ink: mode === "needs" ? Theme.signal
                               : mode === "fault" ? Theme.warning
                               : mode === "working" ? Theme.nominal : Theme.muted
    readonly property color pipInk: mode === "working" ? Theme.text : ink
    readonly property bool breathing: (mode === "working" || mode === "needs") && root.visible && !!Window.window && Window.window.visible && !Theme.reducedMotion
    readonly property int halfBreathMs: Theme.animMs(mode === "needs" ? 900 : 1600)
    readonly property int breaths: mode === "needs" ? 5 : 3

    implicitWidth: size
    implicitHeight: size
    Accessible.role: Accessible.Indicator
    Accessible.name: mode === "needs" ? qsTr("Agents need you")
                   : mode === "fault" ? qsTr("Herdr fault")
                   : mode === "working" ? qsTr("Agents working") : qsTr("Agents idle")

    // (re)start on a new mode or when the reticle comes back on screen; stop and hold otherwise
    function cue() { if (breathing) breath.restart(); else { breath.stop(); glyph.opacity = 1 } }
    onBreathingChanged: cue()
    onModeChanged: cue()
    Component.onCompleted: cue()

    Item {
        id: glyph
        anchors.fill: parent

        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: root.ink
                strokeWidth: 1
                fillColor: "transparent"
                strokeStyle: ShapePath.DashLine
                dashPattern: [2.2, 1.8]
                PathAngleArc {
                    centerX: root.size / 2; centerY: root.size / 2
                    radiusX: root.size / 2 - 1; radiusY: root.size / 2 - 1
                    startAngle: 0; sweepAngle: 360
                }
            }
        }

        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            scale: root.size / 20
            transformOrigin: Item.TopLeft
            ShapePath {   // three index pips at 0°, 120°, 240°, pointing in
                strokeColor: "transparent"
                fillColor: root.pipInk
                PathSvg { path: "M8.4 0.8 L11.6 0.8 L10 3.4 Z M18.77 13.21 L17.17 15.99 L15.72 13.3 Z M2.83 15.99 L1.23 13.21 L4.28 13.3 Z" }
            }
            ShapePath {   // crosshair
                strokeColor: root.ink
                strokeWidth: 20 / root.size
                fillColor: "transparent"
                PathSvg { path: "M10 6.5V8.5M10 11.5V13.5M6.5 10H8.5M11.5 10H13.5" }
            }
        }

        Rectangle {
            width: 2; height: 2; radius: 1
            anchors.centerIn: parent
            color: root.ink
        }
    }

    // calm breath: 1.0 ↔ 0.45, a few times, ending at full opacity
    SequentialAnimation {
        id: breath
        loops: root.breaths
        OpacityAnimator { target: glyph; from: 1.0; to: 0.45; duration: root.halfBreathMs; easing.type: Easing.InOutSine }
        OpacityAnimator { target: glyph; from: 0.45; to: 1.0; duration: root.halfBreathMs; easing.type: Easing.InOutSine }
    }
}
