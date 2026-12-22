import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.components

// ScreenBezelLayer (CHAM-21/23/25) — GPU unibody perimeter chassis via QtQuick.Shapes.
// One milled plate with the window cut out of it; with mergeBarsWithBezel the bars are features of the
// same plate (DynamicBar drops its own chassis). A plain frame: the plate and one rim line just inside its edge (plus the
// glow halo when the bar's border is glow). No caps, ticks, bevel or lip: the frame carries no HUD decoration.
// FR-01: the plate wears the top bar's finish (fill, opacity, border; G.bezelFinish) — a fused bar has no chassis of its
// own; the bezel block's own fill/border/opacity keys win.
PanelWindow {
    id: bezelWin

    readonly property real bw: ShellState.bezelWidth
    readonly property bool active: bw > 0
    readonly property alias finish: paint.finish
    readonly property alias rimColor: paint.rimColor
    // while the frame moves with music, FrameMusicLayer draws its line (at the swollen edge) and this one steps aside
    readonly property bool swelling: Ui.frameSwell[outputName] === true
    readonly property string outputName: bezelWin.screen?.name ?? ""
    // half its own width into the plate, so every width lands on whole pixels and none of it covers the opening
    readonly property string rimSvg: active && !swelling && finish.border !== "none" ? contour.cut(finish.borderWidth / 2) : ""
    readonly property alias keyline: paint.keyline

    BezelContour { id: contour; width: bezelWin.width; height: bezelWin.height; outputName: bezelWin.outputName }
    BezelPaint { id: paint; contour: contour }

    readonly property string plateSvg: (width > 0 && height > 0 && active)
        ? "M 0 0 L " + width + " 0 L " + width + " " + height + " L 0 " + height + " Z " + contour.cut(0) : ""

    visible: active && ShellState.barGeometryReady !== false
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore     // always cover the whole output, whatever other layers reserve
    exclusiveZone: 0
    color: "transparent"
    WlrLayershell.namespace: "chameleon-bezel"
    // always under windows (FR-10): one rule in every bar mode, so changing the *other* bar's mode no longer flips whether
    // floating windows pass over the rails; bars (Top) draw on the frame and windows stay inside via gaps_out
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region {}

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {                                     // plate
            fillRule: ShapePath.OddEvenFill
            fillColor: bezelWin.finish.fill === "gradient" ? "transparent" : paint.plateColor
            fillGradient: bezelWin.finish.fill === "gradient" ? plateGrad : null
            strokeColor: "transparent"
            PathSvg { path: bezelWin.plateSvg }
        }
        ShapePath {                                     // glow halo under the rim
            fillColor: "transparent"
            strokeColor: bezelWin.finish.border === "glow" ? Qt.rgba(bezelWin.rimColor.r, bezelWin.rimColor.g, bezelWin.rimColor.b, 0.18) : "transparent"
            strokeWidth: bezelWin.finish.borderWidth + 3
            PathSvg { path: bezelWin.finish.border === "glow" ? bezelWin.rimSvg : "" }
        }
        ShapePath {                                     // dark edge each side of a thin line, as on every other outline
            fillColor: "transparent"
            strokeColor: bezelWin.keyline.width > 0 ? Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, bezelWin.keyline.alpha * bezelWin.rimColor.a) : "transparent"
            strokeWidth: Math.max(0.01, bezelWin.keyline.width)
            PathSvg { path: bezelWin.keyline.width > 0 ? bezelWin.rimSvg : "" }
        }
        ShapePath {                                     // rim
            fillColor: "transparent"
            strokeColor: bezelWin.rimColor
            strokeWidth: bezelWin.finish.borderWidth
            PathSvg { path: bezelWin.rimSvg }
        }
    }

    LinearGradient {
        id: plateGrad
        x1: 0; y1: 0; x2: 0; y2: bezelWin.height
        GradientStop { position: 0; color: paint.plateTop }
        GradientStop { position: 1; color: paint.plateBottom }
    }
}
