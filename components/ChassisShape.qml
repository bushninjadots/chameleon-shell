import QtQuick
import QtQuick.Shapes
import qs.services
import "Geometry.js" as G

// ChassisShape — AdaptiveContainer's drawn surface, split so the container can cut an opening out of it (a popout's
// mouth): part "fill" = body fill + glass sheen, part "line" = glow halos, keyline, border, double-bevel line + bridges.
Shape {
    id: root
    required property Item box
    property string part: "fill"
    readonly property bool lines: part === "line" && (box.edged || box.selected)
    readonly property bool fills: part === "fill"
    readonly property var b: box
    // one outline for the five paths that share the borderSize/2 inset; previously each PathSvg rebuilt it
    readonly property string innerPath: root.b.pathFor(root.b.edged || root.b.selected ? root.b.borderSize / 2 : 0)
    preferredRendererType: box.cutout ? Shape.GeometryRenderer : Shape.CurveRenderer
    // glow halo (under the main line)
    ShapePath {
        fillColor: "transparent"
        strokeColor: root.lines && root.b.borderMode === "glow" ? Qt.rgba(root.b.lineColor.r, root.b.lineColor.g, root.b.lineColor.b, 0.10) : "transparent"
        strokeWidth: root.lines ? Math.max(1, root.b.borderSize) + 7 : -1
        PathSvg { path: root.lines && root.b.borderMode === "glow" ? root.innerPath : "" }
    }
    ShapePath {
        fillColor: "transparent"
        strokeColor: root.lines && root.b.borderMode === "glow" ? Qt.rgba(root.b.lineColor.r, root.b.lineColor.g, root.b.lineColor.b, 0.22) : "transparent"
        strokeWidth: root.lines ? Math.max(1, root.b.borderSize) + 3 : -1
        PathSvg { path: root.lines && root.b.borderMode === "glow" ? root.innerPath : "" }
    }
    // two-tone hairline: dark keyline 1px past each side of a thin light border, under it (G.keyline;
    // V-07 / WF-19): holds the edge on cream wallpapers, disappears on dark ones
    ShapePath {
        readonly property var k: G.keyline(root.b.borderMode, root.b.borderSize, root.b.selected)
        fillColor: "transparent"
        strokeColor: root.lines && k.width > 0 ? Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, k.alpha) : "transparent"
        strokeWidth: Math.max(0.01, k.width)
        joinStyle: ShapePath.MiterJoin
        PathSvg { path: root.lines && G.keyline(root.b.borderMode, root.b.borderSize, root.b.selected).width > 0 ? root.innerPath : "" }
    }
    // body fill
    ShapePath {
        fillColor: !root.fills || root.b.fillMode === "gradient" ? "transparent" : root.b.fillColor
        fillGradient: root.fills && root.b.fillMode === "gradient" ? root.b.fillGrad : null
        strokeColor: "transparent"; strokeWidth: -1
        PathSvg { path: root.fills ? root.innerPath : "" }
    }
    // border
    ShapePath {
        fillColor: "transparent"
        strokeColor: root.lines && (root.b.selected || (root.b.lineBorder && root.b.borderSize > 0)) ? root.b.lineColor : "transparent"
        strokeWidth: root.b.selected ? Math.max(1, root.b.borderSize) : root.b.borderSize
        strokeStyle: root.b.borderMode === "dashed" && !root.b.selected ? ShapePath.DashLine : ShapePath.SolidLine
        dashPattern: [4, 3]
        joinStyle: ShapePath.MiterJoin
        PathSvg { path: root.lines ? root.innerPath : "" }
    }
    // glass sheen
    ShapePath {
        strokeColor: "transparent"
        fillColor: "transparent"
        fillGradient: root.fills && root.b.hasSheen ? root.b.sheenGrad : null
        PathSvg { path: root.fills && root.b.hasSheen ? root.b.pathFor(root.b.edged ? root.b.borderSize + 0.5 : 0) : "" }
    }
    LiquidReflection {
        id: reflection
        enabled: root.fills && root.b.liquid && root.b.effectiveScreen != null
        surface: root.b; origin: root.b.prismWindowOrigin
    }
    ShapePath {
        strokeColor: "transparent"; fillColor: "transparent"
        fillGradient: reflection.enabled ? reflection : null
        PathSvg { path: reflection.enabled ? root.innerPath : "" }
    }
    // double-bevel: inner 1px hairline inset by bevelInset (CH-A14: tighter in compact bodies so it clears module content)
    ShapePath {
        fillColor: "transparent"
        strokeColor: root.lines && root.b.borderMode === "double-bevel" && root.b.borderSize > 0 ? Qt.rgba(root.b.lineColor.r, root.b.lineColor.g, root.b.lineColor.b, 0.72) : "transparent"
        strokeWidth: 1
        PathSvg { path: root.lines && root.b.borderMode === "double-bevel" ? root.b.pathFor(root.b.bevelInset) : "" }
    }
    // double-bevel: 45° corner bridge ticks linking outer & inner bevels
    ShapePath {
        fillColor: "transparent"
        strokeColor: root.lines && root.b.borderMode === "double-bevel" && root.b.borderSize > 0 && root.b.effSkew === 0 ? root.b.lineColor : "transparent"
        strokeWidth: 1
        PathSvg { path: root.lines && root.b.borderMode === "double-bevel" && root.b.effSkew === 0 ? G.bevelBridgePath(root.b.bodyWidth, root.b.bodyHeight, root.b.borderSize / 2, root.b.bevelInset, root.b.shapeOpts) : "" }
    }
}
