import QtQuick
import QtQuick.Shapes
import qs.services

// HazardBar — 45-degree diagonal tactical hazard stripes (compact default 84x8).
// Variants: "signal" (vermilion), "nominal" (lime), "warning" (amber), "decor" (neutral ink: decoration, never a state).
Item {
    id: root

    property string variant: "signal"          // "signal" | "nominal" | "warning" | "decor"
    property color stripeColor: variant === "nominal" ? Theme.nominal
                              : variant === "warning" ? Theme.warning
                              : variant === "decor" ? Theme.decor
                              : Theme.signal
    property color backgroundColor: "transparent"
    property real stripeWidth: 5
    property real stripeGap: 5
    property real intensity: Math.max(0, Math.min(1, Number(ShellState.barValue("top", "hazardIntensity") ?? 1)))

    implicitWidth: 84
    implicitHeight: 8
    clip: true

    Rectangle {
        anchors.fill: parent
        color: root.backgroundColor
    }

    Shape {
        anchors.fill: parent
        opacity: Math.max(0, Math.min(1, root.intensity))
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            fillColor: root.stripeColor
            strokeColor: "transparent"
            strokeWidth: 0

            PathSvg {
                path: {
                    const w = Math.round(root.width)
                    const h = Math.round(root.height)
                    const sw = Math.max(1, root.stripeWidth)
                    const step = sw + Math.max(1, root.stripeGap)
                    if (w <= 0 || h <= 0) return ""
                    const parts = []
                    for (let x = -h; x < w + h; x += step) {
                        const x0 = x
                        const x1 = x + sw
                        const x2 = x + sw + h
                        const x3 = x + h
                        parts.push("M" + x0 + "," + h + "L" + x1 + "," + h + "L" + x2 + ",0L" + x3 + ",0Z")
                    }
                    return parts.join("")
                }
            }
        }
    }
}
