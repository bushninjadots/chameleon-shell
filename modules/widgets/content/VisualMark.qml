pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import qs.services

// VisualMark — a small foreground mark drawn in the widget Visual (WidgetVisuals.js). No backing plate: each visual
// changes the mark's geometry (split block, dot, open ring, registration ticks, chrome band, point cluster). Input stays
// on the owner's hit target; this item is decorative and ignored by accessibility.
Item {
    id: mark
    property QtObject visualCtx: null
    property color color: Theme.text
    property color secondary: Theme.prismSecondary
    property color tertiary: Theme.prismTertiary
    property string shape: "dot"              // dot · square · ring (Original / Wireframe / Inkform)
    property bool active: true

    readonly property string visual: visualCtx ? visualCtx.visual : "original"
    readonly property real s: Math.min(width, height)
    readonly property real corner: shape === "square" ? 0
        : shape === "ring" || shape === "dot" ? width / 2 : Math.max(1, Math.round(s * 0.22))
    readonly property real stroke: Math.max(1, Math.round(s * 0.1))
    readonly property real holoOff: Math.max(1, Math.round(s * 0.07))

    Accessible.ignored: true
    opacity: active ? 1.0 : 0.56

    // Original
    Rectangle {
        visible: mark.visual === "original"
        anchors.fill: parent
        radius: mark.corner
        color: mark.shape === "ring" ? "transparent" : mark.color
        border.width: mark.shape === "ring" ? 1 : 0
        border.color: mark.color
    }

    // Inkform: a filled ink drop with a tapered pen stroke under it
    Item {
        visible: mark.visual === "inkform"
        anchors.fill: parent
        Rectangle {
            anchors.centerIn: parent
            width: Math.max(2, mark.s * (mark.shape === "ring" ? 0.82 : 0.72))
            height: width
            radius: width / 2
            color: mark.shape === "ring" ? "transparent" : mark.color
            border.width: mark.shape === "ring" ? mark.stroke : 0
            border.color: mark.color
        }
        Shape {
            id: inkSwash
            visible: mark.shape !== "ring" && mark.width >= 6
            x: 0; y: mark.height - height
            width: mark.width; height: Math.max(2, Math.round(mark.height * 0.2))
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: mark.color
                strokeWidth: Math.max(1, mark.s * 0.1)
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                startX: inkSwash.width * 0.12; startY: inkSwash.height * 0.35
                PathQuad { x: inkSwash.width * 0.88; y: inkSwash.height * 0.45; controlX: inkSwash.width * 0.5; controlY: inkSwash.height * 1.15 }
            }
        }
    }

    // Stencil: one block interrupted by a cutout bridge
    Item {
        visible: mark.visual === "stencil"
        anchors.fill: parent
        readonly property real gap: Math.max(1, Math.round(mark.s * 0.18))
        Rectangle {
            width: Math.max(1, Math.floor((mark.width - parent.gap) / 2))
            height: mark.height
            color: mark.color
        }
        Rectangle {
            x: mark.width - width
            width: Math.max(1, Math.floor((mark.width - parent.gap) / 2))
            height: mark.height
            color: mark.color
        }
    }

    // Technical: open measurement box with registration crosshairs
    Item {
        visible: mark.visual === "technical"
        anchors.fill: parent
        Rectangle {
            anchors.fill: parent
            color: "transparent"
            border.width: mark.stroke
            border.color: mark.color
        }
        Rectangle {
            anchors.centerIn: parent
            width: Math.max(1, mark.s * 0.12); height: mark.height; color: mark.color
        }
        Rectangle {
            anchors.centerIn: parent
            width: mark.width; height: Math.max(1, mark.s * 0.12); color: mark.color
        }
    }

    // Halftone: dot size carries the state
    Rectangle {
        visible: mark.visual === "halftone"
        anchors.centerIn: parent
        width: Math.max(2, mark.s * (mark.active ? 0.88 : 0.42))
        height: width
        radius: width / 2
        color: mark.color
    }

    // Holographic: paired spectral edges either side of a solid core
    Item {
        visible: mark.visual === "holographic"
        anchors.fill: parent
        Rectangle {
            x: 0; y: 0
            width: mark.width - mark.holoOff; height: mark.height - mark.holoOff
            radius: mark.shape === "square" ? 0 : Math.max(1, mark.corner - mark.holoOff)
            color: Qt.rgba(mark.secondary.r, mark.secondary.g, mark.secondary.b, 0.8)
        }
        Rectangle {
            x: mark.holoOff; y: mark.holoOff
            width: mark.width - mark.holoOff; height: mark.height - mark.holoOff
            radius: mark.shape === "square" ? 0 : Math.max(1, mark.corner - mark.holoOff)
            color: Qt.rgba(mark.tertiary.r, mark.tertiary.g, mark.tertiary.b, 0.8)
        }
        Rectangle {
            anchors.fill: parent
            anchors.margins: mark.holoOff
            radius: mark.shape === "square" ? 0 : Math.max(0, mark.corner - mark.holoOff)
            color: mark.shape === "ring" ? "transparent" : mark.color
            border.width: mark.shape === "ring" ? mark.stroke : 0
            border.color: mark.color
        }
    }

    // Editorial: a prominent rule with a compact counter-rule
    Item {
        visible: mark.visual === "editorial"
        anchors.fill: parent
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width
            height: Math.max(2, Math.round(mark.height * 0.34))
            color: mark.color
        }
        Rectangle {
            anchors { left: parent.left; bottom: parent.bottom }
            width: parent.width * 0.52
            height: Math.max(1, Math.round(mark.height * 0.12))
            color: mark.color
            opacity: 0.55
        }
    }

    // Wireframe: open contour; active adds a solid centre mark
    Item {
        visible: mark.visual === "wireframe"
        anchors.fill: parent
        Rectangle {
            anchors.fill: parent
            radius: mark.shape === "square" ? 0 : width / 2
            color: "transparent"
            border.width: mark.stroke
            border.color: mark.color
        }
        Rectangle {
            visible: mark.active
            anchors.centerIn: parent
            width: Math.max(2, mark.s * 0.26); height: width
            radius: width / 2
            color: mark.color
        }
    }

    // Liquid Chrome: a clipped reflective band with fixed stops
    Rectangle {
        visible: mark.visual === "liquid-chrome"
        anchors.fill: parent
        radius: mark.shape === "square" ? 0 : width / 2
        border.width: mark.shape === "ring" ? mark.stroke : 0
        border.color: mark.color
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.lighter(mark.color, 1.45) }
            GradientStop { position: 0.46; color: mark.color }
            GradientStop { position: 0.5; color: Qt.lighter(mark.color, 1.75) }
            GradientStop { position: 0.58; color: Qt.darker(mark.color, 1.35) }
            GradientStop { position: 1.0; color: mark.color }
        }
    }

    // Brutalist: heavy, square-sided block
    Rectangle {
        visible: mark.visual === "brutalist"
        anchors.fill: parent
        radius: 0
        color: mark.color
        border.width: mark.shape === "ring" ? mark.stroke : 0
        border.color: mark.color
    }

    // Particle: a bounded stationary point cluster around the key mark
    Item {
        visible: mark.visual === "particle"
        anchors.fill: parent
        Repeater {
            model: parent.visible ? 7 : 0
            Rectangle {
                required property int index
                readonly property real a: index * 2.39996 + 0.4
                readonly property real rr: 0.24 + 0.15 * (index % 3)
                width: Math.max(1, Math.round(mark.s * 0.15)); height: width; radius: width / 2
                x: mark.width / 2 + Math.cos(a) * mark.width * rr - width / 2
                y: mark.height / 2 + Math.sin(a) * mark.height * rr - height / 2
                color: mark.color
                opacity: 0.55 + 0.15 * (index % 3)
            }
        }
        Rectangle {
            visible: mark.active
            anchors.centerIn: parent
            width: Math.max(2, mark.s * 0.24); height: width; radius: width / 2
            color: mark.color
        }
    }
}
