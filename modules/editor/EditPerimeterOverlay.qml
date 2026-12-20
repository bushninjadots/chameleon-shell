pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.components
import "../../components/CornerGeometry.js" as CornerGeometry
import "./PerimeterDrag.js" as PDrag
import "./NotchSize.js" as NS

// EditPerimeterOverlay — full-screen perimeter drop zones, morphed corner/edge previews,
// and direct-manipulation notch select/drag/resize handles while Ui.editMode is active.
PanelWindow {
    id: ov
    required property var editor
    readonly property string outputName: screen ? screen.name : ""
    readonly property bool draggingModule: Ui.drag !== null
    // dropping on a bar that is off turns it on (ModuleCatalog.moveModuleAnywhere); say so before the drop
    readonly property string offNote: hotTarget && hotTarget.barId && (ShellState.layout.bars?.[hotTarget.barId] || {}).enabled === false
        ? " · TURNS THIS BAR ON" : ""
    readonly property var hotTarget: draggingModule ? PDrag.hitTarget(Ui.drag.x, Ui.drag.y, width, height, Ui.barRects, outputName) : null

    readonly property var notchItems: PDrag.collectNotchItems(Ui.barRects, Ui.notchDrag, ov.outputName)
    readonly property real frameSafeMargin: NS.safeMargin(ShellState.bezelWidth, ShellState.bezelInnerChamfer, ShellState.bezelInnerRadius)

    visible: Ui.editMode
    screen: ov.editor.screenNow
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    exclusiveZone: 0
    color: "transparent"
    WlrLayershell.namespace: "chameleon-perimeter-edit"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: ov.draggingModule ? emptyMask : (Ui.notchDrag !== null ? null : handlesMask)

    readonly property var maskRects: PDrag.buildEditMaskRects(ov.notchItems, Ui.selectedNotch)
    function cursorFor(kind) { return ({ h: Qt.SizeHorCursor, v: Qt.SizeVerCursor, fdiag: Qt.SizeFDiagCursor, bdiag: Qt.SizeBDiagCursor })[kind] || Qt.SizeAllCursor }
    function beginHandle(it, handleName, screenPt) {
        if (!it) return
        Ui.selected = null
        Ui.selectedNotch = { barId: it.barId, index: it.index, screen: ov.screen }
        Ui.notchDrag = PDrag.makeNotchDrag(it, handleName, screenPt)
    }
    function moveHandle(screenPt, modifiers) {
        const d = Ui.notchDrag
        if (!d) return
        const free = Boolean(modifiers & Qt.ShiftModifier)
        const next = PDrag.notchHandleUpdate(d.base, d.handle, screenPt.x - d.startPt.x, screenPt.y - d.startPt.y, d.barLen, d.edge, free, ov.frameSafeMargin)
        const dst = d.handle === "body" ? PDrag.detectNotchTransferEdge(screenPt.x, screenPt.y, ov.width, ov.height, d.edge) : d.barId
        const tPos = dst !== d.barId ? PDrag.transferPos(screenPt.x, screenPt.y, ov.width, ov.height, dst, free) : undefined
        Ui.notchDrag = Object.assign({}, d, next, { targetEdge: dst, transferPos: tPos, moved: true })
    }
    function commitHandle() {
        const d = Ui.notchDrag
        if (!d) return
        if (!d.moved) { Ui.notchDrag = null; return }   // a click on a handle selects; only a real drag writes the layout
        const L = ShellState.clone(ShellState.layout)
        const res = PDrag.applyNotchEdit(L, d.barId, d.index, d, d.targetEdge)
        Ui.notchDrag = null
        ShellState.layout = res.layout
        ShellState.scheduleSave("layout")
        Ui.selectedNotch = { barId: res.barId, index: res.index, screen: ov.screen }
    }
    function cancelHandle() { Ui.notchDrag = null }

    Region { id: emptyMask }
    EditMaskPool { id: handlesMask; rects: ov.maskRects.all }

    // Perimeter edge & corner drop guide rails (only visible while dragging a module)
    Item {
        visible: ov.draggingModule
        anchors.fill: parent

        Repeater {
            model: [
                { id: "top",    x: 96, y: 4, w: ov.width - 192, h: 36, label: "TOP" },
                { id: "bottom", x: 96, y: ov.height - 40, w: ov.width - 192, h: 36, label: "BOTTOM" },
                { id: "left",   x: 4,  y: 96, w: 36, h: ov.height - 192, label: "LEFT" },
                { id: "right",  x: ov.width - 40, y: 96, w: 36, h: ov.height - 192, label: "RIGHT" }
            ]
            Rectangle {
                required property var modelData
                readonly property bool isHot: ov.hotTarget && ov.hotTarget.kind === "bar" && ov.hotTarget.barId === modelData.id
                x: modelData.x; y: modelData.y; width: modelData.w; height: modelData.h
                radius: 6
                opacity: isHot ? 0.9 : 0.28
                color: isHot ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.06) : "transparent"
                border.width: 1
                border.color: isHot ? Theme.signal : Theme.hairline
                Text {
                    anchors.centerIn: parent
                    text: modelData.label; color: isHot ? Theme.signal : Theme.muted
                    font.family: Theme.font; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold; font.letterSpacing: 1
                }
            }
        }

        // 4 corner magnetic zones (TL/TR/BL/BR) with live morphed corner preview
        Repeater {
            model: ["tl", "tr", "bl", "br"]
            Item {
                id: cornerZone
                required property string modelData
                readonly property bool isR: modelData === "tr" || modelData === "br"
                readonly property bool isB: modelData === "bl" || modelData === "br"
                readonly property bool isHot: ov.hotTarget && ov.hotTarget.kind === "corner" && ov.hotTarget.id === modelData
                readonly property var curKeys: (ShellState.layout.corners || {})[modelData] || []
                readonly property var spec: CornerGeometry.cornerMorphSpec(modelData, curKeys.length + (isHot ? 1 : 0), {
                    radius: Number(ShellState.barValue("top", "cornerRadius")) || 0,
                    chamfer: Number(ShellState.barValue("top", "chamferSize")) || 0,
                    chamferAngle: Number(ShellState.barValue("top", "chamferAngle")) || 45,
                    flush: ShellState.bar("top").attach === "flush",
                    cornerStyle: (ShellState.layout.cornerStyles || {})[modelData] || null
                })
                x: isR ? ov.width - width - 6 : 6
                y: isB ? ov.height - height - 6 : 6
                width: isHot ? 84 : 68
                height: isHot ? 58 : 48
                opacity: isHot ? 1.0 : 0.45
                Shape {
                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath {
                        fillColor: cornerZone.isHot ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.14) : "transparent"
                        strokeColor: cornerZone.isHot ? Theme.signal : Theme.hairline
                        strokeWidth: 1
                        PathSvg { path: CornerGeometry.cornerPath(cornerZone.width, cornerZone.height, Object.assign({ inset: 1, armX: 38, armY: 32 }, cornerZone.spec)) }
                    }
                }
                Text {
                    anchors.centerIn: parent
                    text: modelData.toUpperCase()
                    color: cornerZone.isHot ? Theme.signal : Theme.muted
                    font.family: Theme.font; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold
                }
            }
        }

        // Active drop slot highlight & floating module ghost
        Rectangle {
            visible: ov.hotTarget && ov.hotTarget.kind !== "corner"
            x: visible ? ov.hotTarget.previewRect.x : 0
            y: visible ? ov.hotTarget.previewRect.y : 0
            width: visible ? ov.hotTarget.previewRect.w : 0
            height: visible ? ov.hotTarget.previewRect.h : 0
            radius: 6
            color: Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.10)
            border.width: 1; border.color: Theme.signal
        }
        Rectangle {
            visible: ov.draggingModule
            x: Ui.drag ? Math.max(8, Math.min(ov.width - width - 8, Ui.drag.x - width / 2)) : 0
            y: Ui.drag ? Math.max(8, Math.min(ov.height - height - 8, Ui.drag.y - height / 2)) : 0
            width: Math.max(ghostLbl.implicitWidth + 16, 84)
            height: 22; radius: 4
            color: Theme.surface
            border.width: 1; border.color: ov.hotTarget ? Theme.signal : Theme.hairline
            Text {
                id: ghostLbl
                anchors.centerIn: parent
                text: Ui.drag ? (":: " + ov.editor.labelOf(Ui.drag.key) + (ov.hotTarget ? " → " + ov.hotTarget.label + ov.offNote : "")) : ""
                color: ov.hotTarget ? Theme.text : Theme.muted; font.family: Theme.font; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold
            }
        }
    }

    // Center / quarter snap guide lines visible while dragging a notch
    Item {
        visible: Ui.notchDrag !== null
        anchors.fill: parent
        Repeater {
            model: [0.25, 0.5, 0.75]
            Rectangle {
                required property real modelData
                readonly property string e: Ui.notchDrag ? Ui.notchDrag.targetEdge : "top"
                readonly property bool vert: e === "left" || e === "right"
                readonly property bool near: Ui.notchDrag && Math.abs(Ui.notchDrag.pos - modelData) < 0.015
                x: vert ? (e === "left" ? 0 : ov.width - 72) : Math.round(ov.width * modelData)
                y: vert ? Math.round(ov.height * modelData) : (e === "top" ? 0 : ov.height - 72)
                width: vert ? 72 : (near ? 2 : 1)
                height: vert ? (near ? 2 : 1) : 72
                color: near ? Theme.signal : Theme.hairline
                opacity: near ? 0.95 : 0.45
            }
        }
    }

    // Cross-edge transfer preview outline while dragging a notch toward another side
    Rectangle {
        visible: Ui.notchDrag !== null && Ui.notchDrag.targetEdge !== Ui.notchDrag.barId
        readonly property string dst: Ui.notchDrag ? Ui.notchDrag.targetEdge : "top"
        readonly property real nw: Ui.notchDrag ? Math.min((dst === "left" || dst === "right") ? 340 : 600, Ui.notchDrag.width) : 180
        readonly property real nd: Ui.notchDrag ? Ui.notchDrag.depth : 14
        readonly property real tp: (Ui.notchDrag && Ui.notchDrag.transferPos !== undefined) ? Ui.notchDrag.transferPos : 0.5
        x: dst === "left" ? 36 : dst === "right" ? (ov.width - 36 - nd) : Math.round(ov.width * tp - nw / 2)
        y: dst === "top" ? 32 : dst === "bottom" ? (ov.height - 32 - nd) : Math.round(ov.height * tp - nw / 2)
        width: (dst === "left" || dst === "right") ? nd : nw
        height: (dst === "left" || dst === "right") ? nw : nd
        radius: 4; color: Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.16)
        border.width: 2; border.color: Theme.signal
    }

    component NotchDragArea: MouseArea {
        id: nda
        required property var ctrl
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        property bool moved: false
        property bool wasSelected: false
        property point pressPt
        property var pressItem: null
        onPressed: e => { moved = false; wasSelected = ctrl.sel; pressItem = ctrl.it; pressPt = nda.mapToItem(ov.contentItem, e.x, e.y) }
        onPositionChanged: e => {
            if (!pressed || !pressItem) return
            const cur = nda.mapToItem(ov.contentItem, e.x, e.y)
            if (!moved && Math.hypot(cur.x - pressPt.x, cur.y - pressPt.y) > 4) { moved = true; ov.beginHandle(pressItem, "body", pressPt) }
            if (moved) ov.moveHandle(cur, e.modifiers)
        }
        onReleased: {
            if (moved) ov.commitHandle()
            else {
                Ui.notchDrag = null; Ui.selected = null
                Ui.selectedNotch = wasSelected ? null : (pressItem ? { barId: pressItem.barId, index: pressItem.index, screen: ov.screen } : null)
            }
        }
        onCanceled: if (moved) ov.commitHandle(); else ov.cancelHandle()
    }

    // Interactive notch grips & 6-point direct resize handles (fixed delegate pools preserve mouse grabs)
    Item {
        anchors.fill: parent
        visible: !ov.draggingModule

        Repeater {
            model: 6
            Item {
                id: nCtrl
                required property int index
                readonly property var it: index < ov.notchItems.length ? ov.notchItems[index] : null
                readonly property bool sel: it !== null && Ui.selectedNotch !== null && Ui.selectedNotch.barId === it.barId && Ui.selectedNotch.index === it.index
                readonly property var nr: it ? it.rect : ({ x: 0, y: 0, w: 0, h: 0 })
                readonly property var gp: it ? PDrag.notchGripPoint(it) : ({ x: 0, y: 0 })
                readonly property bool bayEmpty: it !== null && !(it.notch && Array.isArray(it.notch.modules) && it.notch.modules.length > 0)
                readonly property var handleSpecs: it ? PDrag.notchResizeHandles(it) : []
                visible: it !== null

                Rectangle {
                    readonly property bool hot: nCtrl.sel || bayMa.containsMouse || gripMa.containsMouse
                    x: nCtrl.nr.x; y: nCtrl.nr.y; width: nCtrl.nr.w; height: nCtrl.nr.h
                    color: hot ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, nCtrl.sel ? 0.10 : 0.05) : "transparent"
                    NotchDragArea { id: bayMa; ctrl: nCtrl; enabled: nCtrl.bayEmpty }
                    // the notch's own outline, open on the bar side: a closed box drew the bar's edge straight through
                    // the modules seated in the notch
                    Shape {
                        anchors.fill: parent
                        preferredRendererType: Shape.CurveRenderer
                        Accessible.ignored: true
                        ShapePath {
                            strokeWidth: 1
                            strokeColor: nCtrl.sel ? Theme.signal : parent.parent.hot ? Theme.textSecondary : Qt.rgba(Theme.hairline.r, Theme.hairline.g, Theme.hairline.b, 0.5)
                            fillColor: "transparent"
                            PathPolyline { path: PDrag.notchOutline(nCtrl.it, nCtrl.nr.w, nCtrl.nr.h) }
                        }
                    }
                }
                Rectangle {
                    objectName: "notchGrip"
                    x: Math.round(nCtrl.gp.x - width / 2)
                    y: Math.round(nCtrl.gp.y - height / 2)
                    width: nCtrl.it && nCtrl.it.vert ? 14 : 62
                    height: nCtrl.it && nCtrl.it.vert ? 54 : 14
                    radius: 7
                    color: nCtrl.sel ? Theme.signal : gripMa.containsMouse ? Theme.elevated : Theme.surface
                    border.width: 1; border.color: nCtrl.sel ? Theme.signal : Theme.hairline
                    Accessible.role: Accessible.Button
                    Accessible.name: (nCtrl.it ? nCtrl.it.barId + " notch " + (nCtrl.it.index + 1) : "notch") + (nCtrl.sel ? ", selected" : "")
                    Text {
                        anchors.centerIn: parent
                        text: nCtrl.it && nCtrl.it.vert ? "✥" : "✥ MOVE"
                        color: nCtrl.sel ? Theme.base : Theme.text
                        font.family: Theme.font; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold
                    }
                    NotchDragArea { id: gripMa; ctrl: nCtrl; anchors.margins: -5 }
                }

                // 3 resize handles, live without selecting first: sides (drag out = wider, Shift = one side) and the far
                // edge (drag away from the bar = deeper). The whole side/edge takes the press; the pill shows where.
                Repeater {
                    model: 3
                    MouseArea {
                        id: hMa
                        required property int index
                        readonly property var hd: index < nCtrl.handleSpecs.length ? nCtrl.handleSpecs[index] : null
                        readonly property bool hot: containsMouse || pressed
                        visible: hd !== null
                        x: hd ? hd.hit.x : 0; y: hd ? hd.hit.y : 0
                        width: hd ? hd.hit.w : 0; height: hd ? hd.hit.h : 0
                        hoverEnabled: true
                        cursorShape: hd ? ov.cursorFor(PDrag.handleCursorKind(hd.h, Boolean(nCtrl.it && nCtrl.it.vert))) : Qt.ArrowCursor
                        Accessible.role: Accessible.Button
                        Accessible.name: hd ? (hd.h === "depth" ? qsTr("Drag to change notch depth") : qsTr("Drag to change notch width")) : ""
                        onPressed: e => { if (hd && nCtrl.it) ov.beginHandle(nCtrl.it, hd.h, hMa.mapToItem(ov.contentItem, e.x, e.y)) }
                        onPositionChanged: e => { if (pressed) ov.moveHandle(hMa.mapToItem(ov.contentItem, e.x, e.y), e.modifiers) }
                        onReleased: ov.commitHandle()
                        onCanceled: ov.cancelHandle()
                        Rectangle {
                            x: hMa.hd ? hMa.hd.pill.x - hMa.hd.hit.x : 0; y: hMa.hd ? hMa.hd.pill.y - hMa.hd.hit.y : 0
                            width: hMa.hd ? hMa.hd.pill.w : 0; height: hMa.hd ? hMa.hd.pill.h : 0
                            radius: Math.min(width, height) / 2
                            color: hMa.hot ? Theme.text : Theme.signal
                            border.width: 1; border.color: Theme.base
                            opacity: hMa.hot || nCtrl.sel ? 1 : 0.8
                            scale: hMa.hot ? 1.25 : 1
                            Behavior on scale { NumberAnimation { duration: Theme.animMs(90); easing.type: Easing.OutCubic } }
                        }
                    }
                }
            }
        }
    }

    Rectangle {
        id: notchHud
        objectName: "notchHud"
        visible: Ui.notchDrag !== null
        readonly property var d: Ui.notchDrag
        x: ov.notchItems.length > 0 ? Math.max(12, Math.min(ov.width - width - 12, ov.width / 2 - width / 2)) : 12
        y: d && d.targetEdge === "bottom" ? ov.height - 96 : 64
        width: hudLbl.implicitWidth + 16; height: 22; radius: 4
        color: Theme.base; border.width: 1; border.color: Theme.signal
        Text {
            id: hudLbl
            objectName: "notchHudLabel"
            anchors.centerIn: parent
            text: PDrag.formatNotchHud(notchHud.d)
            color: Theme.signal; font.family: Theme.font; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold
        }
    }
}
