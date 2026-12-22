import QtQuick
import QtQuick.Shapes
import qs.services
import "ContinuousCorner.js" as CC
import "Geometry.js" as G

// PopoutOutline — the one finish every surface grown out of a bar wears (stage popouts, Bento, Herdr drawer,
// island popups): fill (solid or vertical gradient), the bar's outer + inner glow, the double-bevel 1px inner line,
// then the line itself. Feed it Theme.barPopoutStroke(...) and Theme.barPopoutFill(...) so a popout can never drift
// from its bar. Extra ShapePath children (e.g. Herdr's frameless panel) are appended after these.
Shape {
    id: root
    required property var line           // Theme.barPopoutStroke(bar, host)
    required property var fillSpec       // Theme.barPopoutFill(bar, T, host): { gradient, start, end }
    property color solidFill: fillSpec ? fillSpec.start : "transparent"
    property string fillPath: ""          // closed outline (fill)
    property string strokePath: ""        // open outline (line + glow)
    property real gradTop: 0
    property real gradBottom: height
    readonly property bool lineOn: Boolean(line && line.on && strokePath !== "")
    // double-bevel inner line: the popout body's sides and far edge (top-bar coordinates; far < near opens upward).
    // Left NaN on seam copies, so only the main outline draws it. Inset matches the bar's own inner line.
    property real innerX1: NaN
    property real innerX2: NaN
    property real innerNear: NaN
    property real innerFar: NaN
    property real innerCorner: 0
    property bool innerChamfer: true
    property real innerInset: NaN        // NaN: line width + 3.5 (the bar's inner line in bodies 32px and taller)
    // a panel wider than its island steps out under it: the line turns its near corners and runs along the top to
    // these x (the step's foot); NaN = the side meets the bar edge (plain flare)
    property real innerStepL: NaN
    property real innerStepR: NaN
    readonly property string innerPath: {
        if (!lineOn || line.doubleBevel !== true || !isFinite(innerX1) || !isFinite(innerFar)) return ""
        const i = isFinite(innerInset) && innerInset > 0 ? innerInset : Math.max(1, line.width) + 3.5, dir = innerFar >= innerNear ? 1 : -1
        const x1 = innerX1 + i, x2 = innerX2 - i, fy = innerFar - dir * i
        if (x2 - x1 < 4 || (fy - innerNear) * dir < 4) return ""
        const c = Math.max(0, Math.min(innerCorner - i * 0.41, (x2 - x1) * 0.45, Math.abs(fy - innerNear) * 0.45))
        const turn = (sx, sy, x, y, cx, cy) => c <= 0.5 ? "" : innerChamfer ? " L" + x + " " + y : CC.via(sx, sy, cx, cy, x, y)
        const ny = innerNear + dir * i
        const stepL = isFinite(innerStepL) && innerStepL - i > x1 + c, stepR = isFinite(innerStepR) && innerStepR + i < x2 - c
        const head = stepL ? "M" + (innerStepL - i) + " " + ny + " H" + (x1 + c) + turn(x1 + c, ny, x1, ny + dir * c, x1, ny) : "M" + x1 + " " + innerNear
        const tail = stepR ? " V" + (ny + dir * c) + turn(x2, ny + dir * c, x2 - c, ny, x2, ny) + " H" + (innerStepR + i) : " V" + innerNear
        return head + " V" + (fy - dir * c) + turn(x1, fy - dir * c, x1 + c, fy, x1, fy)
             + " H" + (x2 - c) + turn(x2 - c, fy, x2, fy - dir * c, x2, fy) + tail
    }

    // the outline swells with the screen frame while music plays (Ui.panelSwell; null = never)
    property var swell: null
    property real swellNear: innerNear        // the bar's edge at the mouth (seam copies start their inner line higher)
    readonly property bool swelling: Boolean(swell && swell.source && swell.source.presence > 0.002 && isFinite(innerX1) && isFinite(innerFar))
    layer.enabled: swelling
    layer.smooth: true
    layer.effect: PanelSwell {
        swell: root.swell
        panelBox: Qt.rect(root.innerX1, root.swellNear, root.innerX2 - root.innerX1, root.innerFar - root.swellNear)
        cornerSize: root.innerCorner; cut: root.innerChamfer
        lineWidth: root.lineOn ? root.line.width : 0
    }

    preferredRendererType: Shape.CurveRenderer

    LinearGradient {
        id: grad
        x1: 0; y1: root.gradTop; x2: 0; y2: root.gradBottom
        GradientStop { position: 0; color: root.fillSpec ? root.fillSpec.start : "transparent" }
        GradientStop { position: 1; color: root.fillSpec ? root.fillSpec.end : "transparent" }
    }
    ShapePath {
        fillColor: root.fillSpec && root.fillSpec.gradient ? "transparent" : root.solidFill
        fillGradient: root.fillSpec && root.fillSpec.gradient ? grad : null
        strokeColor: "transparent"; strokeWidth: -1
        PathSvg { path: root.fillPath }
    }
    LiquidReflection {
        id: reflection
        enabled: Boolean(root.fillSpec?.liquid && root.fillPath)
        surface: root; origin: root.fillSpec?.origin || Qt.point(0, 0)
    }
    ShapePath {
        strokeColor: "transparent"; fillColor: "transparent"
        fillGradient: reflection.enabled ? reflection : null
        PathSvg { path: reflection.enabled ? root.fillPath : "" }
    }
    ShapePath {   // outer glow (+7, non-fused glow bars)
        fillColor: "transparent"; strokeColor: root.lineOn ? root.line.halo2 : "transparent"
        strokeWidth: root.lineOn ? root.line.width + 7 : -1
        PathSvg { path: root.lineOn ? root.strokePath : "" }
    }
    ShapePath {   // inner glow (+3)
        fillColor: "transparent"; strokeColor: root.lineOn ? root.line.halo : "transparent"
        strokeWidth: root.lineOn ? root.line.width + 3 : -1
        PathSvg { path: root.lineOn ? root.strokePath : "" }
    }
    ShapePath {   // double-bevel: the bar's 1px inner line, carried round the popout body
        fillColor: "transparent"
        strokeColor: root.innerPath !== "" ? root.line.innerColor : "transparent"
        strokeWidth: root.innerPath !== "" ? 1 : -1
        PathSvg { path: root.innerPath }
    }
    ShapePath {   // two-tone hairline keyline (G.keyline; holds popout edges on bright wallpapers)
        id: keylinePath
        readonly property var k: root.lineOn ? G.keyline(root.line.mode || "", root.line.width, false) : ({ width: 0, alpha: 0 })
        fillColor: "transparent"
        strokeColor: k.width > 0 ? Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, k.alpha) : "transparent"
        strokeWidth: Math.max(0.01, k.width)
        joinStyle: ShapePath.MiterJoin
        PathSvg { path: keylinePath.k.width > 0 ? root.strokePath : "" }
    }
    ShapePath {
        fillColor: "transparent"
        strokeColor: root.lineOn ? root.line.color : "transparent"
        strokeWidth: root.lineOn ? root.line.width : -1
        strokeStyle: root.lineOn && root.line.dashed ? ShapePath.DashLine : ShapePath.SolidLine
        PathSvg { path: root.lineOn ? root.strokePath : "" }
    }
}
