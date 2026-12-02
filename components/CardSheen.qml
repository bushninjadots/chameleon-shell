import QtQuick
import QtQuick.Shapes
import qs.services

// CardSheen — pointer-following reflection for a card surface (design/master-spec.md §2.2 light, §2.4 restraint).
// Flat at rest. While the host reports the pointer over the card: a soft specular pool follows it, a broad diagonal
// reflection drifts against it (parallax, like light on glass), and the rim nearest the pointer catches the light.
// No timers and nothing at rest: the host's HoverHandler drives lit + pointer, so child controls keep their own hover.
// Reduced motion keeps the light but snaps the fade. Colours come from the Theme glass-sheen tokens.
Item {
    id: root
    property bool lit: false
    property point pointer: Qt.point(width / 2, height / 2)
    property real radius: 4
    property real rimWidth: 1.5

    property real fade: lit && width > 0 && height > 0 ? 1 : 0
    Behavior on fade { NumberAnimation { duration: Theme.animMs(root.lit ? 140 : 320); easing.type: Easing.OutCubic } }
    visible: fade > 0.002

    readonly property real px: Math.max(0, Math.min(width, pointer.x))
    readonly property real py: Math.max(0, Math.min(height, pointer.y))
    readonly property real reach: Math.max(width, height)

    function tint(c, k) { return Qt.rgba(c.r, c.g, c.b, c.a * k * root.fade) }
    function rounded(x, y, w, h, r) {
        const q = Math.max(0, Math.min(r, w / 2, h / 2))
        return "M" + (x + q) + "," + y + " H" + (x + w - q) + " Q" + (x + w) + "," + y + " " + (x + w) + "," + (y + q)
            + " V" + (y + h - q) + " Q" + (x + w) + "," + (y + h) + " " + (x + w - q) + "," + (y + h)
            + " H" + (x + q) + " Q" + x + "," + (y + h) + " " + x + "," + (y + h - q)
            + " V" + (y + q) + " Q" + x + "," + y + " " + (x + q) + "," + y + " Z"
    }
    readonly property string body: rounded(0, 0, width, height, radius)
    readonly property string ring: body + " " + rounded(rimWidth, rimWidth, width - rimWidth * 2, height - rimWidth * 2, Math.max(0, radius - rimWidth))

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {                                     // specular pool under the pointer
            strokeWidth: -1
            fillGradient: RadialGradient {
                centerX: root.px; centerY: root.py; centerRadius: root.reach * 0.6
                focalX: root.px; focalY: root.py; focalRadius: 0
                GradientStop { position: 0.0; color: root.tint(Theme.glassSheenPeak, 0.9) }
                GradientStop { position: 0.3; color: root.tint(Theme.glassSheenTop, 0.5) }
                GradientStop { position: 0.65; color: root.tint(Theme.glassSheenMid, 0.8) }
                GradientStop { position: 1.0; color: Theme.glassSheenEdge }
            }
            PathSvg { path: root.body }
        }
        ShapePath {                                     // diagonal reflection band, drifting against the pointer
            strokeWidth: -1
            fillGradient: LinearGradient {
                readonly property real shift: (0.5 - root.px / Math.max(1, root.width)) * root.width * 0.35
                x1: shift; y1: 0
                x2: shift + root.width * 0.55; y2: root.height
                GradientStop { position: 0.30; color: Theme.glassSheenEdge }
                GradientStop { position: 0.46; color: root.tint(Theme.glassSheenMid, 1.6) }
                GradientStop { position: 0.52; color: root.tint(Theme.glassSheenTop, 0.6) }
                GradientStop { position: 0.60; color: Theme.glassSheenEdge }
            }
            PathSvg { path: root.body }
        }
        ShapePath {                                     // rim catching the light nearest the pointer
            strokeWidth: -1
            fillRule: ShapePath.OddEvenFill
            fillGradient: RadialGradient {
                centerX: root.px; centerY: root.py; centerRadius: root.reach * 0.55
                focalX: root.px; focalY: root.py; focalRadius: 0
                GradientStop { position: 0.0; color: root.tint(Theme.glassSheenPeak, 3) }
                GradientStop { position: 0.5; color: root.tint(Theme.glassSheenTop, 0.8) }
                GradientStop { position: 1.0; color: Theme.glassSheenEdge }
            }
            PathSvg { path: root.ring }
        }
    }
}
