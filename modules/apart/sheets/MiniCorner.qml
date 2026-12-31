pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import qs.services
import "../../bar/BarGeometry.js" as BarGeometry
import "../../../components/CornerGeometry.js" as CornerGeometry

// MiniCorner — a corner piece (CornerDock) as it stands: one or two modules in a row, three or more along both edges.
Item {
    id: pod
    required property string cornerId
    property string output: ""
    required property real stageW
    required property real stageH
    property var carry: null              // hands/Carry.qml: its modules can be picked up
    readonly property bool isRight: cornerId === "tr" || cornerId === "br"
    readonly property bool isBottom: cornerId === "bl" || cornerId === "br"
    readonly property string barId: isBottom ? "bottom" : "top"
    readonly property var keys: ((ShellState.layout || {}).corners || {})[cornerId] || []
    readonly property bool elbow: keys.length >= 3
    readonly property var own: (ShellState.layout.cornerStyles || {})[cornerId] || ({})
    readonly property bool framed: ShellState.barInFrame(barId)
    readonly property bool flush: framed || ShellState.bar(barId).attach === "flush" || ShellState.bar(barId).shape === "full"
    readonly property real gap: flush ? 0 : Math.max(0, BarGeometry.numberOr(ShellState.bar("top").gapsOut, 6))
    readonly property real armW: Math.max(44, hub.implicitWidth + 16, down.implicitWidth + 16)
    readonly property real armH: 38
    readonly property var line: Theme.barPopoutStroke({ barId: "top", edge: barId }, null)
    readonly property var spec: CornerGeometry.cornerMorphSpec(cornerId, keys.length, {
        radius: Number(ShellState.barValue("top", "cornerRadius")) || 0, chamfer: Number(ShellState.barValue("top", "chamferSize")) || 0,
        chamferAngle: Number(ShellState.barValue("top", "chamferAngle")) || 45, flush: flush, cornerStyle: own,
        concave: (ShellState.bar("top").notches || []).some(n => n && n.curve === "concave"),
        bezelChamfer: ShellState.bezelWidth > 0 ? ShellState.bezelInnerChamfer : 0, bezelRadius: ShellState.bezelWidth > 0 ? ShellState.bezelInnerRadius : 0 })
    visible: keys.length > 0
    width: elbow ? armW + across.implicitWidth + 18 : across.implicitWidth + 28
    height: elbow ? armH + down.implicitHeight + 16 : 42
    x: isRight ? stageW - width - ShellState.bezelRight - gap : ShellState.bezelLeft + gap
    y: isBottom ? stageH - height - ShellState.bezelRimBottom - gap : ShellState.bezelRimTop + gap

    PaperBar { id: paper; output: pod.output; barId: pod.barId; barH: 32; barW: pod.armW }
    component Mod: MiniModule { required property var modelData; carry: pod.carry; key: String(modelData); room: 26; paper: paper; section: pod.cornerId }
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: Theme.fill(ShellState.barValue("top", "fill") || "solid", Number(ShellState.barValue("top", "opacity") ?? 0.92))
            strokeColor: pod.line.on ? pod.line.color : "transparent"
            strokeWidth: pod.line.on ? pod.line.width : -1
            PathSvg { path: pod.visible ? CornerGeometry.cornerPath(pod.width, pod.height, Object.assign({ inset: pod.line.on ? pod.line.width / 2 : 0, armX: pod.armW, armY: pod.armH }, pod.spec)) : "" }
        }
    }
    Item {
        id: hub
        visible: pod.elbow
        implicitWidth: first.implicitWidth
        width: pod.armW; height: pod.armH
        x: pod.isRight ? pod.width - width : 0; y: pod.isBottom ? pod.height - height : 0
        MiniModule { id: first; anchors.centerIn: parent; carry: pod.carry; key: pod.elbow ? String(pod.keys[0]) : ""; room: 26; paper: pod.elbow ? paper : null; section: pod.cornerId }
    }
    Row {
        id: across
        spacing: 6
        x: !pod.elbow ? (pod.width - width) / 2 : pod.isRight ? 8 : pod.armW + 6
        y: pod.isBottom ? pod.height - ((pod.elbow ? pod.armH : pod.height) + height) / 2 : ((pod.elbow ? pod.armH : pod.height) - height) / 2
        Repeater { model: pod.keys.filter((_, i) => !pod.elbow || i % 2 === 1); Mod {} }
    }
    Column {
        id: down
        spacing: 6
        x: pod.isRight ? pod.width - (pod.armW + width) / 2 : (pod.armW - width) / 2
        y: pod.isBottom ? 8 : pod.armH + 8
        Repeater { model: pod.elbow ? pod.keys.filter((_, i) => i > 0 && i % 2 === 0) : []; Mod { narrow: true; anchors.horizontalCenter: parent?.horizontalCenter } }
    }
}
