pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import qs.services
import qs.modules.bar
import qs.modules.apart.hands
import "../../bar/ModuleCatalog.js" as Catalog
import "../ApartMath.js" as AM
import "../../../components/CornerShapes.js" as CornerShapes

// MiniCorner — a corner piece (CornerDock) as it stands: the same shape, the same modules in the same places.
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
    readonly property var own: (ShellState.layout.cornerStyles || {})[cornerId] || ({})
    readonly property string kind: CornerShapes.kindOf(own.style, ShellState.cutCorners)
    readonly property bool framed: ShellState.bezelWidth > 0 && kind !== "island"
    readonly property string fill: framed ? ShellState.bezelFinish.fill : ShellState.barValue("top", "fill") || "solid"
    readonly property var line: Theme.barPopoutStroke({ barId: "top", edge: barId, bezelMerged: framed }, null)
    readonly property var outline: CornerShapes.paths(pieces.plan, cornerId, framed && fill !== "glass" ? 3 : 0, 0)
    visible: keys.length > 0
    width: pieces.plan.w; height: pieces.plan.h
    x: isRight ? stageW - width - ShellState.bezelRight : ShellState.bezelLeft
    y: isBottom ? stageH - height - ShellState.bezelRimBottom : ShellState.bezelRimTop

    PaperBar { id: paper; output: pod.output; barId: pod.barId; barH: 32 }
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: Theme.fill(pod.fill, pod.framed ? ShellState.bezelFinish.opacity : Number(ShellState.barValue("top", "opacity") ?? 0.92))
            strokeColor: "transparent"; strokeWidth: -1
            PathSvg { path: pod.visible ? pod.outline.plate : "" }
        }
        ShapePath {
            fillColor: "transparent"
            strokeColor: pod.line.on ? pod.line.color : "transparent"
            strokeWidth: pod.line.on ? pod.line.width : -1
            PathSvg { path: pod.visible ? pod.outline.edge : "" }
        }
    }
    CornerPieces {
        id: pieces
        anchors.fill: parent
        enabled: false                     // a picture: the hand over it takes the mouse
        barWin: paper; cornerId: pod.cornerId; keys: pod.keys; kind: pod.kind
        gap: Math.max(8, Number(ShellState.bar("top").gapsOut) || 0)
    }
    Repeater {
        model: pod.keys
        Holder {
            id: hold
            required property string modelData
            required property int index
            readonly property Item on: pieces.live.indexOf(index) >= 0 ? pieces.slotAt(index) : null
            visible: on !== null
            x: on ? on.x - 2 : 0; y: on ? on.y - 2 : 0; width: on ? on.width + 4 : 0; height: on ? on.height + 4 : 0
            carry: pod.carry; key: modelData; label: AM.sentence(Catalog.label(modelData.split("_")[0]))
            Accessible.role: Accessible.Button
            Accessible.name: label
            Accessible.onPressAction: open()
            onPicked: open()
            function open() { Ui.settingsTab = "bar/modules"; Ui.settingsFocusModule = ""; Ui.settingsFocusModule = Catalog.keyOf("corner", pod.cornerId, modelData) }
            Binding { target: hold.on; property: "opacity"; value: 0.25; when: hold.on !== null && hold.mine }
            Rectangle { anchors.fill: parent; visible: parent.containsMouse && pod.carry !== null; radius: Theme.corner(6); antialiasing: true; color: Qt.alpha(Theme.text, 0.16) }
        }
    }
}
