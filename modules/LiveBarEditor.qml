pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.services
import qs.modules.editor
import "bar/ModuleCatalog.js" as Catalog
import "editor/PerimeterDrag.js" as PDrag

// LiveBarEditor — bar edit mode: what the pieces share and every layout edit they make.
//   • EditPerimeterOverlay: drop zones on all four edges, notch bays and corners; notch grips and handles
//   • EditDock: which bar, undo / redo, edge, islands, the add tray (ModuleTray), and the place to drop a module to remove it
//   • ModuleInspector, NotchToolbar, CornerToolbar, PrismEditPanel: the options of whatever is selected
// Keys (handleKey, from whichever piece holds the keyboard): arrows reorder the selected module, Delete takes it off the
// bar, Ctrl+Z / Ctrl+Shift+Z undo and redo (services/EditHistory.qml), Escape backs out one step at a time.
Scope {
    id: root
    readonly property string barId: Ui.selected && Ui.selected.barId && Ui.selected.barId !== "corner" ? Ui.selected.barId
        : (Ui.selectedNotch && Ui.selectedNotch.barId ? Ui.selectedNotch.barId : liveBars.indexOf(pickedBar) >= 0 ? pickedBar : "top")
    property string pickedBar: "top"     // the dock's bar while nothing is selected
    readonly property var liveBars: Catalog.barIds.filter(id => id === "top" || Object.keys(Ui.barRects || {}).some(k => k.endsWith(":" + id)))   // bars really on screen
    property var dockSize: ({ w: 0, h: 0, bottom: 0 })   // EditDock reports its size; it sits bottom centre
    property var dockAtDrag: null        // the same, as last seen during a drag: the dock changes display as the drag ends, before the drop is handled
    property string addTo: ""            // the add tray's section; "" = the far end
    readonly property string addSection: Catalog.sectionsFor(barId).indexOf(addTo) >= 0 ? addTo : Catalog.sectionsFor(barId)[2]
    // which piece takes the keyboard, so keys work without clicking it first; none while another surface needs it
    readonly property string keyOwner: !Ui.editMode || Ui.settingsOpen || Ui.exclusiveOverlays.some(k => Ui[k]) ? ""
        : Ui.selected ? "module" : Ui.selectedNotch ? "notch" : Ui.selectedCorner ? "corner" : Ui.prismEditOpen ? "prism" : "dock"
    onKeyOwnerChanged: if (keyOwner && keyOwner !== "dock") Ui.addOpen = false
    readonly property var screenNow: {
        if (Ui.drag && Ui.drag.screen) return Ui.drag.screen     // the drop zones and the dock stay with the drag
        if (Ui.selected && Ui.selected.screen) return Ui.selected.screen
        if (Ui.selectedNotch && Ui.selectedNotch.screen) return Ui.selectedNotch.screen
        if (Ui.selectedCorner && Ui.selectedCorner.screen) return Ui.selectedCorner.screen
        const m = Hyprland.focusedMonitor
        return Quickshell.screens.find(s => m && s.name === m.name) || Quickshell.screens[0]
    }
    readonly property var bar: ShellState.bar(root.barId)        // the dock acts on the selected module's bar

    Connections {
        target: Ui
        function onDragFinished(info) {
            if (!info || !info.key) return
            if (root.overDock(info)) { if (info.fromBar) root.stash(info); return }
            const scr = info.screen || root.screenNow
            const sw = scr ? scr.width : 1920, sh = scr ? scr.height : 1080
            const out = scr ? scr.name : ""
            const tgt = PDrag.hitTarget(info.x, info.y, sw, sh, Ui.barRects, out)
            if (!tgt) return   // let go over the desktop: nothing moves
            let insertIdx = -1
            if (tgt.kind === "bar") {
                const br = (Ui.barRects || {})[out + ":" + tgt.barId]
                const slots = (br && br.slots && br.slots[tgt.section]) ? br.slots[tgt.section] : []
                const vert = tgt.barId === "left" || tgt.barId === "right"
                insertIdx = PDrag.computeInsertIndex(slots, info.key, vert ? info.y : info.x)
            }
            const L = Catalog.moveModuleAnywhere(ShellState.clone(ShellState.layout), info.key, tgt, insertIdx)
            ShellState.layout = L
            ShellState.scheduleSave("layout")
            Ui.selected = null
        }
    }

    Connections {
        target: Ui
        function onDragChanged() { if (Ui.drag) root.dockAtDrag = root.dockSize }
        function onEditModeChanged() { if (Ui.editMode) WidgetLayoutService.editMode = false; root.addTo = "" }   // one editor at a time
    }
    Connections {
        target: EditHistory
        function onStepped() {   // an undo can move or drop what is selected
            const s = Ui.selected, at = s ? Catalog.locateAnywhere(ShellState.layout, s.key) : null
            if (s && !(at && (at.corner ? at.corner === s.section : at.barId === s.barId && (at.section === s.section || s.section === "notch" + at.bay)))) Ui.selected = null
            const n = Ui.selectedNotch
            if (n && !((ShellState.bar(n.barId).notches || [])[n.index])) Ui.selectedNotch = null
        }
    }

    function barName(id) { return ({ top: qsTr("TOP BAR"), bottom: qsTr("BOTTOM BAR"), left: qsTr("LEFT BAR"), right: qsTr("RIGHT BAR") })[id] || "" }
    function placeName(sec) { return ({ left: qsTr("LEFT"), center: qsTr("CENTER"), right: qsTr("RIGHT"), top: qsTr("TOP"), bottom: qsTr("BOTTOM") })[sec] || "" }
    function dockRectOn(scr, size) {
        const sw = scr ? scr.width : 1920, sh = scr ? scr.height : 1080, d = size || dockSize
        return Qt.rect(Math.round((sw - d.w) / 2), sh - d.bottom - d.h, d.w, d.h)
    }
    function overDock(d) {
        if (!d) return false
        const scr = d.screen || screenNow, r = dockRectOn(scr, Ui.drag ? dockSize : dockAtDrag)
        return d.x >= r.x && d.x <= r.x + r.width && d.y >= r.y && d.y <= Math.min(r.y + r.height, (scr ? scr.height : 1080) - 44)
    }
    function handleKey(e) {
        if (EditHistory.handleKey(e)) return
        const s = Ui.selected
        if (e.key === Qt.Key_Escape) {
            if (Ui.drag) Ui.clearDrag()
            else if (Ui.notchDrag) Ui.notchDrag = null
            else if (Ui.addOpen) Ui.addOpen = false
            else if (Ui.selectedNotch) Ui.selectedNotch = null
            else if (Ui.selectedCorner) Ui.selectedCorner = null
            else if (s) Ui.selected = null
            else if (Ui.prismEditOpen) Ui.prismEditOpen = false
            else Ui.editMode = false
        }
        else if (s && (e.key === Qt.Key_Delete || e.key === Qt.Key_Backspace)) stash(s)
        else if (s && (e.key === Qt.Key_Left || e.key === Qt.Key_Up)) step(s, -1)
        else if (s && (e.key === Qt.Key_Right || e.key === Qt.Key_Down)) step(s, 1)
        else return
        e.accepted = true
    }
    function step(sel, dir) {
        const r = Catalog.stepModule(ShellState.clone(ShellState.layout), sel.barId, sel.section, sel.key, dir)
        if (!r) return
        ShellState.layout = r.layout
        ShellState.scheduleSave("layout")
        Ui.selected = Object.assign({}, sel, { section: r.section, moduleKey: Catalog.keyOf(sel.barId, r.section, sel.key) })
    }
    function labelOf(k) {
        if (k !== "expander" && ShellState.isExpanderKey(k)) return "EXPANDER #" + k.split("_")[1]
        return Catalog.label(k || "")
    }
    function addModule(k) {
        if (Catalog.isShown(ShellState.layout, k)) return
        const sec = root.addSection, list = bar[sec] || [], far = sec === "right" || sec === "bottom"
        ShellState.layout = Catalog.moveModuleAnywhere(ShellState.clone(ShellState.layout), k, { kind: "bar", barId: root.barId, section: sec }, far ? 0 : list.length)   // the side nearest the middle
        ShellState.scheduleSave("layout")
    }
    function addExpander() {
        ShellState.addExpander(root.barId, root.addSection)
        Ui.addOpen = false
    }
    function addNotch() {
        const res = PDrag.addNotchToBar(ShellState.clone(ShellState.layout), root.barId)
        ShellState.layout = res.layout
        ShellState.scheduleSave("layout")
        Ui.selected = null
        Ui.selectedNotch = { barId: res.barId, index: res.index, screen: root.screenNow }
    }
    function stash(sel) {
        ShellState.layout = Catalog.moveModuleAnywhere(ShellState.clone(ShellState.layout), sel.key, null)
        ShellState.scheduleSave("layout")
        Ui.selected = null
    }
    function moveToSection(sel, toSec) {
        if (!sel || sel.section === toSec) return
        const isCorner = toSec.indexOf("corner.") === 0
        const bid = sel.barId || root.barId
        // a side bar has top/center/bottom; never let moveModuleAnywhere silently fall back and leave a stale key
        if (!isCorner && Catalog.sectionsFor(bid).indexOf(toSec) < 0) return
        const target = isCorner ? { kind: "corner", id: toSec.slice(7) } : { kind: "bar", barId: bid, section: toSec }
        ShellState.layout = Catalog.moveModuleAnywhere(ShellState.clone(ShellState.layout), sel.key, target)
        ShellState.scheduleSave("layout")
        const mk = target.kind === "corner" ? Catalog.keyOf("", target.id, sel.key) : Catalog.keyOf(bid, toSec, sel.key)
        Ui.selected = Object.assign({}, sel, { section: target.kind === "corner" ? target.id : toSec, moduleKey: mk })
    }

    LazyLoader { active: Ui.editMode; EditDock { editor: root } }

    // ── full-perimeter drag overlay, notch editor & per-module inspector ───────────────────────────
    readonly property alias overlay: perimeterOverlay
    readonly property alias toolbar: notchToolbar
    readonly property alias cornerToolbar: cornerStyleToolbar
    readonly property alias inspector: moduleInspector
    EditPerimeterOverlay { id: perimeterOverlay; editor: root }
    NotchToolbar { id: notchToolbar; editor: root }
    CornerToolbar { id: cornerStyleToolbar; editor: root }
    ModuleInspector { id: moduleInspector; editor: root }
    PrismEditPanel { editor: root }
}
