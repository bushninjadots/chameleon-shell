pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.components
import "./PerimeterDrag.js" as PDrag
import "../bar/ModuleCatalog.js" as Catalog

// NotchToolbar — compact floating action bar anchored beside Ui.selectedNotch for curve, fillet, duplicate & delete.
PanelWindow {
    id: tb
    required property var editor
    readonly property var sel: Ui.selectedNotch
    readonly property var barCfg: sel ? ShellState.bar(sel.barId) : ({})
    readonly property var notch: (sel && Array.isArray(barCfg.notches)) ? barCfg.notches[sel.index] : null
    readonly property bool hiddenByTabs: Boolean(sel && ShellState.frameModeOf(sel.barId) === "tabs")
    readonly property bool isConcave: Boolean(notch && notch.curve === "concave")
    readonly property real curRadius: notch ? (Number(notch.radius) || 0) : 0
    readonly property string curBehavior: (notch && notch.behavior) ? notch.behavior : (barCfg.notchMotion && barCfg.notchMotion.behavior ? barCfg.notchMotion.behavior : "static")
    readonly property string curTrigger: (notch && notch.trigger) ? notch.trigger : (barCfg.notchMotion && barCfg.notchMotion.trigger ? barCfg.notchMotion.trigger : "hover+click")
    readonly property var curEvents: (notch && Array.isArray(notch.events)) ? notch.events : (barCfg.notchMotion && Array.isArray(barCfg.notchMotion.peekOnEvents) ? barCfg.notchMotion.peekOnEvents : [])
    readonly property var anchorRect: {
        if (!sel || !notch) return null
        const out = screen ? screen.name : ""
        const br = (Ui.barRects || {})[out + ":" + sel.barId] || Object.values(Ui.barRects || {}).find(r => r && r.barId === sel.barId)
        if (!br) return null
        return PDrag.notchScreenRect(br, notch, sel.barId === "left" || sel.barId === "right")
    }

    function patchNotch(patch) {
        if (!sel) return
        const L = ShellState.clone(ShellState.layout)
        const base = notch || {}
        // one shared notch shape (Catalog.newNotch); an older notch without a slope keeps slope == depth
        const merged = Object.assign({ curve: "" }, Catalog.newNotch, base, patch)
        if (base.slope === undefined && patch.slope === undefined) merged.slope = merged.depth
        const res = PDrag.applyNotchEdit(L, sel.barId, sel.index, merged, sel.barId)
        ShellState.layout = res.layout
        ShellState.scheduleSave("layout")
    }
    function toggleEvent(ev) {
        const list = (curEvents || []).slice()
        const idx = list.indexOf(ev)
        if (idx >= 0) list.splice(idx, 1)
        else list.push(ev)
        patchNotch({ events: list })
    }
    function duplicateNotch() {
        if (!sel || !notch) return
        const L = ShellState.clone(ShellState.layout)
        const b = L.bars[sel.barId]
        const copy = Object.assign({}, notch, { pos: Math.min(0.85, (Number(notch.pos) || 0.5) + 0.22) })
        b.notches = (b.notches || []).concat([copy])
        ShellState.layout = L
        ShellState.scheduleSave("layout")
        Ui.selectedNotch = Object.assign({}, sel, { index: b.notches.length - 1 })
    }
    function removeNotch() {
        if (!sel) return
        const L = PDrag.deleteNotchFromBar(ShellState.clone(ShellState.layout), sel.barId, sel.index)
        ShellState.layout = L
        ShellState.scheduleSave("layout")
        Ui.selectedNotch = null
    }

    visible: Ui.editMode && sel !== null && notch !== null && Ui.notchDrag === null
    screen: tb.editor.screenNow
    anchors { top: true; left: true }
    margins.left: {
        const sw = screen ? screen.width : 1920, r = anchorRect
        if (!sel || !r) return 16
        if (sel.barId === "left") return Math.min(sw - implicitWidth - 12, Math.round(r.x + r.w + 38))
        if (sel.barId === "right") return Math.max(12, Math.round(r.x - implicitWidth - 38))
        return Math.max(12, Math.min(sw - implicitWidth - 12, Math.round(r.x + r.w / 2 - implicitWidth / 2)))
    }
    margins.top: {
        const sh = screen ? screen.height : 1080, r = anchorRect
        if (!sel || !r) return 56
        if (sel.barId === "bottom") return Math.max(12, Math.round(r.y - implicitHeight - 38))
        if (sel.barId === "left" || sel.barId === "right") return Math.max(12, Math.min(sh - implicitHeight - 12, Math.round(r.y + r.h / 2 - implicitHeight / 2)))
        return Math.min(sh - implicitHeight - 16, Math.round(r.y + r.h + 38))
    }
    implicitWidth: Math.min(430, Math.max(352, row.implicitWidth + 16))
    implicitHeight: row.implicitHeight + 16
    exclusionMode: ExclusionMode.Ignore
    exclusiveZone: 0
    color: "transparent"
    WlrLayershell.namespace: "chameleon-notch-toolbar"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

    AdaptiveContainer {
        barId: "top"
        anchors.fill: parent
        panelOpacity: Math.max(0.92, Theme.glassFloor)
        fillMode: "glass"
        radius: 10
        chamfer: Math.min(inh("chamferSize", 0), 8)
        focus: tb.visible
        Keys.onEscapePressed: Ui.selectedNotch = null
        Rectangle { anchors { top: parent.top; left: parent.left; right: parent.right; leftMargin: 12; rightMargin: 12 } height: 1; color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.10); Accessible.ignored: true }   // glass sheen
        PointerInkLayer { anchors.fill: parent; z: 55; active: tb.visible }   // pointer ink wake (layout.pointerInk)
        ColumnLayout {
            id: row
            anchors.fill: parent; anchors.margins: 8; spacing: 5
            RowLayout {
                Layout.fillWidth: true; spacing: 6
                EditorLabel {
                    text: tb.sel ? ("NOTCH #" + (tb.sel.index + 1) + " · " + tb.sel.barId.toUpperCase()) : "NOTCH"
                    color: Theme.signal; font.pixelSize: Theme.sizeXs
                }
                EditorLabel {
                    text: tb.notch ? ("WIDTH " + Math.round(tb.notch.width || 0) + " · DEPTH " + Math.round(tb.notch.depth || 0) + " · SLOPE " + Math.round(tb.notch.slope ?? tb.notch.depth ?? 0)) : ""
                    color: Theme.textSecondary; font.pixelSize: Theme.sizeXs
                }
                Item { Layout.fillWidth: true }
                EditorChip { text: "✕"; Layout.fillWidth: false; implicitWidth: 22; onPicked: Ui.selectedNotch = null }
            }
            RowLayout {
                Layout.fillWidth: true; spacing: 4
                EditorChip { text: "ANGLED"; active: !tb.isConcave; onPicked: tb.patchNotch({ curve: "" }) }
                EditorChip { text: "CURVED"; active: tb.isConcave; onPicked: tb.patchNotch({ curve: "concave" }) }
                Repeater {
                    model: [{ label: "SHARP", val: 0 }, { label: "SOFT", val: 8 }, { label: "ROUND", val: 14 }]
                    EditorChip {
                        required property var modelData
                        text: modelData.label
                        active: Math.round(tb.curRadius) === modelData.val
                        onPicked: tb.patchNotch({ radius: modelData.val })
                    }
                }
                EditorChip { text: "CENTER"; onPicked: tb.patchNotch({ pos: 0.5 }) }
                EditorChip { text: "DUP"; onPicked: tb.duplicateNotch() }
                EditorChip { text: "DEL"; onPicked: tb.removeNotch() }
            }
            Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.14) }
            RowLayout {
                visible: tb.hiddenByTabs
                Layout.fillWidth: true; spacing: 6
                EditorLabel {
                    text: "[!] TABS FRAME HIDES NOTCH BAYS"
                    color: Theme.warning; font.pixelSize: Theme.sizeXs
                    Layout.fillWidth: true
                }
                EditorChip {
                    text: "FLOATING"
                    onPicked: if (tb.sel) ShellState.set("geometry", "bezel.frameModes." + tb.sel.barId, "floating")
                }
            }
            RowLayout {
                Layout.fillWidth: true; spacing: 4
                EditorLabel { text: "MODE"; color: Theme.textSecondary; font.pixelSize: Theme.sizeXs; Layout.preferredWidth: 50 }
                Repeater {
                    model: [{ id: "static", label: "ALWAYS" }, { id: "fold-in", label: "FOLD-IN" }, { id: "extend", label: "EXTEND" }, { id: "fold-away", label: "FOLD-AWAY" }]
                    EditorChip { required property var modelData; text: modelData.label; active: tb.curBehavior === modelData.id; onPicked: tb.patchNotch({ behavior: modelData.id }) }
                }
            }
            RowLayout {
                visible: tb.curBehavior !== "static"
                Layout.fillWidth: true; spacing: 4
                EditorLabel { text: "TRIGGER"; color: Theme.textSecondary; font.pixelSize: Theme.sizeXs; Layout.preferredWidth: 50 }
                Repeater {
                    model: [{ id: "hover", label: "HOVER" }, { id: "click", label: "CLICK" }, { id: "hover+click", label: "HOV+PIN" }, { id: "event", label: "EVENTS" }]
                    EditorChip { required property var modelData; text: modelData.label; active: tb.curTrigger === modelData.id; onPicked: tb.patchNotch({ trigger: modelData.id }) }
                }
            }
            RowLayout {
                visible: tb.curBehavior !== "static"
                Layout.fillWidth: true; spacing: 4
                EditorLabel { text: "SHOW ON"; color: Theme.textSecondary; font.pixelSize: Theme.sizeXs; Layout.preferredWidth: 50 }
                Repeater {
                    model: [
                        { id: "music", label: "MUSIC" },
                        { id: "volume", label: "VOL" },
                        { id: "notifications", label: "NOTIF" },
                        { id: "workspace", label: "WS" },
                        { id: "agents", label: "AGENTS" }
                    ]
                    EditorChip { required property var modelData; text: modelData.label; active: tb.curEvents.indexOf(modelData.id) >= 0; onPicked: tb.toggleEvent(modelData.id) }
                }
            }
        }
    }
}
