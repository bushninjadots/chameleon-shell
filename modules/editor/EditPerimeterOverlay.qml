pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.components
import "../../components/CornerGeometry.js" as CornerGeometry
import "./PerimeterDrag.js" as PDrag

// EditPerimeterOverlay — full-screen perimeter drop zones, morphed corner/edge previews,
// and direct-manipulation notch select/drag/resize handles while Ui.editMode is active.
PanelWindow {
    id: ov
    required property var editor
    readonly property string outputName: screen ? screen.name : ""
    readonly property bool draggingModule: Ui.drag !== null
    readonly property var hotTarget: draggingModule ? PDrag.hitTarget(Ui.drag.x, Ui.drag.y, width, height, Ui.barRects, outputName) : null

    readonly property var notchItems: {
        const out = [], rects = Ui.barRects || {}
        const drag = Ui.notchDrag
        for (const k in rects) {
            if (!Object.prototype.hasOwnProperty.call(rects, k)) continue
            const br = rects[k]
            if (!br || (ov.outputName && k.indexOf(ov.outputName + ":") !== 0 && k.indexOf(":") >= 0)) continue
            const vert = br.edge === "left" || br.edge === "right"
            const ns = br.notches || []
            for (let i = 0; i < ns.length; i++) {
                let n = ns[i]
                if (drag && drag.barId === br.barId && drag.index === i && drag.targetEdge === br.barId) n = drag
                const nr = PDrag.notchScreenRect(br, n, vert)
                if (nr) out.push({ barId: br.barId, edge: br.edge, index: i, barLen: vert ? br.h : br.w, vert: vert, notch: n, rect: nr })
            }
        }
        return out
    }

    function notchGripPoint(it) {
        const r = it.rect
        if (it.edge === "top") return { x: r.x + r.w / 2, y: r.y + r.h + 1 }
        if (it.edge === "bottom") return { x: r.x + r.w / 2, y: r.y - 1 }
        if (it.edge === "left") return { x: r.x + r.w + 1, y: r.y + r.h / 2 }
        return { x: r.x - 1, y: r.y + r.h / 2 }
    }

    visible: Ui.editMode
    screen: ov.editor.screenNow
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    exclusiveZone: 0
    color: "transparent"
    WlrLayershell.namespace: "chameleon-perimeter-edit"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: ov.draggingModule ? emptyMask : handlesMask

    readonly property var maskRects: PDrag.buildEditMaskRects(ov.notchItems, Ui.selectedNotch, ov.notchGripPoint)
    function mRect(isHandle, idx) {
        const arr = isHandle ? maskRects.hnds : maskRects.grips
        return idx < arr.length ? arr[idx] : ({ x: 0, y: 0, w: 0, h: 0 })
    }

    Region { id: emptyMask }
    Region {
        id: handlesMask
        Region { readonly property var r: ov.mRect(false, 0); x: r.x; y: r.y; width: r.w; height: r.h }
        Region { readonly property var r: ov.mRect(false, 1); x: r.x; y: r.y; width: r.w; height: r.h }
        Region { readonly property var r: ov.mRect(false, 2); x: r.x; y: r.y; width: r.w; height: r.h }
        Region { readonly property var r: ov.mRect(false, 3); x: r.x; y: r.y; width: r.w; height: r.h }
        Region { readonly property var r: ov.mRect(true, 0); x: r.x; y: r.y; width: r.w; height: r.h }
        Region { readonly property var r: ov.mRect(true, 1); x: r.x; y: r.y; width: r.w; height: r.h }
        Region { readonly property var r: ov.mRect(true, 2); x: r.x; y: r.y; width: r.w; height: r.h }
        Region { readonly property var r: ov.mRect(true, 3); x: r.x; y: r.y; width: r.w; height: r.h }
        Region { readonly property var r: ov.mRect(true, 4); x: r.x; y: r.y; width: r.w; height: r.h }
        Region { readonly property var r: ov.mRect(true, 5); x: r.x; y: r.y; width: r.w; height: r.h }
    }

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
                color: isHot ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.08) : "transparent"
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
                    flush: ShellState.bar("top").attach === "flush"
                })
                x: isR ? ov.width - width - 6 : 6
                y: isB ? ov.height - height - 6 : 6
                width: isHot ? 84 : 68
                height: isHot ? 58 : 48
                Shape {
                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath {
                        fillColor: cornerZone.isHot ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.22) : Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.35)
                        strokeColor: cornerZone.isHot ? Theme.signal : Theme.hairline
                        strokeWidth: cornerZone.isHot ? 1.5 : 1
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
            color: Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.16)
            border.width: 1.5; border.color: Theme.signal
        }
        Rectangle {
            id: ghostBox
            visible: ov.draggingModule
            x: Ui.drag ? Math.max(8, Math.min(ov.width - width - 8, Ui.drag.x - width / 2)) : 0
            y: Ui.drag ? Math.max(8, Math.min(ov.height - height - 8, Ui.drag.y - height / 2)) : 0
            width: Math.max(ghostLbl.implicitWidth + 16, 84)
            height: 24; radius: 4
            color: Theme.signal
            Text {
                id: ghostLbl
                anchors.centerIn: parent
                text: Ui.drag ? (":: " + ov.editor.labelOf(Ui.drag.key) + (ov.hotTarget ? " → " + ov.hotTarget.label : "")) : ""
                color: Theme.base; font.family: Theme.font; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold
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
        readonly property real nw: Ui.notchDrag ? Ui.notchDrag.width : 180
        readonly property real nd: Ui.notchDrag ? Ui.notchDrag.depth : 14
        x: dst === "left" ? 36 : dst === "right" ? (ov.width - 36 - nd) : Math.round((ov.width - nw) / 2)
        y: dst === "top" ? 32 : dst === "bottom" ? (ov.height - 32 - nd) : Math.round((ov.height - nw) / 2)
        width: (dst === "left" || dst === "right") ? nd : nw
        height: (dst === "left" || dst === "right") ? nw : nd
        radius: 4; color: Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.16)
        border.width: 2; border.color: Theme.signal
    }

    // Interactive notch grips & 6-point direct resize handles
    Item {
        id: notchLayer
        anchors.fill: parent
        visible: !ov.draggingModule

        Repeater {
            model: ov.notchItems
            Item {
                id: nCtrl
                required property var modelData
                readonly property bool sel: Ui.selectedNotch !== null && Ui.selectedNotch.barId === modelData.barId && Ui.selectedNotch.index === modelData.index
                readonly property var nr: modelData.rect
                readonly property point gp: ov.notchGripPoint(modelData)

                function beginHandle(handleName, e) {
                    Ui.selected = null
                    Ui.selectedNotch = { barId: modelData.barId, index: modelData.index, screen: ov.screen }
                    const n = modelData.notch
                    Ui.notchDrag = {
                        barId: modelData.barId, index: modelData.index, targetEdge: modelData.barId,
                        handle: handleName, startPt: mapToItem(ov.contentItem, e.x, e.y),
                        base: Object.assign({}, n),
                        pos: Number(n.pos) || 0.5, width: Number(n.width) || 260, depth: Number(n.depth) || 16,
                        slope: Number(n.slope !== undefined ? n.slope : n.depth) || 12,
                        radius: Number(n.radius) || 0, curve: n.curve || "", snapped: false
                    }
                }
                function moveHandle(e) {
                    const d = Ui.notchDrag
                    if (!d) return
                    const p = mapToItem(ov.contentItem, e.x, e.y)
                    const next = PDrag.notchHandleUpdate(d.base, d.handle, p.x - d.startPt.x, p.y - d.startPt.y, modelData.barLen, modelData.edge, Boolean(e.modifiers & Qt.ShiftModifier))
                    const dst = d.handle === "body" ? PDrag.detectNotchTransferEdge(p.x, p.y, ov.width, ov.height, modelData.edge) : modelData.barId
                    Ui.notchDrag = Object.assign({}, d, next, { targetEdge: dst })
                }
                function commitHandle() {
                    const d = Ui.notchDrag
                    if (!d) return
                    const L = ShellState.clone(ShellState.layout)
                    const res = PDrag.applyNotchEdit(L, d.barId, d.index, d, d.targetEdge)
                    Ui.notchDrag = null
                    ShellState.layout = res.layout
                    ShellState.scheduleSave("layout")
                    Ui.selectedNotch = { barId: res.barId, index: res.index, screen: ov.screen,
                                         x: nr.x, y: nr.y, w: nr.w, h: nr.h }
                }

                // Dashed bay outline + drag/select grip pill on outer protruding edge
                Rectangle {
                    visible: nCtrl.sel || gripMa.containsMouse
                    x: nCtrl.nr.x; y: nCtrl.nr.y; width: nCtrl.nr.w; height: nCtrl.nr.h
                    color: Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, nCtrl.sel ? 0.10 : 0.04)
                    border.width: 1; border.color: nCtrl.sel ? Theme.signal : Theme.textSecondary
                }
                Rectangle {
                    id: gripPill
                    x: Math.round(nCtrl.gp.x - width / 2)
                    y: Math.round(nCtrl.gp.y - height / 2)
                    width: nCtrl.modelData.vert ? 14 : 62
                    height: nCtrl.modelData.vert ? 54 : 14
                    radius: 7
                    color: nCtrl.sel ? Theme.signal : gripMa.containsMouse ? Theme.elevated : Theme.surface
                    border.width: 1; border.color: nCtrl.sel ? Theme.signal : Theme.hairline
                    Text {
                        anchors.centerIn: parent
                        text: nCtrl.modelData.vert ? "◈" : "◈ NOTCH"
                        color: nCtrl.sel ? Theme.base : Theme.text
                        font.family: Theme.font; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold
                    }
                    MouseArea {
                        id: gripMa
                        anchors.fill: parent; anchors.margins: -3; hoverEnabled: true
                        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                        property bool moved: false
                        property point sx
                        onPressed: e => { moved = false; sx = Qt.point(e.x, e.y); nCtrl.beginHandle("body", e) }
                        onPositionChanged: e => {
                            if (!pressed) return
                            if (!moved && Math.hypot(e.x - sx.x, e.y - sx.y) > 4) moved = true
                            if (moved) nCtrl.moveHandle(e)
                        }
                        onReleased: {
                            if (moved) nCtrl.commitHandle()
                            else {
                                Ui.notchDrag = null
                                Ui.selected = null
                                Ui.selectedNotch = nCtrl.sel ? null : {
                                    barId: nCtrl.modelData.barId, index: nCtrl.modelData.index, screen: ov.screen,
                                    x: nCtrl.nr.x, y: nCtrl.nr.y, w: nCtrl.nr.w, h: nCtrl.nr.h
                                }
                            }
                        }
                    }
                }

                // 6 direct-manipulation resize handles (active when notch selected)
                Repeater {
                    model: nCtrl.sel ? PDrag.notchResizeHandles(nCtrl.modelData, nCtrl.gp) : []
                    Rectangle {
                        required property var modelData
                        x: Math.round(modelData.hx - 5); y: Math.round(modelData.hy - 5)
                        width: 10; height: 10
                        radius: modelData.diamond ? 1 : 2
                        rotation: modelData.diamond ? 45 : 0
                        color: hMa.containsMouse || hMa.pressed ? Theme.text : Theme.signal
                        border.width: 1; border.color: Theme.base
                        MouseArea {
                            id: hMa
                            anchors.fill: parent; anchors.margins: -4; hoverEnabled: true
                            cursorShape: Qt.SizeAllCursor
                            onPressed: e => nCtrl.beginHandle(modelData.h, e)
                            onPositionChanged: e => { if (pressed) nCtrl.moveHandle(e) }
                            onReleased: nCtrl.commitHandle()
                        }
                    }
                }
            }
        }
    }

    // Live dimension HUD badge while dragging/resizing a notch
    Rectangle {
        visible: Ui.notchDrag !== null
        readonly property var d: Ui.notchDrag
        x: ov.notchItems.length > 0 ? Math.max(12, Math.min(ov.width - width - 12, ov.width / 2 - width / 2)) : 12
        y: d && d.targetEdge === "bottom" ? ov.height - 96 : 64
        width: hudLbl.implicitWidth + 16; height: 22; radius: 4
        color: Theme.base; border.width: 1; border.color: Theme.signal
        Text {
            id: hudLbl
            anchors.centerIn: parent
            text: ov.notchDrag ? (ov.notchDrag.targetEdge !== ov.notchDrag.barId
                ? "MOVE NOTCH → " + ov.notchDrag.targetEdge.toUpperCase()
                : ("W " + ov.notchDrag.width + " · D " + ov.notchDrag.depth + " · S " + ov.notchDrag.slope + " · " + Math.round((ov.notchDrag.pos || 0.5) * 100) + "%" + (ov.notchDrag.snapped ? " [SNAP]" : ""))) : ""
            color: Theme.signal; font.family: Theme.font; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold
        }
    }
}
