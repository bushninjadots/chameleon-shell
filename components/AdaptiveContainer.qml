import QtQuick
import QtQuick.Shapes
import qs.services
import "Geometry.js" as G

// AdaptiveContainer — every bar, island, drawer and panel is drawn by this one parametric shape.
//
// Set the shape directly (radius, chamfer, corners, notches) or let it inherit from ShellState by
// setting barId (+ moduleKey for a per-module override). Children go in `content` area = the body
// (notch tabs extend below/above it; put things into a tab with `tabAt(i)`).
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
    property real radius: inh("cornerRadius", 8)
    property real chamfer: inh("chamferSize", 0)
    property real chamferAngle: inh("chamferAngle", 45)
    property var corners: null          // { tl:{radius,chamfer}, … } per-corner overrides
    property var notches: []            // see Geometry.js
    property real bodyHeight: height - topDepth - bottomDepth

    // ── surface ──
    // fill:   solid | glass (frosted: translucent + top sheen; real blur via the Hyprland layer rule) |
    //         gradient (surface → base) | tinted (signal-tinted base) | none
    // border: hairline | double-bevel | brackets | accent (signal line) | glow (signal + soft halo) | dashed | none
    property string fillMode: inh("fill", "solid")
    property string borderMode: inh("border", "hairline")
    property string accentName: inh("accent", "")
    property string borderColorName: inh("borderColor", "")
    readonly property color resolvedAccent: Theme.namedColor(accentName, Theme.signal)
    property real panelOpacity: inh("opacity", 0.92)
    property real borderSize: inh("borderSize", 1)
    property color fillColor: fillMode === "tinted"
        ? Qt.rgba(Theme.base.r * 0.86 + resolvedAccent.r * 0.14, Theme.base.g * 0.86 + resolvedAccent.g * 0.14, Theme.base.b * 0.86 + resolvedAccent.b * 0.14, panelOpacity)
        : fillMode === "glass" ? Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, Math.min(panelOpacity, 0.55))
        : Theme.fill(fillMode, panelOpacity)
    property color strokeColor: borderColorName ? Theme.namedColor(borderColorName, Theme.hairline) : Theme.hairline
    property color bracketColor: borderColorName ? Theme.namedColor(borderColorName, resolvedAccent) : resolvedAccent
    property real bracketSize: Math.min(16, width / 4, height / 3)
    property bool selected: false        // selection = solid vermilion outline (never a warning look)
    readonly property bool lineBorder: ["hairline", "double-bevel", "accent", "glow", "dashed"].indexOf(borderMode) !== -1
    readonly property color lineColor: selected ? Theme.signal
        : borderColorName ? Theme.namedColor(borderColorName, resolvedAccent)
        : (borderMode === "accent" || borderMode === "glow" ? resolvedAccent : strokeColor)

    readonly property real topDepth: G.maxDepth(width, notches, "top")
    readonly property real bottomDepth: G.maxDepth(width, notches, "bottom")
    readonly property alias body: bodyItem
    default property alias content: bodyItem.data

    readonly property var shapeOpts: ({ radius: radius, chamfer: chamfer, chamferAngle: chamferAngle,
                                        corners: corners, notches: notches })
    function pathFor(inset) { return G.path(width, bodyHeight, Object.assign({ inset: inset }, shapeOpts)) }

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
        // body
        ShapePath {
            fillColor: root.fillMode === "gradient" ? "transparent" : root.fillColor
            fillGradient: root.fillMode === "gradient" ? grad : null
            strokeColor: (root.selected || (root.lineBorder && root.borderSize > 0)) ? root.lineColor : "transparent"
            strokeWidth: root.selected ? Math.max(1, root.borderSize) : root.borderSize
            strokeStyle: root.borderMode === "dashed" && !root.selected ? ShapePath.DashLine : ShapePath.SolidLine
            dashPattern: [4, 3]
            joinStyle: ShapePath.MiterJoin
            PathSvg { path: root.pathFor(root.borderSize / 2) }
        }
        // glass sheen: a soft highlight fading down from the top edge
        ShapePath {
            strokeColor: "transparent"
            fillColor: "transparent"
            fillGradient: root.fillMode === "glass" ? sheen : null
            PathSvg { path: root.fillMode === "glass" ? root.pathFor(root.borderSize + 0.5) : "" }
        }
        // double-bevel: a second hairline inset cleanly inside the outer stroke
        ShapePath {
            fillColor: "transparent"
            strokeColor: root.borderMode === "double-bevel" && root.borderSize > 0 ? root.lineColor : "transparent"
            strokeWidth: Math.max(1, root.borderSize)
            PathSvg { path: root.borderMode === "double-bevel" ? root.pathFor(Math.max(1, root.borderSize) + 3) : "" }
        }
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
        GradientStop { position: 0; color: Qt.rgba(1, 1, 1, 0.09) }
        GradientStop { position: 0.5; color: Qt.rgba(1, 1, 1, 0.025) }
        GradientStop { position: 1; color: Qt.rgba(1, 1, 1, 0) }
    }

    // brackets: parametric corner clamps following borderSize, chamfer, chamferAngle, and bracketColor
    CornerBrackets {
        visible: root.borderMode === "brackets" && root.borderSize > 0
        x: -2
        y: root.topDepth - 2
        width: root.width + 4
        height: root.bodyHeight + 4
        bracketSize: root.bracketSize
        strokeWidth: Math.max(1, root.borderSize)
        chamfer: root.chamfer > 0 ? Math.min(root.chamfer, root.bracketSize * 0.45) : 0
        chamferAngle: root.chamferAngle
        color: root.bracketColor
    }

    Item {
        id: bodyItem
        x: 0; y: root.topDepth
        width: root.width; height: root.bodyHeight
    }

    Behavior on radius { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
    Behavior on chamfer { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
    Behavior on chamferAngle { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
}
