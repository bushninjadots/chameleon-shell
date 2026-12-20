pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import qs.components
import qs.modules.editor
import "bar/ModuleCatalog.js" as Catalog
import "editor/PerimeterDrag.js" as PDrag

// LiveBarEditor — edit mode:
//   • full-perimeter drag & drop across top/bottom/left/right bars, notch bays & 4 corners (EditPerimeterOverlay)
//   • direct click/drag/resize notches + floating NotchToolbar
//   • bottom dock: edge attach + SPLIT ALL / MERGE ALL + + NOTCH + SYS.CFG + ADD MODULE + DONE
//   • tabbed per-module inspector under the selected module:
//     always-visible SPLIT / ATTACH (INHERIT | FLOAT | FLUSH | NOTCH) + 1-click quick templates,
//     plus SURFACE / SHAPE / COLORS sub-tabs, section move, STASH, and ↺ reset.
Scope {
    id: root
    readonly property string barId: Ui.selected && Ui.selected.barId && Ui.selected.barId !== "corner" ? Ui.selected.barId
        : (Ui.selectedNotch && Ui.selectedNotch.barId ? Ui.selectedNotch.barId : "top")
    readonly property var screenNow: {
        if (Ui.selected && Ui.selected.screen) return Ui.selected.screen
        if (Ui.selectedNotch && Ui.selectedNotch.screen) return Ui.selectedNotch.screen
        if (Ui.selectedCorner && Ui.selectedCorner.screen) return Ui.selectedCorner.screen
        const m = Hyprland.focusedMonitor
        return Quickshell.screens.find(s => m && s.name === m.name) || Quickshell.screens[0]
    }
    readonly property var allKeys: Catalog.keys()
    readonly property var bar: ShellState.bar(root.barId)        // the dock acts on the selected module's bar
    readonly property var unused: allKeys.filter(k => !Catalog.locateAnywhere(ShellState.layout, k))

    Connections {
        target: Ui
        function onDragFinished(info) {
            if (!info || !info.key) return
            const scr = info.screen || root.screenNow
            const sw = scr ? scr.width : 1920, sh = scr ? scr.height : 1080
            const out = scr ? scr.name : ""
            const tgt = PDrag.hitTarget(info.x, info.y, sw, sh, Ui.barRects, out)
            if (!tgt) { Ui.selected = null; return }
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

    function labelOf(k) {
        if (k !== "expander" && ShellState.isExpanderKey(k)) return "EXPANDER #" + k.split("_")[1]
        return Catalog.label(k || "")
    }
    function addModule(k) {
        if (Catalog.locateAnywhere(ShellState.layout, k)) return
        const sec = (root.barId === "left" || root.barId === "right") ? "bottom" : "right"
        ShellState.set("layout", "bars." + root.barId + "." + sec, [k].concat(bar[sec] || []))
        Ui.addOpen = false
    }
    function addExpander() {
        const sec = (root.barId === "left" || root.barId === "right") ? "bottom" : "right"
        ShellState.addExpander(root.barId, sec)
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

    // ── dock ───────────────────────────────────────────────────────────────────────────────────────
    LazyLoader {
        active: Ui.editMode
        PanelWindow {
            visible: Ui.editMode
            screen: root.screenNow
            anchors.bottom: true
            margins.bottom: ShellState.bottomBarReservedHeight + 16
            implicitWidth: 560
            implicitHeight: dock.implicitHeight + 16
            exclusiveZone: 0
            color: "transparent"
            WlrLayershell.namespace: "chameleon-edit"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

            AdaptiveContainer {
                barId: "top"
                anchors.fill: parent
                panelOpacity: inh("opacity", 0.84)
                fillMode: inh("fill", "glass") === "none" ? "glass" : inh("fill", "glass")
                shapeOverride: "inherit"
                radius: 10
                chamfer: Math.min(inh("chamferSize", 0), 8)
                focus: true
                Keys.onEscapePressed: {
                    if (Ui.drag) Ui.clearDrag()
                    else if (Ui.notchDrag) Ui.notchDrag = null
                    else if (Ui.addOpen) Ui.addOpen = false
                    else if (Ui.selectedNotch) Ui.selectedNotch = null
                    else if (Ui.selectedCorner) Ui.selectedCorner = null
                    else if (Ui.selected) Ui.selected = null
                    else Ui.editMode = false
                }
                Rectangle { anchors { top: parent.top; left: parent.left; right: parent.right; leftMargin: 12; rightMargin: 12 } height: 1; color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.10); Accessible.ignored: true }   // glass sheen
                // global layout.inkBackdrop silk, loaded by URL so no module import can turn circular
                Loader {
                    anchors.fill: parent; z: -1
                    readonly property bool want: Ui.editMode
                    onWantChanged: want ? setSource(Qt.resolvedUrl("bento/BentoInkBackdrop.qml"), { shown: false }) : setSource("")
                    Component.onCompleted: if (want) setSource(Qt.resolvedUrl("bento/BentoInkBackdrop.qml"), { shown: false })
                    onLoaded: {
                        item.showAmbientOrb = false; item.silkOpacity = 0.14; item.useExternalPointer = true
                        item.shown = Qt.binding(() => Ui.editMode)
                        item.extMousePos = Qt.binding(() => dockInk.pointerPos)
                        item.extMouseStrength = Qt.binding(() => dockInk.pointerStrength)
                    }
                }
                PointerInkLayer { id: dockInk; anchors.fill: parent; z: 55; active: Ui.editMode }   // pointer ink wake (layout.pointerInk)
                ColumnLayout {
                    id: dock
                    anchors.fill: parent; anchors.margins: 8; spacing: 6
                    Flow {
                        visible: Ui.addOpen
                        Layout.fillWidth: true; spacing: 4
                        EditorChip {
                            text: "+ EXPANDER"
                            Layout.fillWidth: false; implicitWidth: 88
                            onPicked: root.addExpander()
                        }
                        Repeater {
                            model: root.unused
                            EditorChip {
                                required property string modelData
                                text: "+ " + root.labelOf(modelData)
                                width: text.length * 7 + 12; height: implicitHeight
                                onPicked: root.addModule(modelData)
                            }
                        }
                        EditorLabel { visible: root.unused.length === 0; text: "ALL STANDARD MODULES PLACED"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
                    }
                    RowLayout {
                        Layout.fillWidth: true; Layout.preferredHeight: 22; spacing: 4
                        EditorLabel { text: "BAR EDGE"; color: Theme.textSecondary; font.pixelSize: Theme.sizeXs; Layout.rightMargin: 2 }
                        Repeater {
                            model: [ { v: "floating", t: "FLOATING" }, { v: "flush", t: "FLUSH EDGE" }, { v: "center-flush", t: "CENTER NOTCH" } ]
                            EditorChip {
                                required property var modelData
                                readonly property string curAttach: root.bar.attach || (root.bar.shape === "full" ? "flush" : "floating")
                                text: modelData.t
                                active: curAttach === modelData.v
                                onPicked: ShellState.set("layout", "bars." + root.barId + ".attach", modelData.v)
                            }
                        }
                    }
                    RowLayout {
                        Layout.fillWidth: true; Layout.preferredHeight: 22; spacing: 4
                        EditorLabel { text: "LAYOUT"; color: Theme.textSecondary; font.pixelSize: Theme.sizeXs }
                        EditorChip { text: "SPLIT ALL"; onPicked: ShellState.splitAllModules(root.barId, true) }
                        EditorChip { text: "MERGE ALL"; onPicked: ShellState.splitAllModules(root.barId, false) }
                        EditorChip { text: "+ NOTCH"; onPicked: root.addNotch() }
                        EditorChip { text: "PRISM"; active: Ui.prismEditOpen; visible: root.barId === "top"; onPicked: { Ui.selected = null; Ui.selectedCorner = null; Ui.prismEditOpen = !Ui.prismEditOpen } }
                        Item { Layout.fillWidth: true }
                        EditorChip { text: "SYS.CFG"; active: Ui.settingsOpen; onPicked: { Ui.settingsTab = "modules"; Ui.settingsOpen = !Ui.settingsOpen } }
                    }
                    Rectangle { Layout.fillWidth: true; height: 1; color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.14) }
                    RowLayout {
                        Layout.fillWidth: true; Layout.preferredHeight: 22; spacing: 8
                        EditorLabel { text: "EDIT MODE"; color: Theme.text; font.pixelSize: Theme.sizeMd }
                        Item { Layout.fillWidth: true }
                        EditorChip {
                            text: (Ui.addOpen ? "− " : "+ ") + "ADD MODULE"
                            active: Ui.addOpen; Layout.fillWidth: false; implicitWidth: 106
                            onPicked: Ui.addOpen = !Ui.addOpen
                        }
                        EditorLabel { text: "DRAG MODULES · NOTCH: PULL A SIDE = WIDER, BOTTOM = DEEPER, ✥ = MOVE"; color: Theme.textSecondary; font.pixelSize: Theme.sizeXs; Layout.fillWidth: true; elide: Text.ElideRight }
                        EditorChip { text: "DONE"; Layout.fillWidth: false; implicitWidth: 56; onPicked: Ui.editMode = false }
                    }
                }
            }
        }
    }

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
