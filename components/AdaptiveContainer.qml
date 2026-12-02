import QtQuick
import QtQuick.Shapes
import qs.services
import "Geometry.js" as G

// AdaptiveContainer — every bar, island, drawer, window frame and HUD card is drawn by this one parametric shape.
//
// Set the shape directly (radius, chamfer, corners, notches, skewAngle, shapeOverride, edge) or let it inherit
// from ShellState by setting barId (+ moduleKey for a per-module override).
Item {
    id: root

    // ── inheritance hook ──
    property string barId: ""
    property string moduleKey: ""
    function inh(key, fallback) {
        if (!barId) return fallback
        const v = moduleKey ? ShellState.resolve(barId, moduleKey, key) : ShellState.barValue(barId, key)
        return v === undefined ? fallback : v
    }

    // ── shape ──
    // Panels use a bounded chassis. Closed islands still support an explicit pill override.
    property string chassisProfile: "inherit"          // inherit | island | panel
    property string edge: "top"                          // "top" | "bottom" (inverts notches upward on bottom)
    property string shapeOverride: inh("shapeOverride", "inherit")  // inherit | pill | chamfer | square | parallelogram
    property real radius: inh("cornerRadius", 8)
    property real chamfer: inh("chamferSize", 0)
    property real chamferAngle: inh("chamferAngle", 45)
    property real skewAngle: inh("skewAngle", 0)
    property var corners: null                           // { tl:{radius,chamfer}, … } per-corner overrides
    property var notches: []                             // see Geometry.js
    property real bodyWidth: width - leftDepth - rightDepth
    property real bodyHeight: height - topDepth - bottomDepth

    readonly property real boundedRadius: chassisProfile === "inherit" ? radius : chassisProfile === "island" ? Math.min(14, radius) : Math.min(8, radius)
    readonly property real boundedChamfer: chassisProfile === "inherit" ? chamfer : Math.min(8, chamfer)
    readonly property string effectiveShape: chassisProfile === "panel" ? "inherit" : shapeOverride
    readonly property real effRadius: effectiveShape === "pill" ? 999
                                    : (effectiveShape === "square" || effectiveShape === "chamfer" || effectiveShape === "parallelogram") ? 0
                                    : boundedRadius
    readonly property real effChamfer: effectiveShape === "chamfer" ? Math.max(8, boundedChamfer)
                                     : (effectiveShape === "pill" || effectiveShape === "square" || effectiveShape === "parallelogram") ? 0
                                     : boundedChamfer
    readonly property real effSkew: effectiveShape === "parallelogram" ? (skewAngle !== 0 ? skewAngle : -16)
                                  : (effectiveShape === "inherit" && chassisProfile !== "panel" ? skewAngle : 0)

    // ── surface ──
    // fill:   solid | glass | gradient | tinted | none
    // border: hairline | double-bevel | brackets | stepped | accent | glow | dashed | none
    property string fillMode: inh("fill", "solid")
    property string borderMode: inh("border", "hairline")
    property string accentName: inh("accent", "")
    property string borderColorName: inh("borderColor", "")
    readonly property color resolvedAccent: Theme.namedColor(accentName, Theme.decor)
    property real panelOpacity: inh("opacity", 0.92)
    property real borderSize: inh("borderSize", 1)
    // Legibility floor: a container that carries text and has fill "none" (wireframe looks) still lays this much
    // base under its body, so labels never sit straight on a bright wallpaper. 0 = truly empty (frames, tabs).
    property real textFloor: 0
    // double-bevel inner line inset: 3.5px past the border, 1.5px in bodies under 32px tall (22-30px bar islands)
    readonly property real bevelInset: Math.max(1, borderSize) + (bodyHeight < 32 ? 1.5 : 3.5)
    property color fillColor: fillMode === "none" && textFloor > 0 ? Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, Math.max(textFloor, Theme.glassFloor))
        : fillMode === "tinted"
        ? Qt.rgba(Theme.base.r * 0.86 + resolvedAccent.r * 0.14, Theme.base.g * 0.86 + resolvedAccent.g * 0.14, Theme.base.b * 0.86 + resolvedAccent.b * 0.14, panelOpacity)
        : fillMode === "glass" ? Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, Math.max(Math.min(panelOpacity, 0.78), Theme.glassFloor))
        : Theme.fill(fillMode, panelOpacity)
    property color strokeColor: borderColorName ? Theme.namedColor(borderColorName, Theme.hairline) : Theme.hairline
    property color bracketColor: borderColorName ? Theme.namedColor(borderColorName, resolvedAccent) : resolvedAccent
    property real bracketSize: Math.min(16, width / 4, height / 3)
    property bool selected: false
    // Prismatic rim (design/master-spec.md §2.2): off unless the host turns it on and gives the window's global origin.
    property bool prismRim: false
    property point prismWindowOrigin: Qt.point(0, 0)
    // Droplet-lens bevel (§2.3) under the content, and opt-in backdrop refraction (chameleon-vzd)
    property bool prismBevel: false
    property real prismGlint: 0
    property bool glassRefract: false
    property string refractSource: "wallpaper"
    property var refractScreen: null
    property real refractStrength: 0.72
    property Component surfaceEffect
    readonly property bool lineBorder: ["hairline", "double-bevel", "stepped", "accent", "glow", "dashed"].indexOf(borderMode) !== -1
    readonly property color lineColor: selected ? Theme.signal
        : borderColorName ? Theme.namedColor(borderColorName, resolvedAccent)
        : (borderMode === "accent" || borderMode === "glow" ? resolvedAccent : strokeColor)

    readonly property bool invertNotches: edge === "bottom"
    readonly property real topDepth: G.maxDepth(width, notches, "top", invertNotches)
    readonly property real bottomDepth: G.maxDepth(width, notches, "bottom", invertNotches)
    readonly property real leftDepth: G.maxDepth(height, notches, "left", false)
    readonly property real rightDepth: G.maxDepth(height, notches, "right", false)
    readonly property alias body: bodyItem
    default property alias content: bodyItem.data

    readonly property var shapeOpts: ({
        radius: effRadius, chamfer: effChamfer, chamferAngle: chamferAngle,
        skewAngle: effSkew, corners: corners, notches: notches,
        edge: edge, invertNotches: invertNotches, stepped: borderMode === "stepped"
    })
    function pathFor(inset) { return G.path(bodyWidth, bodyHeight, Object.assign({ inset: inset }, shapeOpts)) }

    Loader {
        x: root.leftDepth; y: root.topDepth; width: root.bodyWidth; height: root.bodyHeight
        active: root.glassRefract && root.bodyWidth > 0 && root.bodyHeight > 0 && root.refractScreen !== null
        sourceComponent: GlassRefraction {
            target: root; screen: root.refractScreen; sourceMode: root.refractSource
            windowOrigin: root.prismWindowOrigin; radius: root.effRadius; chamfer: root.effChamfer; strength: root.refractStrength
        }
    }
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        // glow halo (under the main line)
        ShapePath {
            fillColor: "transparent"
            strokeColor: root.borderMode === "glow" ? Qt.rgba(root.lineColor.r, root.lineColor.g, root.lineColor.b, 0.10) : "transparent"
            strokeWidth: Math.max(1, root.borderSize) + 7
            PathSvg { path: root.borderMode === "glow" ? root.pathFor(root.borderSize / 2) : "" }
        }
        ShapePath {
            fillColor: "transparent"
            strokeColor: root.borderMode === "glow" ? Qt.rgba(root.lineColor.r, root.lineColor.g, root.lineColor.b, 0.22) : "transparent"
            strokeWidth: Math.max(1, root.borderSize) + 3
            PathSvg { path: root.borderMode === "glow" ? root.pathFor(root.borderSize / 2) : "" }
        }
        // two-tone hairline: dark keyline 1px past each side of a thin light border, under it (G.keyline;
        // V-07 / WF-19): holds the edge on cream wallpapers, disappears on dark ones
        ShapePath {
            readonly property var k: G.keyline(root.borderMode, root.borderSize, root.selected)
            fillColor: "transparent"
            strokeColor: k.width > 0 ? Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, k.alpha) : "transparent"
            strokeWidth: Math.max(0.01, k.width)
            joinStyle: ShapePath.MiterJoin
            PathSvg { path: G.keyline(root.borderMode, root.borderSize, root.selected).width > 0 ? root.pathFor(root.borderSize / 2) : "" }
        }
        // body
        ShapePath {
            fillColor: root.fillMode === "gradient" ? "transparent" : root.fillColor
            fillGradient: root.fillMode === "gradient" ? grad : null
            strokeColor: (root.selected || (root.lineBorder && root.borderSize > 0)) ? root.lineColor : "transparent"
            strokeWidth: root.selected ? Math.max(1, root.borderSize)
                       : (root.borderMode === "double-bevel" ? Math.max(1.5, root.borderSize) : root.borderSize)
            strokeStyle: root.borderMode === "dashed" && !root.selected ? ShapePath.DashLine : ShapePath.SolidLine
            dashPattern: [4, 3]
            joinStyle: ShapePath.MiterJoin
            PathSvg { path: root.pathFor(root.borderSize / 2) }
        }
        // glass sheen
        ShapePath {
            strokeColor: "transparent"
            fillColor: "transparent"
            fillGradient: root.fillMode === "glass" ? sheen : null
            PathSvg { path: root.fillMode === "glass" ? root.pathFor(root.borderSize + 0.5) : "" }
        }
        // double-bevel: inner 1px hairline inset by bevelInset (CH-A14: tighter in compact bodies so it clears module content)
        ShapePath {
            fillColor: "transparent"
            strokeColor: root.borderMode === "double-bevel" && root.borderSize > 0 ? Qt.rgba(root.lineColor.r, root.lineColor.g, root.lineColor.b, 0.72) : "transparent"
            strokeWidth: 1
            PathSvg { path: root.borderMode === "double-bevel" ? root.pathFor(root.bevelInset) : "" }
        }
        // double-bevel: 45° corner bridge ticks linking outer & inner bevels
        ShapePath {
            fillColor: "transparent"
            strokeColor: root.borderMode === "double-bevel" && root.borderSize > 0 && root.effSkew === 0 ? root.lineColor : "transparent"
            strokeWidth: 1
            PathSvg { path: root.borderMode === "double-bevel" && root.effSkew === 0 ? G.bevelBridgePath(root.bodyWidth, root.bodyHeight, root.borderSize / 2, root.bevelInset, root.shapeOpts) : "" }
        }
    }

    Loader {
        anchors.fill: parent
        active: root.prismBevel && root.width > 0 && root.bodyHeight > 0
        sourceComponent: DropletBevel {
            windowOrigin: root.prismWindowOrigin
            path: root.pathFor(0)
            radius: root.effRadius
            chamfer: root.effChamfer
            bevelWidth: Math.min(8, Math.max(4, root.bodyHeight * 0.22))
            glint: root.prismGlint
        }
    }

    // Stepped: a solid accent line along the recessed top bay (hazard stripes stay reserved for faults)
    Rectangle {
        visible: root.borderMode === "stepped" && root.width >= 90 && root.bodyHeight >= 24 && root.topDepth <= 0   // FR-11: not in a notch mouth
        x: Math.round((root.width - width) * 0.5)
        y: root.topDepth + 1
        width: Math.min(root.width * 0.36, Math.max(28, root.width * 0.24))
        height: 2
        color: root.lineColor
    }

    LinearGradient {
        id: grad
        x1: 0; y1: root.topDepth; x2: 0; y2: root.topDepth + root.bodyHeight
        GradientStop { position: 0; color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, root.panelOpacity) }
        GradientStop { position: 1; color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, root.panelOpacity) }
    }
    LinearGradient {
        id: sheen
        x1: 0; y1: root.topDepth; x2: 0; y2: root.topDepth + Math.min(root.bodyHeight, 60)
        GradientStop { position: 0; color: Theme.glassSheenPeak }
        GradientStop { position: 0.08; color: Theme.glassSheenTop }
        GradientStop { position: 0.48; color: Theme.glassSheenMid }
        GradientStop { position: 1; color: Theme.glassSheenEdge }
    }

    // brackets: parametric corner clamps following borderSize, chamfer, chamferAngle, and bracketColor
    CornerBrackets {
        visible: root.borderMode === "brackets" && root.borderSize > 0
        x: root.leftDepth - 2
        y: root.topDepth - 2
        width: root.bodyWidth + 4
        height: root.bodyHeight + 4
        bracketSize: root.bracketSize
        strokeWidth: Math.max(1, root.borderSize)
        chamfer: root.effChamfer > 0 ? Math.min(root.effChamfer, root.bracketSize * 0.45) : 0
        chamferAngle: root.chamferAngle
        color: root.bracketColor
    }

    Loader { sourceComponent: root.surfaceEffect }

    Item {
        id: bodyItem
        x: root.leftDepth; y: root.topDepth
        width: root.bodyWidth; height: root.bodyHeight
    }

    Loader {
        anchors.fill: parent
        active: root.prismRim && root.width > 0 && root.bodyHeight > 0
        sourceComponent: PrismRim {
            id: rim
            windowOrigin: root.prismWindowOrigin
            path: root.pathFor(rim.rimWidth / 2)
        }
    }

    Behavior on radius { NumberAnimation { duration: Theme.animMs(120); easing.type: Easing.OutCubic } }
    Behavior on chamfer { NumberAnimation { duration: Theme.animMs(120); easing.type: Easing.OutCubic } }
    Behavior on chamferAngle { NumberAnimation { duration: Theme.animMs(120); easing.type: Easing.OutCubic } }
}
