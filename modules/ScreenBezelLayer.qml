import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.components
import qs.modules.widgets.frame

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
    readonly property string rimSvg: active && !swelling && !paint.joined && finish.border !== "none" ? contour.cut(finish.borderWidth / 2) : ""
    readonly property alias keyline: paint.keyline

    BezelContour { id: contour; width: bezelWin.width; height: bezelWin.height; outputName: bezelWin.outputName }
    BezelPaint { id: paint; contour: contour }

    readonly property string plateSvg: (width > 0 && height > 0 && active)
        ? "M 0 0 L " + width + " 0 L " + width + " " + height + " L 0 " + height + " Z " + contour.cut(swelling ? paint.lineDepth : 0) : ""

    visible: active && ShellState.barGeometryReady !== false
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore     // always cover the whole output, whatever other layers reserve
    exclusiveZone: 0
    color: "transparent"
    WlrLayershell.namespace: "chameleon-bezel"
    // always under windows (FR-10): one rule in every bar mode, so changing the *other* bar's mode no longer flips whether
    // floating windows pass over the rails; bars (Top) draw on the frame and windows stay inside via gaps_out
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.keyboardFocus: panels.active ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None     // a note in the frame can be written in
    mask: Region { regions: panels.item?.regions ?? [] }     // clicks reach the widgets in the frame, and pass everywhere else

    // a window that has the display to itself, and whose colour the frame has now (WindowMatch): the gap round it is filled in
    Rectangle {
        anchors.fill: parent
        color: Theme.base
        opacity: paint.joined ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: Theme.animMs(360); easing.type: Easing.InOutCubic } }
    }

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {                                     // plate
            fillRule: ShapePath.OddEvenFill
            fillColor: bezelWin.finish.fill === "gradient" && !paint.joined ? "transparent" : paint.plateColor
            fillGradient: bezelWin.finish.fill === "gradient" && !paint.joined ? plateGrad : null
            strokeColor: "transparent"
            PathSvg { path: bezelWin.plateSvg }
        }
    }

    BezelRim {
        anchors.fill: parent
        finish: bezelWin.finish; rimColor: bezelWin.rimColor; keyline: bezelWin.keyline; svg: bezelWin.rimSvg
        topMouth: bezelWin.mouth("top"); bottomMouth: bezelWin.mouth("bottom")
    }
    // the desktop widgets that hang from the frame. They are drawn in this window: over another one's plate they could end up under it
    Loader {
        id: panels
        anchors.fill: parent
        active: bezelWin.active && (WidgetLayoutService.editMode || WidgetLayoutService.frameWidgets(bezelWin.outputName).length > 0)
        sourceComponent: FramePanels { screen: bezelWin.screen; outputName: bezelWin.outputName; outline: contour; ground: paint.plateBottom }
    }

    // the strip that window leaves for them, as Hyprland understands it: a window that only reserves room
    LazyLoader {
        readonly property var strip: panels.item?.strip ?? null
        active: strip !== null
        PanelWindow {
            readonly property string edge: panels.item?.strip?.edge ?? "right"
            readonly property bool flat: edge === "top" || edge === "bottom"
            screen: bezelWin.screen
            anchors { top: edge !== "bottom"; bottom: edge !== "top"; left: edge !== "right"; right: edge !== "left" }
            implicitWidth: 1; implicitHeight: 1
            exclusiveZone: panels.item?.strip?.size ?? 0
            color: "transparent"
            mask: Region {}
            WlrLayershell.namespace: "chameleon-frame-strip"
            WlrLayershell.layer: WlrLayer.Overlay      // Hyprland gives room layer by layer: last, so a floating bar keeps its place
        }
    }
    // the windows moved with it, and Hyprland says nothing about that
    readonly property string stripKey: JSON.stringify(panels.item?.strip ?? null)
    onStripKeyChanged: WindowMatch.moved()
    Component.onDestruction: if (stripKey !== "null") WindowMatch.moved()
    FrameOver { screen: bezelWin.screen; outputName: bezelWin.outputName; widgets: panels.item?.widgets ?? []; edges: panels.item?.edges ?? []; guest: panels.item?.under ?? null }

    // an open panel's mouth on a bar that is part of the frame
    function mouth(id) { const l = ShellState.barInFrame(id) ? Ui.frameLinks[bezelWin.outputName + ":" + id] : null; return l ? l.popout || l.bento || null : null }

    LinearGradient {
        id: plateGrad
        x1: 0; y1: 0; x2: 0; y2: bezelWin.height
        GradientStop { position: 0; color: paint.plateTop }
        GradientStop { position: 1; color: paint.plateBottom }
    }
}
