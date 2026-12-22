pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import qs.services

// VisualSelection — the signal-coloured selection / active marker in the chosen Visual. Strokes and marks only: no
// backing fill. bare=true (frameless) keeps the marker as an accent line or bracket rather than an enclosing border.
Item {
    id: sel
    property QtObject visualCtx: null
    property color color: Theme.signal
    property color secondary: Theme.prismSecondary
    property color tertiary: Theme.prismTertiary
    property bool bare: false
    property real cornerRadius: Theme.corner(4)

    readonly property string visual: visualCtx ? visualCtx.visual : "original"
    readonly property real thickness: Math.max(1, Math.round(Math.min(width, height) * 0.06))
    Accessible.ignored: true

    // Original: rounded outline, or a bottom selection bar when frameless
    Item {
        visible: sel.visual === "original"
        anchors.fill: parent
        Rectangle {
            visible: !sel.bare
            anchors.fill: parent
            radius: sel.cornerRadius
            color: "transparent"
            border.width: 1
            border.color: sel.color
        }
        Rectangle {
            visible: sel.bare
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            height: Math.max(2, sel.thickness)
            color: sel.color
        }
    }

    // Inkform: drawn tapered underline
    Shape {
        id: underline
        visible: sel.visual === "inkform"
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: Math.max(4, Math.round(sel.height * 0.14))
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: sel.color; strokeWidth: Math.max(1.4, sel.height * 0.045)
            fillColor: "transparent"; capStyle: ShapePath.RoundCap
            startX: 2; startY: underline.height * 0.45
            PathCubic {
                x: Math.max(2, sel.width - 2); y: underline.height * 0.5
                control1X: sel.width * 0.3; control1Y: 0
                control2X: sel.width * 0.7; control2Y: underline.height
            }
        }
    }

    // Stencil: square outline with a cut out of the top rule (split segments, never a painted cut chip); frameless
    // keeps a split bottom bar
    Item {
        id: stencilBox
        visible: sel.visual === "stencil"
        anchors.fill: parent
        readonly property real lw: Math.max(1, Math.round(sel.thickness))
        readonly property real topSeg: Math.max(0, Math.floor((sel.width - Math.max(4, Math.round(sel.width * 0.26))) / 2))
        Rectangle {
            visible: !sel.bare
            x: 0; y: 0; width: stencilBox.topSeg; height: stencilBox.lw; color: sel.color
        }
        Rectangle {
            visible: !sel.bare
            x: sel.width - width; y: 0; width: stencilBox.topSeg; height: stencilBox.lw; color: sel.color
        }
        Rectangle {
            visible: !sel.bare
            x: 0; y: 0; width: stencilBox.lw; height: sel.height; color: sel.color
        }
        Rectangle {
            visible: !sel.bare
            x: sel.width - width; y: 0; width: stencilBox.lw; height: sel.height; color: sel.color
        }
        Rectangle {
            visible: !sel.bare
            x: 0; y: sel.height - height; width: sel.width; height: stencilBox.lw; color: sel.color
        }
        Rectangle {
            visible: sel.bare
            anchors { left: parent.left; bottom: parent.bottom }
            width: Math.max(4, Math.floor((sel.width - 4) / 2)); height: 2; color: sel.color
        }
        Rectangle {
            visible: sel.bare
            anchors { right: parent.right; bottom: parent.bottom }
            width: Math.max(4, Math.floor((sel.width - 4) / 2)); height: 2; color: sel.color
        }
    }

    // Technical: four corner registration brackets
    Item {
        id: techBox
        visible: sel.visual === "technical"
        anchors.fill: parent
        readonly property real len: Math.max(2, Math.min(5, Math.round(Math.min(sel.width, sel.height) * 0.16)))
        readonly property real sw: Math.max(1, Math.round(sel.thickness))
        Repeater {
            model: parent.visible ? 4 : 0
            Item {
                id: techCorner
                required property int index
                readonly property bool isRight: index % 2 === 1
                readonly property bool isBottom: index > 1
                x: isRight ? sel.width - techBox.len : 0
                y: isBottom ? sel.height - techBox.len : 0
                width: techBox.len; height: techBox.len
                Rectangle { x: 0; y: 0; width: parent.width; height: techBox.sw; color: sel.color }
                Rectangle {
                    x: techCorner.isRight ? techCorner.width - width : 0
                    y: 0
                    width: techBox.sw; height: parent.height; color: sel.color
                }
            }
        }
    }

    // Halftone: a row of selection dots along the bottom
    Item {
        visible: sel.visual === "halftone"
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: 4
        readonly property int count: Math.max(2, Math.floor(width / 7))
        Repeater {
            model: parent.visible ? parent.count : 0
            Rectangle {
                required property int index
                width: 3; height: 3; radius: 1.5
                x: index * (sel.width / parent.count) + 2
                y: 1
                color: sel.color
                opacity: index === 0 || index === parent.count - 1 ? 1 : 0.7
            }
        }
    }

    // Holographic: paired spectral outlines either side of the solid outline; frameless drops to paired base rules
    Item {
        visible: sel.visual === "holographic"
        anchors.fill: parent
        readonly property real off: 1
        Rectangle {
            visible: !sel.bare
            x: -parent.off; y: -parent.off
            width: sel.width - parent.off; height: sel.height - parent.off
            radius: sel.cornerRadius; color: "transparent"; border.width: 1; border.color: sel.secondary
        }
        Rectangle {
            visible: !sel.bare
            x: parent.off; y: parent.off
            width: sel.width - parent.off; height: sel.height - parent.off
            radius: sel.cornerRadius; color: "transparent"; border.width: 1
            border.color: sel.tertiary
        }
        Rectangle {
            visible: !sel.bare
            anchors.fill: parent; radius: sel.cornerRadius; color: "transparent"
            border.width: 1; border.color: sel.color
        }
        Rectangle {
            visible: sel.bare
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; bottomMargin: 4 }
            height: 1; color: sel.secondary
        }
        Rectangle {
            visible: sel.bare
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; bottomMargin: 2 }
            height: 1; color: sel.tertiary
        }
        Rectangle {
            visible: sel.bare
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            height: Math.max(2, sel.thickness); color: sel.color
        }
    }

    // Editorial: prominent bottom rule with a short side tick
    Item {
        visible: sel.visual === "editorial"
        anchors.fill: parent
        Rectangle {
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            height: Math.max(2, Math.round(sel.height * 0.12))
            color: sel.color
        }
        Rectangle {
            anchors { left: parent.left; bottom: parent.bottom }
            width: 2; height: Math.max(5, Math.round(sel.height * 0.42))   // a rule beside the label, never over it
            color: sel.color
        }
    }

    // Wireframe: thin open contour; frameless keeps a clean bottom line
    Item {
        visible: sel.visual === "wireframe"
        anchors.fill: parent
        Rectangle {
            visible: !sel.bare
            anchors.fill: parent; radius: 0; color: "transparent"; border.width: 1; border.color: sel.color
        }
        Rectangle {
            visible: sel.bare
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            height: Math.max(2, sel.thickness); color: sel.color
        }
    }

    // Liquid Chrome: polished highlight strip along the bottom
    Rectangle {
        visible: sel.visual === "liquid-chrome"
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: Math.max(2, Math.round(sel.height * 0.1))
        radius: height / 2
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: sel.color }
            GradientStop { position: 0.45; color: sel.color }
            GradientStop { position: 0.5; color: Qt.lighter(sel.color, 1.7) }
            GradientStop { position: 0.58; color: sel.color }
            GradientStop { position: 1.0; color: sel.color }
        }
    }

    // Brutalist: heavy square bracket corners
    Item {
        visible: sel.visual === "brutalist"
        anchors.fill: parent
        readonly property real len: Math.max(5, Math.round(Math.min(sel.width, sel.height) * 0.3))
        readonly property real sw: 2
        Rectangle { x: 0; y: 0; width: parent.len; height: parent.sw; color: sel.color }
        Rectangle { x: 0; y: 0; width: parent.sw; height: parent.len; color: sel.color }
        Rectangle { x: sel.width - parent.len; y: 0; width: parent.len; height: parent.sw; color: sel.color }
        Rectangle { x: sel.width - parent.sw; y: 0; width: parent.sw; height: parent.len; color: sel.color }
        Rectangle { x: 0; y: sel.height - parent.sw; width: parent.len; height: parent.sw; color: sel.color }
        Rectangle { x: 0; y: sel.height - parent.len; width: parent.sw; height: parent.len; color: sel.color }
        Rectangle { x: sel.width - parent.len; y: sel.height - parent.sw; width: parent.len; height: parent.sw; color: sel.color }
        Rectangle { x: sel.width - parent.sw; y: sel.height - parent.len; width: parent.sw; height: parent.len; color: sel.color }
    }

    // Particle: a bounded point trail along the base
    Item {
        visible: sel.visual === "particle"
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: Math.max(4, Math.round(sel.height * 0.14))
        readonly property int count: Math.max(3, Math.floor(width / 8))
        Repeater {
            model: parent.visible ? parent.count : 0
            Rectangle {
                required property int index
                readonly property real a: index * 2.39996
                width: Math.max(2, 2 + (index % 3)); height: width; radius: width / 2
                x: index * (sel.width / Math.max(1, parent.count - 1)) - width / 2
                y: parent.height / 2 + Math.sin(a) * parent.height * 0.24 - height / 2
                color: sel.color
                opacity: 0.6 + 0.15 * (index % 3)
            }
        }
    }
}
