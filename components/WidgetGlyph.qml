import QtQuick
import QtQuick.Shapes
import QtQuick.Effects
import qs.services

// WidgetGlyph — a display string (clock digits, big values) drawn in a widget Visual (services/widgets/WidgetVisuals.js).
// The Text underneath keeps size, layout and the accessible name; each visual's decoration stays inside or right on
// the glyphs (never a backing). Static forms only here: masks (stencil bridge, halftone screen, chrome bands) need the
// GPU renderer and fall back to the solid glyph; contour outlines the glyphs on mixed walls.
Item {
    id: g
    property string text: ""
    property color color: Theme.text
    property string family: Theme.fontDisplay
    property int pixelSize: Theme.sizeXl
    property int weight: Font.Black
    property real letterSpacing: 0
    property QtObject visualCtx: null
    readonly property string visual: visualCtx ? visualCtx.visual : "original"
    // Decorations (masks, outlines, ticks, offsets, points, weight shifts) only at display sizes: below Theme.sizeXl a
    // caption stays a plain solid glyph so it remains readable in every visual. Contour (mixed walls) still applies.
    readonly property bool display: pixelSize >= Theme.sizeXl
    readonly property string deco: display ? visual : "original"
    readonly property bool masks: visualCtx ? visualCtx.masks : false
    readonly property bool contour: visualCtx ? visualCtx.contour : false
    readonly property color contourColor: visualCtx ? visualCtx.contourColor : Theme.base
    readonly property bool stencil: deco === "stencil" && masks
    readonly property bool halftone: deco === "halftone" && masks
    readonly property bool chrome: deco === "liquid-chrome" && masks
    readonly property bool wire: deco === "wireframe"
    readonly property bool masked: halftone || chrome         // the solid glyph only feeds the mask

    readonly property font glyphFont: t.font     // for an owner drawing its own outline over these glyphs
    implicitWidth: t.implicitWidth
    implicitHeight: t.implicitHeight
    Accessible.role: Accessible.StaticText
    Accessible.name: g.text

    // Holographic: two spectral edges offset either side of a solid core (paired strokes, no glow)
    Repeater {
        model: g.deco === "holographic" ? [[-1, Theme.prismSecondary], [1, Theme.prismTertiary]] : []
        Text {
            required property var modelData
            anchors.centerIn: t
            anchors.horizontalCenterOffset: modelData[0] * Math.max(1, Math.round(g.pixelSize / 36))
            text: g.text; font: t.font
            color: Qt.rgba(modelData[1].r, modelData[1].g, modelData[1].b, 0.85)
            Accessible.ignored: true
        }
    }

    Text {
        id: t
        anchors.centerIn: parent
        text: g.text
        color: g.wire ? "transparent" : g.color
        opacity: g.masked && maskedGlyph.status === Loader.Ready ? 0 : 1
        style: g.wire ? Text.Outline : (g.contour ? Text.Outline : Text.Normal)
        styleColor: g.wire ? g.color : g.contourColor
        font {
            family: g.deco === "technical" ? Theme.fontMono : g.family
            pixelSize: g.pixelSize
            weight: g.deco === "stencil" || g.deco === "brutalist" ? Font.Black : g.deco === "editorial" ? Font.Light
                  : g.deco === "technical" || g.deco === "wireframe" ? Font.Medium : g.weight
            letterSpacing: g.deco === "brutalist" ? g.letterSpacing - Math.round(g.pixelSize * 0.03)
                         : g.deco === "editorial" ? g.letterSpacing - Math.round(g.pixelSize * 0.02) : g.letterSpacing
            features: Theme.fontFeatures
        }
        Accessible.ignored: true
        layer.enabled: g.stencil
        layer.effect: MultiEffect { maskEnabled: true; maskSource: bridges; maskThresholdMin: 0.5; maskSpreadAtMin: 0 }
    }
    Item {   // Stencil: one horizontal bridge through every glyph
        id: bridges
        visible: false
        width: t.width; height: t.height
        layer.enabled: g.stencil
        readonly property real gap: Math.max(2, Math.round(g.pixelSize * 0.07))
        Rectangle { width: parent.width; height: Math.round(parent.height * 0.5 - bridges.gap / 2); color: "white" }
        Rectangle { y: Math.round(parent.height * 0.5 + bridges.gap / 2); width: parent.width; height: parent.height - y; color: "white" }
    }

    // Halftone dot screen / Liquid Chrome reflective bands, both masked by the glyphs
    Loader {
        anchors.fill: t
        id: maskedGlyph
        active: g.masked
        onStatusChanged: {
            if (status === Loader.Error && g.visualCtx && typeof g.visualCtx.reportFailure === "function")
                g.visualCtx.reportFailure(g.visual, "glyph mask failed to load")
        }
        sourceComponent: Item {
            id: mk
            readonly property int pitch: Math.max(4, Math.round(g.pixelSize / 11))
            Text {
                id: mask
                visible: false
                width: mk.width; height: mk.height
                horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                text: g.text; color: "white"; font: t.font
                layer.enabled: true
            }
            Item {
                anchors.fill: parent
                layer.enabled: true
                layer.effect: MultiEffect { maskEnabled: true; maskSource: mask; maskThresholdMin: 0.5; maskSpreadAtMin: 0 }
                Grid {
                    visible: g.halftone
                    columns: Math.ceil(mk.width / mk.pitch)
                    Repeater {
                        model: g.halftone ? Math.ceil(mk.width / mk.pitch) * Math.ceil(mk.height / mk.pitch) : 0
                        Item {
                            width: mk.pitch; height: mk.pitch
                            Rectangle { anchors.centerIn: parent; width: mk.pitch * 0.84; height: width; radius: width / 2; color: g.color }
                        }
                    }
                }
                Rectangle {   // fixed bands: dark lower half, bright reflective line, a softer upper band
                    visible: g.chrome
                    anchors.fill: parent
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: Qt.lighter(g.color, 1.35) }
                        GradientStop { position: 0.46; color: g.color }
                        GradientStop { position: 0.5; color: Qt.lighter(g.color, 1.7) }
                        GradientStop { position: 0.56; color: Qt.darker(g.color, 1.35) }
                        GradientStop { position: 1.0; color: g.color }
                    }
                }
            }
            Text {
                visible: g.contour
                anchors.fill: parent
                horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                text: g.text; color: "transparent"; style: Text.Outline; styleColor: g.contourColor; font: t.font
            }
        }
    }

    // Technical: registration ticks at the glyph box corners
    Repeater {
        model: g.deco === "technical" ? 4 : 0
        Item {
            required property int index
            readonly property int len: Math.max(4, Math.round(g.pixelSize * 0.12))
            x: (index % 2 ? t.x + t.width - len : t.x); y: (index > 1 ? t.y + t.height - len : t.y)
            width: len; height: len
            Rectangle { width: parent.width; height: 1; y: index > 1 ? parent.height - 1 : 0; color: g.color }
            Rectangle { width: 1; height: parent.height; x: index % 2 ? parent.width - 1 : 0; color: g.color }
        }
    }

    // Inkform: a tapered ink underline under the glyphs
    // Software Shape paths can escape a Flickable clip. Use a short rule on that backend.
    Rectangle {
        visible: g.deco === "inkform" && !g.masks
        x: t.x; y: t.y + t.height - 1
        width: t.width; height: 1
        color: g.color
    }
    Shape {
        visible: g.deco === "inkform" && g.masks
        x: t.x; y: t.y + t.height - Math.round(g.pixelSize * 0.06)
        width: t.width; height: Math.max(3, Math.round(g.pixelSize * 0.07))
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: "transparent"; fillColor: g.color
            startX: 0; startY: 0
            PathQuad { x: t.width; y: 0; controlX: t.width * 0.5; controlY: g.height > 0 ? Math.max(3, Math.round(g.pixelSize * 0.07)) * 2 : 4 }
            PathQuad { x: 0; y: 0; controlX: t.width * 0.45; controlY: Math.max(3, Math.round(g.pixelSize * 0.07)) * 0.8 }
        }
    }

    // Particle: a bounded stationary cluster of points hugging the glyph box (deterministic positions)
    Repeater {
        model: g.deco === "particle" ? 14 : 0
        Rectangle {
            required property int index
            readonly property real a: index * 2.39996
            readonly property real r: 0.52 + 0.1 * ((index * 7) % 5) / 4
            width: Math.max(2, Math.round(g.pixelSize * (0.03 + 0.02 * (index % 3)))); height: width; radius: width / 2
            x: t.x + t.width / 2 + Math.cos(a) * Math.min(t.width * r, t.width / 2 + 3) - width / 2
            y: t.y + t.height / 2 + Math.sin(a) * t.height * r * 0.9 - height / 2
            color: g.color
            opacity: 0.55 + 0.15 * (index % 3)
        }
    }
}
