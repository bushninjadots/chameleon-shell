pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import qs.services
import qs.components
import "../../../components/Geometry.js" as G
import "../../WindowFocusRules.js" as WFR

// WindowTrim — every line round one window of WindowsSheet: the border Hyprland draws, the shell's window frame with its name,
// and the lit edge. The same rules as the desktop (WindowFocusRules, WindowFocusOverlay); a line thinner than one dot of this
// small screen is drawn one dot thick.
Item {
    id: trim
    required property bool front
    required property real rounding
    required property real gapsIn
    property string cls: ""
    property real clearAbove: 0                                                   // free room over the window, for its name
    property real px: 1
    readonly property var geo: ShellState.geometry || ({})
    readonly property var modes: WFR.modes(geo, ShellState.windowLineless)
    readonly property string mode: front ? modes.active : modes.unfocused
    readonly property var frame: geo.frame || ({})
    readonly property bool linked: frame.linkFrameGeometry !== false

    // Hyprland's own border, outside the window
    readonly property var hb: geo.hyprBorder || ({})
    readonly property string role: (front ? hb.active : hb.inactive) || "auto"
    readonly property real thick: { const b = Math.max(0, Number(Hypr.decorationValue("border_size", 1)) || 0); return b * Math.max(1, px) }
    readonly property bool ownRing: front && role === "auto" && Hypr.overlayRing       // the shell's frame is the ring then
    readonly property color ink: role === "auto" ? (front ? Theme.windowLine : Theme.hairline) : Theme.namedColor(role, Theme.rim)
    readonly property real turn: (Number(hb.angle) || 0) * Math.PI / 180
    Shape {
        x: -trim.thick; y: -trim.thick; width: trim.width + 2 * trim.thick; height: trim.height + 2 * trim.thick
        visible: trim.thick > 0 && !trim.ownRing && trim.role !== "none" && !ShellState.windowLineless
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillRule: ShapePath.OddEvenFill
            strokeWidth: -1; strokeColor: "transparent"
            fillGradient: LinearGradient {
                readonly property real reach: (Math.abs(Math.cos(trim.turn)) * trim.width + Math.abs(Math.sin(trim.turn)) * trim.height) / 2
                x1: trim.width / 2 - Math.cos(trim.turn) * reach; y1: trim.height / 2 + Math.sin(trim.turn) * reach
                x2: trim.width / 2 + Math.cos(trim.turn) * reach; y2: trim.height / 2 - Math.sin(trim.turn) * reach
                GradientStop { position: 0; color: trim.ink }
                GradientStop { position: 1; color: trim.front && trim.role !== "auto" ? Qt.alpha(Theme.hairline, 0.55) : trim.ink }
            }
            PathSvg {
                path: trim.width < 1 || trim.thick <= 0 ? "" : G.path(trim.width + 2 * trim.thick, trim.height + 2 * trim.thick, { radius: trim.rounding > 0 ? trim.rounding + trim.thick : 0 })
                    + " " + G.path(trim.width + 2 * trim.thick, trim.height + 2 * trim.thick, { radius: trim.rounding, inset: trim.thick })
            }
        }
    }
    // the shell's frame, in the gap
    AdaptiveContainer {
        readonly property real pad: trim.front ? WFR.effectivePad(ShellState.windowFocusPadding, trim.gapsIn, false) : 2
        readonly property real inner: ShellState.bezelWidth > 0 ? ShellState.bezelEffectiveRadius(trim.width, trim.height) : Math.min(ShellState.barValue("top", "cornerRadius") || 0, 14)
        readonly property real cut: !trim.linked ? Number(trim.frame.frameChamfer ?? 8)
            : ShellState.bezelWidth > 0 ? ShellState.bezelEffectiveChamfer(trim.width, trim.height) : Math.min(ShellState.barValue("top", "chamferSize") || 0, 14)
        x: -pad; y: -pad; width: trim.width + 2 * pad; height: trim.height + 2 * pad
        visible: trim.mode !== "none"
        fillMode: "none"; lineless: false
        borderMode: trim.mode === "none" ? "hairline" : trim.mode
        borderSize: (trim.front ? ShellState.windowFocusStroke : 1) * Math.max(1, trim.px)
        chamfer: cut
        chamferAngle: ShellState.barValue("top", "chamferAngle") || 45
        radius: WFR.frameRadius(trim.rounding, pad, trim.linked, cut, trim.linked ? inner : Number(trim.frame.frameRadius) || 0)
        borderColorName: trim.front ? (trim.geo.windowFocus || {}).color || "" : ""
        strokeColor: trim.front ? Theme.windowLine : Theme.hairline
    }
    Rectangle {
        readonly property string look: trim.frame.frameTabStyle || "clipped"
        readonly property real pad: ShellState.windowFocusPadding
        visible: trim.modes.showTab && (trim.front ? trim.mode === "double-bevel" || trim.mode === "stepped" : trim.mode !== "none") && WFR.chipPlacement(trim.clearAbove - pad, 0, 14) === "above"
        x: 10; y: -17 - pad; height: 16; width: name.implicitWidth + 12; radius: look === "pill" ? 8 : 0
        color: look === "pill" && trim.front ? Theme.windowLine : Qt.alpha(Theme.base, 0.92)
        border.width: look === "minimal" ? 0 : 1; border.color: trim.front ? Theme.windowLine : Theme.hairline
        Text { id: name; anchors.centerIn: parent; textFormat: Text.PlainText; text: (trim.cls || qsTr("window")).toUpperCase(); color: parent.look === "pill" && trim.front ? Theme.base : trim.front ? Theme.windowLine : Theme.muted; font { family: Theme.font; pixelSize: Theme.sizeSm; weight: Font.Bold } }
    }
    readonly property var lit: WFR.litEdge(geo)
    Repeater {
        model: trim.lit.on ? trim.lit.edges : []
        LitEdge {
            required property string modelData
            anchors { fill: parent; margins: -1 }
            edge: modelData; lit: trim.front || trim.lit.showUnfocused; strength: trim.front ? 1 : 0.35
            thickness: trim.lit.thickness; glow: trim.lit.glow; clear: trim.lit.inset + trim.rounding
            color: Theme.namedColor(trim.lit.color, Theme.windowLine)
        }
    }
}
