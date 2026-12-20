pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.components
import "./PerimeterDrag.js" as PDrag
import "../bar/ModuleCatalog.js" as Catalog
import "./NotchSize.js" as NS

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
    readonly property bool vert: Boolean(sel && (sel.barId === "left" || sel.barId === "right"))
    readonly property var barRect: {
        if (!sel) return null
        const out = screen ? screen.name : ""
        return (Ui.barRects || {})[out + ":" + sel.barId] || Object.values(Ui.barRects || {}).find(r => r && r.barId === sel.barId) || null
    }
    readonly property var anchorRect: (barRect && notch) ? PDrag.notchScreenRect(barRect, notch, vert) : null
    readonly property real barLen: barRect ? (vert ? barRect.h : barRect.w) : (screen ? (vert ? screen.height : screen.width) : 1920)
    readonly property real safeMargin: NS.safeMargin(ShellState.bezelWidth, ShellState.bezelInnerChamfer, ShellState.bezelInnerRadius)
    readonly property var size: NS.read(notch, barLen)
    function sizeStep(field, delta) { if (notch) patchNotch(NS.step(notch, field, delta, barLen, safeMargin)) }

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
        // the copy docks no modules: one module key can live in one place only
        const p = Number(notch.pos), frac = p > 1 ? p / barLen : (Number.isFinite(p) ? p : 0.5)
        const copy = Object.assign({}, notch, { pos: frac > 0.6 ? Math.max(0.15, frac - 0.25) : Math.min(0.85, frac + 0.25), modules: [] })
        b.notches = (b.notches || []).concat([copy])
        ShellState.layout = L
        ShellState.scheduleSave("layout")
        Ui.selectedNotch = Object.assign({}, sel, { index: b.notches.length - 1 })
    }
    function removeNotch() {   // PDrag.deleteNotchFromBar also moves the bays' per-module overrides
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
        if (sel.barId === "left") return Math.min(sw - implicitWidth - 12, Math.round(r.x + r.w + 56))
        if (sel.barId === "right") return Math.max(12, Math.round(r.x - implicitWidth - 56))
        return Math.max(12, Math.min(sw - implicitWidth - 12, Math.round(r.x + r.w / 2 - implicitWidth / 2)))
    }
    margins.top: {
        const sh = screen ? screen.height : 1080, r = anchorRect
        if (!sel || !r) return 56
        if (sel.barId === "bottom") return Math.max(12, Math.round(r.y - implicitHeight - 56))
        if (sel.barId === "left" || sel.barId === "right") return Math.max(12, Math.min(sh - implicitHeight - 12, Math.round(r.y + r.h / 2 - implicitHeight / 2)))
        return Math.min(sh - implicitHeight - 16, Math.round(r.y + r.h + 56))   // clear of the grip (34 px out)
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
        panelOpacity: inh("opacity", 0.84)
        fillMode: inh("fill", "glass") === "none" ? "glass" : inh("fill", "glass")
        radius: 10
        chamfer: Math.min(inh("chamferSize", 0), 8)
        focus: tb.visible
        Keys.onEscapePressed: Ui.selectedNotch = null
        // arrows nudge the selected notch: along the bar = move (Shift: 1 px), across = depth; Alt + along = width
        Keys.onPressed: e => {
            const fine = (e.modifiers & Qt.ShiftModifier) ? 1 : 10, alongKeys = tb.vert ? [Qt.Key_Up, Qt.Key_Down] : [Qt.Key_Left, Qt.Key_Right]
            const acrossKeys = tb.vert ? [Qt.Key_Left, Qt.Key_Right] : [Qt.Key_Up, Qt.Key_Down]
            const outward = ({ top: Qt.Key_Down, bottom: Qt.Key_Up, left: Qt.Key_Right, right: Qt.Key_Left })[tb.sel ? tb.sel.barId : "top"]
            if (alongKeys.indexOf(e.key) >= 0) { tb.sizeStep((e.modifiers & Qt.AltModifier) ? "width" : "pos", (e.key === alongKeys[1] ? 1 : -1) * fine); e.accepted = true }
            else if (acrossKeys.indexOf(e.key) >= 0) { tb.sizeStep("depth", (e.key === outward ? 1 : -1) * Math.max(1, fine / 5)); e.accepted = true }
        }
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
                EditorLabel { text: qsTr("ARROWS MOVE · ALT+ARROWS WIDTH"); color: Theme.textSecondary; font.pixelSize: Theme.sizeXs }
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
            GridLayout {
                Layout.fillWidth: true; columns: 2; columnSpacing: 12; rowSpacing: 4
                NotchSizeRow { label: qsTr("WIDTH"); hint: qsTr("width"); value: Math.round(tb.size.width) + "px"; onStepped: d => tb.sizeStep("width", d) }
                NotchSizeRow { label: qsTr("DEPTH"); hint: qsTr("depth"); stepPx: 2; value: Math.round(tb.size.depth) + "px"; onStepped: d => tb.sizeStep("depth", d) }
                NotchSizeRow { label: qsTr("SLOPE"); hint: qsTr("slope"); stepPx: 2; value: Math.round(tb.size.slope) + "px"; onStepped: d => tb.sizeStep("slope", d) }
                NotchSizeRow { label: qsTr("POS"); hint: qsTr("position"); value: Math.round(tb.size.cx / Math.max(1, tb.barLen) * 100) + "%"; onStepped: d => tb.sizeStep("pos", d) }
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
