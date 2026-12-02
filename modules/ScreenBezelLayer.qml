import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.components

// ScreenBezelLayer (CHAM-21/23/25) — GPU unibody perimeter chassis via QtQuick.Shapes.
// One milled plate with the window cut out of it; with mergeBarsWithBezel the bars are features of the
// same plate (DynamicBar drops its own chassis). A plain frame: the plate and one rim line at grow 0.5 (plus the
// glow halo when the bar's border is glow). No caps, ticks, bevel or lip: the frame carries no HUD decoration.
// FR-01: the plate wears the top bar's finish (fill, opacity, border; G.bezelFinish) — a fused bar has no chassis of its
// own; the bezel block's own fill/border/opacity keys win.
PanelWindow {
    id: bezelWin

    readonly property real bw: ShellState.bezelWidth
    readonly property bool active: bw > 0
    readonly property var finish: !ShellState.bezelMerged && (contour.topTabs.length > 0 || contour.bottomTabs.length > 0)
        ? ShellState.resolveBezelFinish(true) : ShellState.bezelFinish
    readonly property color accentInk: Theme.namedColor(finish.accent, Theme.decor)
    readonly property color rimColor: finish.border === "none" ? "transparent"
        : finish.borderColor ? Theme.namedColor(finish.borderColor, Theme.hairline)
        : (finish.border === "accent" || finish.border === "glow") ? accentInk : Theme.hairline
    readonly property color fillInk: Theme.namedColor(finish.fillColor, Theme.base)
    readonly property color plateColor: finish.fill === "none" ? Qt.rgba(fillInk.r, fillInk.g, fillInk.b, Theme.glassFloor)
        : finish.fill === "tinted" ? Qt.rgba(fillInk.r * 0.86 + accentInk.r * 0.14, fillInk.g * 0.86 + accentInk.g * 0.14, fillInk.b * 0.86 + accentInk.b * 0.14, finish.opacity)
        : Qt.rgba(fillInk.r, fillInk.g, fillInk.b, Theme.fill(finish.fill, finish.opacity).a)

    BezelContour { id: contour; width: bezelWin.width; height: bezelWin.height; outputName: bezelWin.screen?.name ?? "" }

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
            fillColor: bezelWin.finish.fill === "gradient" ? "transparent" : bezelWin.plateColor
            fillGradient: bezelWin.finish.fill === "gradient" ? plateGrad : null
            strokeColor: "transparent"
            PathSvg { path: bezelWin.plateSvg }
        }
        ShapePath {                                     // glow halo under the rim
            fillColor: "transparent"
            strokeColor: bezelWin.finish.border === "glow" ? Qt.rgba(bezelWin.rimColor.r, bezelWin.rimColor.g, bezelWin.rimColor.b, 0.18) : "transparent"
            strokeWidth: bezelWin.finish.borderWidth + 3
            PathSvg { path: bezelWin.active && bezelWin.finish.border === "glow" ? contour.cut(0.5) : "" }
        }
        ShapePath {                                     // rim
            fillColor: "transparent"
            strokeColor: bezelWin.rimColor
            strokeWidth: bezelWin.finish.borderWidth
            PathSvg { path: bezelWin.active ? contour.cut(0.5) : "" }
        }
    }

    LinearGradient {
        id: plateGrad
        x1: 0; y1: 0; x2: 0; y2: bezelWin.height
        GradientStop { position: 0; color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, bezelWin.finish.opacity) }
        GradientStop { position: 1; color: Qt.rgba(bezelWin.fillInk.r, bezelWin.fillInk.g, bezelWin.fillInk.b, bezelWin.finish.opacity) }
    }
}
