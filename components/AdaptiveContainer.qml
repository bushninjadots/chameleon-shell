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
    property string fillMode: inh("fill", "solid")            // solid | glass | none
    property string borderMode: inh("border", "hairline")     // hairline | double-bevel | brackets | none
    property real panelOpacity: inh("opacity", 0.92)
    property real borderSize: inh("borderSize", 1)
    property color fillColor: Theme.fill(fillMode, panelOpacity)
    property color strokeColor: Theme.hairline
    property color bracketColor: Theme.signal
    property real bracketSize: Math.min(16, width / 4, height / 3)
    property bool selected: false        // selection = solid vermilion outline (never a warning look)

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
        ShapePath {
            fillColor: root.fillColor
            strokeColor: root.selected ? Theme.signal
                       : (root.borderMode === "hairline" || root.borderMode === "double-bevel") ? root.strokeColor : "transparent"
            strokeWidth: root.selected ? Math.max(1, root.borderSize) : root.borderSize
            joinStyle: ShapePath.MiterJoin
            PathSvg { path: root.pathFor(root.borderSize / 2) }
        }
        // double-bevel: a second hairline inset by 4px
        ShapePath {
            fillColor: "transparent"
            strokeColor: root.borderMode === "double-bevel" ? root.strokeColor : "transparent"
            strokeWidth: root.borderSize
            PathSvg { path: root.borderMode === "double-bevel" ? root.pathFor(4) : "" }
        }
    }

    // brackets: L-shaped corner marks just outside the body corners
    Repeater {
        model: root.borderMode === "brackets" ? 4 : 0
        Shape {
            id: br
            required property int index
            readonly property bool atRight: index === 1 || index === 2
            readonly property bool atBottom: index >= 2
            readonly property real s: root.bracketSize
            width: s; height: s
            x: atRight ? root.width - s + 2 : -2
            y: atBottom ? root.topDepth + root.bodyHeight - s + 2 : root.topDepth - 2
            ShapePath {
                fillColor: "transparent"
                strokeColor: root.bracketColor
                strokeWidth: 2
                capStyle: ShapePath.FlatCap
                startX: br.atRight ? 0 : br.s;   startY: br.atBottom ? br.s : 0
                PathLine { x: br.atRight ? br.s : 0; y: br.atBottom ? br.s : 0 }
                PathLine { x: br.atRight ? br.s : 0; y: br.atBottom ? 0 : br.s }
            }
        }
    }

    Item {
        id: bodyItem
        x: 0; y: root.topDepth
        width: root.width; height: root.bodyHeight
    }

    Behavior on radius { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
    Behavior on chamfer { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
}
