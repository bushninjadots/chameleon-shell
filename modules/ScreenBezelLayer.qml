import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import qs.services
import "../components/Geometry.js" as G

// ScreenBezelLayer (CHAM-21/23/25) — GPU unibody perimeter chassis via QtQuick.Shapes.
// One milled plate with the window cut out of it; with mergeBarsWithBezel the bars are features of the
// same plate (DynamicBar drops its own chassis). Every stroke is a cut edge or a measurement:
//   rim    1px Theme.hairline at grow 0.5 (one device pixel on the frame side)     — all modes
//   lip    1px Theme.elevated at grow 2.5                                           — solid, bw ≥ 10
//   bevel  1px Theme.hairline @ .5 at grow 3.5 + 45° corner bridges                — cockpit, bw ≥ 10
//   ticks  centered vernier grid on the side rails, clear of corner reach          — bw ≥ 8
//   caps   Theme.signal witness marks hugging the real corner                      — cockpit
PanelWindow {
    id: bezelWin

    readonly property var bcfg: ShellState.bezelCfg
    readonly property string mode: bcfg.mode || "off"
    readonly property bool cockpit: mode === "cockpit"
    readonly property real bw: ShellState.bezelWidth
    readonly property bool active: bw > 0
    readonly property bool merged: ShellState.bezelMerged
    readonly property real innerR: ShellState.bezelInnerRadius !== undefined ? Number(ShellState.bezelInnerRadius)
        : bcfg.innerRadius !== undefined ? Math.max(0, Math.min(28, Number(bcfg.innerRadius))) : (ShellState.barValue("top", "cornerRadius") || 6)
    readonly property real innerCh: ShellState.bezelInnerChamfer !== undefined ? Number(ShellState.bezelInnerChamfer)
        : bcfg.innerChamfer !== undefined ? Math.max(0, Math.min(28, Number(bcfg.innerChamfer))) : (ShellState.barValue("top", "chamferSize") || 0)
    readonly property bool vernier: bcfg.vernierTicks !== false && bw >= 8

    // Inner window cutout. Merged: top/bottom spans grow to hold the bars, so bars, rails and corners are one piece.
    readonly property real x0: bw
    readonly property real y0: ShellState.bezelRimTop
    readonly property real x1: Math.max(x0 + 20, width - bw)
    readonly property real y1: Math.max(y0 + 20, height - ShellState.bezelRimBottom)
    readonly property real iw: x1 - x0
    readonly property real ih: y1 - y0
    // merged notched bars: notch pos/width are relative to DynamicBar's bar box
    readonly property real barX: ShellState.bezelBarX !== undefined ? Number(ShellState.bezelBarX) : (bw + 2)
    readonly property var corner: G.bezelCorner({ innerChamfer: innerCh, innerRadius: innerR }, iw, ih)
    // CHAM-27 TAB islands this screen's bars report (absolute x); extruded from the rim, one outline with it
    readonly property string outputName: screen ? screen.name : ""
    readonly property var topTabs: Ui.frameTabs[outputName + ":top"] || []
    readonly property var bottomTabs: Ui.frameTabs[outputName + ":bottom"] || []
    readonly property bool hasTabs: topTabs.length > 0 || bottomTabs.length > 0

    function cut(grow) {
        return G.cutoutPath(x0, y0, x1, y1, {
            radius: corner.radius, chamfer: corner.chamfer, grow: grow,
            shoulder: corner.style === "round" ? Math.min(corner.radius * 0.25, 4) : 0,
            barX: barX, barW: width - barX * 2,
            topNotches: ShellState.bezelTopNotches, bottomNotches: ShellState.bezelBottomNotches,
            topTabs: topTabs, bottomTabs: bottomTabs
        })
    }

    readonly property string plateSvg: (width > 0 && height > 0 && active)
        ? "M 0 0 L " + width + " 0 L " + width + " " + height + " L 0 " + height + " Z " + cut(0) : ""
    readonly property bool showLip: mode === "solid" && bw >= 10
    readonly property bool showBevel: cockpit && bw >= 10
    readonly property real tickMajor: mode === "hairline" ? 0 : Math.min(bw - 3, Math.round(bw * 0.5))
    readonly property real tickMinor: Math.min(bw - 3, Math.max(2, Math.round(bw * 0.25)))
    readonly property string tickSvg: vernier
        ? G.railTicks(x0, x1, y0 + corner.reach + 12, y1 - corner.reach - 12, 24, 4, tickMinor, tickMajor) : ""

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
            fillColor: Theme.base
            strokeColor: "transparent"
            PathSvg { path: bezelWin.plateSvg }
        }
        ShapePath {                                     // rim
            fillColor: "transparent"
            strokeColor: Theme.hairline
            strokeWidth: 1
            PathSvg { path: bezelWin.active ? bezelWin.cut(0.5) : "" }
        }
        ShapePath {                                     // machined lip (solid)
            fillColor: "transparent"
            strokeColor: bezelWin.showLip ? Theme.elevated : "transparent"
            strokeWidth: 1
            PathSvg { path: bezelWin.showLip ? bezelWin.cut(2.5) : "" }
        }
        ShapePath {                                     // bevel + corner bridges (cockpit)
            fillColor: "transparent"
            strokeColor: bezelWin.showBevel ? Qt.rgba(Theme.hairline.r, Theme.hairline.g, Theme.hairline.b, Theme.hairline.a * 0.5) : "transparent"
            strokeWidth: 1
            PathSvg { path: bezelWin.showBevel ? bezelWin.cut(3.5) + " " + G.cutoutBridges(bezelWin.x0, bezelWin.y0, bezelWin.x1, bezelWin.y1, bezelWin.corner, 0.5, 3.5) : "" }
        }
        ShapePath {                                     // vernier side ticks
            fillColor: "transparent"
            strokeColor: bezelWin.tickSvg ? Qt.rgba(Theme.muted.r, Theme.muted.g, Theme.muted.b, 0.4) : "transparent"
            strokeWidth: 1
            capStyle: ShapePath.FlatCap
            PathSvg { path: bezelWin.tickSvg }
        }
        ShapePath {                                     // corner caps (cockpit)
            fillColor: "transparent"
            strokeColor: bezelWin.cockpit ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.85) : "transparent"
            strokeWidth: 1.5
            capStyle: ShapePath.FlatCap
            joinStyle: ShapePath.MiterJoin
            PathSvg { path: bezelWin.cockpit ? G.cornerCaps(bezelWin.x0, bezelWin.y0, bezelWin.x1, bezelWin.y1, bezelWin.corner, 10, 2) : "" }
        }
    }
}
