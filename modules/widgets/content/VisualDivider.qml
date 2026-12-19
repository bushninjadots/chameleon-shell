pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import qs.services

// VisualDivider — a hairline rule drawn in the chosen Visual. It stays a small foreground mark (never a full-width
// backing): tapered ink stroke, interrupted stencil bar, measured ticks, dot screen, spectral pair, chrome band, etc.
Item {
    id: rule
    property QtObject visualCtx: null
    property color color: Theme.hairline
    property color accent: Theme.prismPrimary
    property color tertiary: Theme.prismTertiary

    readonly property string visual: visualCtx ? visualCtx.visual : "original"
    readonly property real lineH: Math.max(1, Math.round(height * 0.18))
    Accessible.ignored: true

    // Original
    Rectangle {
        visible: rule.visual === "original"
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: rule.lineH
        color: rule.color
    }

    // Inkform: tapered pen contour
    Shape {
        visible: rule.visual === "inkform"
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width; height: parent.height
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: rule.color
            strokeWidth: Math.max(1, rule.height * 0.28)
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            startX: 0; startY: rule.height * 0.55
            PathCubic {
                x: rule.width; y: rule.height * 0.45
                control1X: rule.width * 0.32; control1Y: rule.height * 0.05
                control2X: rule.width * 0.68; control2Y: rule.height * 0.95
            }
        }
    }

    // Stencil: interrupted bar with clean cutouts
    Item {
        visible: rule.visual === "stencil"
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: Math.max(2, Math.round(rule.height * 0.4))
        readonly property real gap: Math.max(3, Math.round(width * 0.06))
        readonly property real seg: Math.max(2, Math.floor((width - gap * 2) / 3))
        Rectangle { width: parent.seg; height: parent.height; color: rule.color }
        Rectangle { x: parent.seg + parent.gap; width: parent.seg; height: parent.height; color: rule.color }
        Rectangle { x: (parent.seg + parent.gap) * 2; width: parent.seg; height: parent.height; color: rule.color }
    }

    // Technical: measured line with major ticks and end marks
    Item {
        visible: rule.visual === "technical"
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width; height: parent.height
        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 1; color: rule.color }
        Repeater {
            model: parent.visible ? [0, 0.25, 0.5, 0.75, 1] : 0
            Rectangle {
                required property var modelData
                readonly property bool major: modelData === 0 || modelData === 0.5 || modelData === 1
                x: Math.min(rule.width - width, Math.max(0, rule.width * modelData - width / 2))
                anchors.verticalCenter: parent.verticalCenter
                width: 1; height: major ? parent.height : Math.max(2, parent.height * 0.5)
                color: rule.color
            }
        }
    }

    // Halftone: a short dot screen
    Item {
        visible: rule.visual === "halftone"
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width; height: parent.height
        readonly property int count: Math.max(1, Math.floor(width / Math.max(5, rule.height + 2)))
        Repeater {
            model: parent.visible ? parent.count : 0
            Rectangle {
                required property int index
                readonly property real d: Math.max(2, Math.round(rule.height * (0.32 + 0.26 * (index % 3) / 2)))
                x: index * (rule.width / parent.count) + (rule.width / parent.count - d) / 2
                anchors.verticalCenter: parent.verticalCenter
                width: d; height: d; radius: d / 2
                color: rule.color
            }
        }
    }

    // Holographic: two spectral edges around a solid core
    Item {
        visible: rule.visual === "holographic"
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width; height: parent.height
        Rectangle {
            y: rule.height * 0.18; width: parent.width; height: 1
            color: Qt.rgba(rule.accent.r, rule.accent.g, rule.accent.b, 0.8)
        }
        Rectangle {
            y: rule.height * 0.76; width: parent.width; height: 1
            color: Qt.rgba(rule.tertiary.r, rule.tertiary.g, rule.tertiary.b, 0.8)
        }
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width; height: rule.lineH * 1.5
            color: rule.color
        }
    }

    // Editorial: thick leading rule + compact hairline
    Item {
        visible: rule.visual === "editorial"
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width; height: parent.height
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(8, parent.width * 0.28); height: Math.max(2, Math.round(rule.height * 0.42))
            color: rule.accent
        }
        Rectangle {
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            width: Math.max(0, parent.width * 0.68); height: 1
            color: rule.color
        }
    }

    // Wireframe: fine double contour with open end marks
    Item {
        visible: rule.visual === "wireframe"
        width: parent.width; height: parent.height
        Rectangle { y: 0; width: parent.width; height: 1; color: rule.color }
        Rectangle { y: parent.height - 1; width: parent.width; height: 1; color: rule.color; opacity: 0.55 }
        Rectangle { y: 0; width: 1; height: parent.height; color: rule.color }
        Rectangle { x: parent.width - 1; y: 0; width: 1; height: parent.height; color: rule.color }
    }

    // Liquid Chrome: a polished highlight band
    Rectangle {
        visible: rule.visual === "liquid-chrome"
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width; height: Math.max(2, Math.round(rule.height * 0.46))
        radius: height / 2
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: rule.color }
            GradientStop { position: 0.44; color: rule.color }
            GradientStop { position: 0.5; color: Qt.lighter(rule.accent, 1.55) }
            GradientStop { position: 0.58; color: rule.color }
            GradientStop { position: 1.0; color: rule.color }
        }
    }

    // Brutalist: chunky block steps
    Item {
        visible: rule.visual === "brutalist"
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width; height: Math.max(3, Math.round(rule.height * 0.62))
        Rectangle { width: Math.max(6, parent.width * 0.24); height: parent.height; color: rule.accent }
        Rectangle { x: Math.max(8, parent.width * 0.27); width: Math.max(6, parent.width * 0.4); height: parent.height; color: rule.color }
        Rectangle { x: Math.max(16, parent.width * 0.7); width: Math.max(0, parent.width - x); height: parent.height; color: rule.color; opacity: 0.6 }
    }

    // Particle: bounded stationary point trail
    Item {
        visible: rule.visual === "particle"
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width; height: parent.height
        readonly property int count: Math.max(1, Math.floor(width / 11))
        Repeater {
            model: parent.visible ? parent.count : 0
            Rectangle {
                required property int index
                readonly property real a: index * 2.39996
                width: Math.max(2, Math.round(rule.height * 0.28)); height: width; radius: width / 2
                x: parent.width > 0 ? (index + 0.5) * (rule.width / parent.count) + Math.cos(a) * 2 : 0
                y: rule.height / 2 + Math.sin(a) * rule.height * 0.24 - height / 2
                color: rule.color
                opacity: 0.4 + 0.2 * (index % 3)
            }
        }
    }
}
