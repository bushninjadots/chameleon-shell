pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import qs.components

// LiveBarEditor — edit mode:
//   • bottom dock: edge attach + SPLIT ALL / MERGE ALL + SYS.CFG shortcut + ADD MODULE + DONE
//   • tabbed per-module inspector under the selected module:
//     always-visible SPLIT / ATTACH (INHERIT | FLOAT | FLUSH | NOTCH) + 1-click quick templates,
//     plus SURFACE / SHAPE / COLORS sub-tabs, section move, STASH, and ↺ reset.
// Drag & drop between Left / Center / Right lives in DynamicBar.
Scope {
    id: root
    readonly property string barId: Ui.selected ? Ui.selected.barId : "top"
    readonly property var screenNow: {
        if (Ui.selected && Ui.selected.screen) return Ui.selected.screen
        const m = Hyprland.focusedMonitor
        return Quickshell.screens.find(s => m && s.name === m.name) || Quickshell.screens[0]
    }
    readonly property var names: ({ workspaces: "WORKSPACES", clock: "CLOCK", net: "NET", volume: "VOLUME", sysstatus: "SYS.STATUS",
                                    cpumem: "CPU / MEM", settings: "SETTINGS", cpumeter: "CPU METER", memmeter: "MEM METER",
                                    audiometer: "AUDIO METER", barcode: "BARCODE", visualizer: "VISUALISER", notifications: "NOTIFICATIONS",
                                    tray: "SYSTEM TRAY", layout: "HYPR LAYOUT", expander: "EXPANDER" })
    readonly property var allKeys: Object.keys(names).filter(k => k !== "expander")
    function labelOf(k) {
        if (k === "expander") return "EXPANDER"
        if (ShellState.isExpanderKey(k)) return "EXPANDER #" + k.split("_")[1]
        return names[k] || String(k || "").toUpperCase()
    }
    readonly property var bar: ShellState.bar("top")
    readonly property var unused: allKeys.filter(k => ["left", "center", "right"].every(s => (bar[s] || []).indexOf(k) < 0))

    function addModule(k) {
        const r = (bar.right || []).slice(); r.unshift(k)
        ShellState.set("layout", "bars.top.right", r)
        Ui.addOpen = false
    }
    function stash(sel) {
        const arr = (ShellState.bar(sel.barId)[sel.section] || []).filter(k => k !== sel.key)
        ShellState.set("layout", "bars." + sel.barId + "." + sel.section, arr)
        Ui.selected = null
    }
    function moveToSection(sel, toSec) {
        if (!sel || sel.section === toSec) return
        const L = ShellState.clone(ShellState.layout)
        const b = L.bars[sel.barId]
        const src = (b[sel.section] || []).filter(k => k !== sel.key)
        const dst = (b[toSec] || []).slice()
        dst.push(sel.key)
        b[sel.section] = src; b[toSec] = dst
        const oldK = sel.barId + "." + sel.section + "." + sel.key
        const newK = sel.barId + "." + toSec + "." + sel.key
        if (L.moduleOverrides && L.moduleOverrides[oldK]) {
            L.moduleOverrides[newK] = L.moduleOverrides[oldK]
            delete L.moduleOverrides[oldK]
        }
        ShellState.layout = L
        ShellState.scheduleSave("layout")
        Ui.selected = Object.assign({}, sel, { section: toSec, moduleKey: newK })
    }

    component Label: Text {
        color: Theme.text; font.family: Theme.font; font.features: Theme.fontFeatures
        font.pixelSize: Theme.sizeSm; font.weight: Font.Bold; font.letterSpacing: 0.8
    }

    component Chip: Rectangle {
        id: ch
        property string text: ""
        property bool active: false
        signal picked()
        Layout.fillWidth: true; implicitHeight: 18
        color: active ? Theme.signal : (cm.containsMouse ? Theme.elevated : Theme.base)
        border.width: active ? 0 : 1; border.color: Theme.hairline
        Label { anchors.centerIn: parent; text: ch.text; color: ch.active ? Theme.base : Theme.textSecondary; font.pixelSize: Theme.sizeXs }
        MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ch.picked() }
    }

    // one inspector row: title, chosen value, parent value, ↺, and the option chips
    component Row_: ColumnLayout {
        id: row
        property string title: ""
        property string value: ""
        property string parentText: ""
        property bool overridden: false
        property var options: []        // [{ t, apply: fn }]
        property var resetFn: null
        Layout.fillWidth: true; spacing: 5
        RowLayout {
            Layout.fillWidth: true
            Label { text: row.title; color: Theme.muted; font.pixelSize: Theme.sizeXs; Layout.preferredWidth: 88 }
            Label { text: row.value; font.pixelSize: Theme.sizeSm; color: row.overridden ? Theme.text : Theme.textSecondary; Layout.fillWidth: true }
            Label { text: row.parentText; color: Theme.muted; font.pixelSize: Theme.sizeXs; font.weight: Font.Medium }
            Label { text: "↺"; color: row.overridden ? Theme.signal : Theme.elevated; font.pixelSize: Theme.sizeLg + 1; Layout.leftMargin: 6
                    MouseArea { anchors.fill: parent; anchors.margins: -6; enabled: row.overridden; cursorShape: Qt.PointingHandCursor; onClicked: row.resetFn() } }
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 3
            Repeater {
                model: row.options
                Rectangle {
                    id: opt
                    required property var modelData
                    Layout.fillWidth: true; implicitHeight: 17
                    readonly property bool on: opt.modelData.t === row.value
                    color: on ? Theme.signal : (om.containsMouse ? Theme.elevated : Theme.base)
                    border.width: on ? 0 : 1; border.color: Theme.hairline
                    Label { anchors.centerIn: parent; text: opt.modelData.t.toUpperCase(); color: opt.on ? Theme.base : Theme.textSecondary; font.pixelSize: Theme.sizeXs }
                    MouseArea { id: om; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: opt.modelData.apply() }
                }
            }
        }
        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.hairline; opacity: 0.6 }
    }

    // ── dock ───────────────────────────────────────────────────────────────────────────────────────
    PanelWindow {
        visible: Ui.editMode
        screen: root.screenNow
        anchors.bottom: true
        margins.bottom: ShellState.bottomBarReservedHeight + 16
        implicitWidth: 560
        implicitHeight: 56 + (Ui.addOpen ? addList.implicitHeight + 10 : 0)
        exclusiveZone: 0
        color: "transparent"
        WlrLayershell.namespace: "chameleon-edit"
        WlrLayershell.layer: WlrLayer.Overlay

        AdaptiveContainer {
            barId: "top"
            anchors.fill: parent
            panelOpacity: 0.97
            fillMode: "solid"
            ColumnLayout {
                anchors.fill: parent; anchors.margins: 0; spacing: 0
                Flow {
                    id: addList
                    visible: Ui.addOpen
                    Layout.fillWidth: true; Layout.margins: 6; spacing: 3
                    Rectangle {
                        width: expChipT.implicitWidth + 12; height: 18
                        color: expM.containsMouse ? Theme.signal : Theme.elevated; border.width: 1; border.color: Theme.signal
                        Label { id: expChipT; anchors.centerIn: parent; text: "+ EXPANDER"; color: expM.containsMouse ? Theme.base : Theme.signal; font.pixelSize: Theme.sizeXs }
                        MouseArea { id: expM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { ShellState.addExpander("top", "right"); Ui.addOpen = false } }
                    }
                    Repeater {
                        model: root.unused
                        Rectangle {
                            id: chip
                            required property string modelData
                            width: chipT.implicitWidth + 12; height: 18
                            color: m.containsMouse ? Theme.signal : Theme.base; border.width: 1; border.color: Theme.hairline
                            Label { id: chipT; anchors.centerIn: parent; text: "+ " + root.labelOf(chip.modelData); color: m.containsMouse ? Theme.base : Theme.text; font.pixelSize: Theme.sizeXs }
                            MouseArea { id: m; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.addModule(chip.modelData) }
                        }
                    }
                    Label { visible: root.unused.length === 0; text: "ALL STANDARD MODULES PLACED"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
                }
                RowLayout {
                    Layout.fillWidth: true; Layout.preferredHeight: 26; Layout.leftMargin: 10; Layout.rightMargin: 10; spacing: 4
                    Label { text: "BAR"; color: Theme.muted; font.pixelSize: Theme.sizeXs; Layout.rightMargin: 2 }
                    Repeater {
                        model: [ { v: "floating", t: "FLOAT" }, { v: "flush", t: "FLUSH" }, { v: "center-flush", t: "C-NOTCH" } ]
                        Chip {
                            required property var modelData
                            readonly property string curAttach: root.bar.attach || (root.bar.shape === "full" ? "flush" : "floating")
                            text: modelData.t
                            active: curAttach === modelData.v
                            onPicked: ShellState.set("layout", "bars.top.attach", modelData.v)
                        }
                    }
                    Rectangle { width: 1; height: 14; color: Theme.hairline; Layout.leftMargin: 2; Layout.rightMargin: 2 }
                    Chip { text: "SPLIT ALL"; onPicked: ShellState.splitAllModules("top", true) }
                    Chip { text: "MERGE ALL"; onPicked: ShellState.splitAllModules("top", false) }
                    Chip { text: "SYS.CFG"; active: Ui.settingsOpen; onPicked: { Ui.settingsTab = "modules"; Ui.settingsOpen = !Ui.settingsOpen } }
                }
                Rectangle { Layout.fillWidth: true; height: 1; color: Theme.hairline }
                RowLayout {
                    Layout.fillWidth: true; Layout.preferredHeight: 29; Layout.leftMargin: 12; Layout.rightMargin: 12
                    Label { text: ":: EDIT MODE"; color: Theme.signal; font.pixelSize: Theme.sizeMd }
                    Item { Layout.fillWidth: true }
                    Label { text: (Ui.addOpen ? "− " : "+ ") + "ADD MODULE"; font.pixelSize: Theme.sizeSm
                            MouseArea { anchors.fill: parent; anchors.margins: -8; cursorShape: Qt.PointingHandCursor; onClicked: Ui.addOpen = !Ui.addOpen } }
                    Item { Layout.fillWidth: true }
                    Label { text: "DRAG TO MOVE · CLICK TO SPLIT / STYLE"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
                    Item { Layout.preferredWidth: 14 }
                    Label { text: "DONE"; color: Theme.nominal; font.pixelSize: Theme.sizeSm
                            MouseArea { anchors.fill: parent; anchors.margins: -8; cursorShape: Qt.PointingHandCursor; onClicked: Ui.editMode = false } }
                }
            }
        }
    }

    // ── per-module inspector ───────────────────────────────────────────────────────────────────────
    PanelWindow {
        id: insp
        readonly property var sel: Ui.selected
        readonly property bool isExpander: sel !== null && ShellState.isExpanderKey(sel.key)
        property string inspTab: "surface"   // expander | surface | shape | colors
        onSelChanged: if (sel !== null) inspTab = ShellState.isExpanderKey(sel.key) ? "expander" : "surface"
        visible: Ui.editMode && sel !== null
        screen: root.screenNow
        anchors { top: true; left: true }
        margins.top: sel ? sel.y + 10 : 0
        margins.left: sel ? Math.max(16, Math.min((screen ? screen.width : 1920) - implicitWidth - 16, sel.x + sel.w / 2 - implicitWidth / 2)) : 0
        implicitWidth: 400
        implicitHeight: Math.min(540, col.implicitHeight + 24)
        exclusiveZone: 0
        color: "transparent"
        WlrLayershell.namespace: "chameleon-inspector"
        WlrLayershell.layer: WlrLayer.Overlay

        readonly property string mk: sel ? sel.moduleKey : ""
        readonly property string bid: sel ? sel.barId : "top"
        readonly property var ov: (ShellState.layout.moduleOverrides || {})[mk] || {}
        readonly property bool isSplit: ov.split === true || Boolean(ov.attach && ov.attach !== "inherit")
        readonly property string curAttach: ov.attach || "inherit"
        readonly property bool hasAnyOv: Object.keys(ov).length > 0

        function cur(k) { return ShellState.resolve(bid, mk, k) }
        function parentVal(k) { return ShellState.barValue(bid, k) }
        function parentTier(k) { const bp = ((ShellState.geometry.bars || {})[bid]) || {}; return bp[k] !== undefined ? "Bar" : "Global" }
        function isOv(k) { return ShellState.sourceOf(bid, mk, k) === "module" }
        function shapeName(r, c) { return c > 0 && r > 0 ? "Fillet " + c + "/" + r : c > 0 ? "Chamfer " + c + "px" : r >= 99 ? "Pill" : r > 0 ? "Round " + r + "px" : "Square" }
        function title(s) { return s ? s.charAt(0).toUpperCase() + s.slice(1) : "Inherit" }

        AdaptiveContainer {
            barId: "top"
            anchors.fill: parent
            panelOpacity: 0.98
            fillMode: "solid"
            Flickable {
                id: inspFlick
                anchors.fill: parent
                anchors.margins: 12
                contentWidth: width
                contentHeight: col.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                flickableDirection: Flickable.VerticalFlick

                ColumnLayout {
                    id: col
                    width: inspFlick.width
                    spacing: 7

                    // Header
                    RowLayout {
                        Layout.fillWidth: true; spacing: 6
                        ColumnLayout {
                            Layout.fillWidth: true; spacing: 1
                            Label { text: (insp.sel ? root.labelOf(insp.sel.key) : "") + " // MODULE"; font.pixelSize: Theme.sizeLg }
                            Label { text: insp.mk.toUpperCase().replace(/^TOP\./, "TOP-BAR."); color: Theme.muted; font.pixelSize: Theme.sizeXs }
                        }
                        Chip {
                            visible: insp.hasAnyOv
                            text: "↺ RESET ALL"; Layout.fillWidth: false; implicitWidth: 74
                            onPicked: ShellState.clearModule(insp.mk)
                        }
                        Label { text: "✕"; color: Theme.textSecondary; font.pixelSize: Theme.sizeMd
                                MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: Ui.selected = null } }
                    }

                    // ── Always-visible Split / Edge Attachment / Quick Visual Presets Card ──
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: splitCard.implicitHeight + 12
                        color: Theme.base; border.width: 1; border.color: insp.isSplit ? Theme.signal : Theme.hairline
                        ColumnLayout {
                            id: splitCard
                            x: 8; y: 6; width: parent.width - 16; spacing: 5

                            RowLayout {
                                Layout.fillWidth: true; spacing: 4
                                Label { text: "ISLAND MODE"; color: insp.isSplit ? Theme.signal : Theme.muted; font.pixelSize: Theme.sizeXs; Layout.preferredWidth: 82 }
                                Chip {
                                    text: "GROUPED"; active: !insp.isSplit
                                    onPicked: ShellState.setModuleMany(insp.mk, { split: undefined, attach: undefined })
                                }
                                Chip {
                                    text: "SPLIT APART"; active: insp.isSplit
                                    onPicked: ShellState.setModuleMany(insp.mk, { split: true })
                                }
                            }
                            RowLayout {
                                Layout.fillWidth: true; spacing: 3
                                Label { text: "ATTACH"; color: Theme.muted; font.pixelSize: Theme.sizeXs; Layout.preferredWidth: 82 }
                                Repeater {
                                    model: [ { v: "inherit", t: "INHERIT" }, { v: "floating", t: "FLOAT" }, { v: "flush", t: "FLUSH" }, { v: "notch", t: "NOTCH" } ]
                                    Chip {
                                        required property var modelData
                                        text: modelData.t
                                        active: insp.curAttach === modelData.v
                                        onPicked: {
                                            if (modelData.v === "inherit") ShellState.setModule(insp.mk, "attach", undefined)
                                            else ShellState.setModuleMany(insp.mk, { split: true, attach: modelData.v })
                                        }
                                    }
                                }
                            }
                            RowLayout {
                                Layout.fillWidth: true; spacing: 3
                                Label { text: "QUICK LOOK"; color: Theme.muted; font.pixelSize: Theme.sizeXs; Layout.preferredWidth: 82 }
                                Chip { text: "GLASS"; onPicked: ShellState.setModuleMany(insp.mk, { split: true, attach: "floating", fill: "glass", border: "hairline", cornerRadius: 999, chamferSize: 0 }) }
                                Chip { text: "NOTCH"; onPicked: ShellState.setModuleMany(insp.mk, { split: true, attach: "notch", fill: "solid", border: "accent", cornerRadius: 0, chamferSize: 12 }) }
                                Chip { text: "COCKPIT"; onPicked: ShellState.setModuleMany(insp.mk, { split: true, attach: "floating", fill: "solid", border: "double-bevel", cornerRadius: 0, chamferSize: 10 }) }
                                Chip { text: "BRACKETS"; onPicked: ShellState.setModuleMany(insp.mk, { split: true, attach: "floating", fill: "none", border: "brackets", cornerRadius: 0, chamferSize: 4 }) }
                                Chip { text: "RAW"; onPicked: ShellState.setModuleMany(insp.mk, { split: true, attach: "floating", fill: "none", border: "none" }) }
                            }
                        }
                    }

                    // ── Sub-tabs: [EXPANDER] | SURFACE | SHAPE | COLORS ──
                    RowLayout {
                        Layout.fillWidth: true; spacing: 3
                        Chip { visible: insp.isExpander; text: "00 EXPANDER"; active: insp.inspTab === "expander"; onPicked: insp.inspTab = "expander" }
                        Chip { text: "01 SURFACE"; active: insp.inspTab === "surface"; onPicked: insp.inspTab = "surface" }
                        Chip { text: "02 SHAPE"; active: insp.inspTab === "shape"; onPicked: insp.inspTab = "shape" }
                        Chip { text: "03 COLORS"; active: insp.inspTab === "colors"; onPicked: insp.inspTab = "colors" }
                    }

                    // TAB 0: EXPANDER CONFIG
                    ColumnLayout {
                        id: expTabCol
                        visible: insp.isExpander && insp.inspTab === "expander"
                        Layout.fillWidth: true; spacing: 6
                        readonly property var expMods: Array.isArray(insp.ov.modules) ? insp.ov.modules : []
                        readonly property var expEvents: Array.isArray(insp.ov.peekOnEvents) ? insp.ov.peekOnEvents : []
                        RowLayout {
                            Layout.fillWidth: true; spacing: 4
                            Label { text: "TRIGGER"; color: Theme.muted; font.pixelSize: Theme.sizeXs; Layout.preferredWidth: 64 }
                            Repeater {
                                model: [ { v: "hover", t: "HOVER" }, { v: "click", t: "CLICK" }, { v: "hover+click", t: "HOV+PIN" }, { v: "event", t: "EVENT" } ]
                                Chip { required property var modelData; text: modelData.t; active: (insp.ov.trigger || "hover+click") === modelData.v; onPicked: ShellState.setModule(insp.mk, "trigger", modelData.v) }
                            }
                        }
                        RowLayout {
                            Layout.fillWidth: true; spacing: 4
                            Label { text: "SLIDE"; color: Theme.muted; font.pixelSize: Theme.sizeXs; Layout.preferredWidth: 64 }
                            Repeater {
                                model: [ { v: "left", t: "← L" }, { v: "right", t: "R →" }, { v: "both", t: "↔ BOTH" }, { v: "shelf", t: "↕ SHELF" } ]
                                Chip { required property var modelData; text: modelData.t; active: (insp.ov.direction || "left") === modelData.v; onPicked: ShellState.setModule(insp.mk, "direction", modelData.v) }
                            }
                        }
                        RowLayout {
                            Layout.fillWidth: true; spacing: 4
                            Label { text: "GLYPH"; color: Theme.muted; font.pixelSize: Theme.sizeXs; Layout.preferredWidth: 64 }
                            Repeater {
                                model: [ { v: "chevrons", t: "‹›" }, { v: "plus", t: "+" }, { v: "dots", t: "::" }, { v: "count", t: "+N" } ]
                                Chip { required property var modelData; text: modelData.t; active: (insp.ov.glyph || "chevrons") === modelData.v; onPicked: ShellState.setModule(insp.mk, "glyph", modelData.v) }
                            }
                            Chip { text: Ui.previewExpanderKey === insp.mk ? "● OPEN" : "PREVIEW"; active: Ui.previewExpanderKey === insp.mk; onPicked: Ui.previewExpanderKey = (Ui.previewExpanderKey === insp.mk ? "" : insp.mk) }
                        }
                        RowLayout {
                            Layout.fillWidth: true; spacing: 8
                            ParametricSlider { Layout.fillWidth: true; label: "OPEN"; from: 0; to: 800; step: 20; unit: "ms"; displayScale: 1
                                               value: insp.ov.openDelayMs !== undefined ? Number(insp.ov.openDelayMs) : 80
                                               onMoved: v => ShellState.setModule(insp.mk, "openDelayMs", v) }
                            ParametricSlider { Layout.fillWidth: true; label: "LINGER"; from: 150; to: 3000; step: 50; unit: "ms"; displayScale: 1
                                               value: insp.ov.closeDelayMs !== undefined ? Number(insp.ov.closeDelayMs) : 550
                                               onMoved: v => ShellState.setModule(insp.mk, "closeDelayMs", v) }
                        }
                        Label { text: "MODULES INSIDE EXPANDER (" + expTabCol.expMods.length + ")"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
                        Flow {
                            Layout.fillWidth: true; spacing: 3
                            Repeater {
                                model: root.allKeys
                                Rectangle {
                                    id: emChip; required property string modelData
                                    readonly property bool on: expTabCol.expMods.indexOf(modelData) >= 0
                                    width: emLbl.implicitWidth + 10; height: 18
                                    color: on ? Theme.signal : (emMa.containsMouse ? Theme.elevated : Theme.base)
                                    border.width: on ? 0 : 1; border.color: Theme.hairline
                                    Label { id: emLbl; anchors.centerIn: parent; text: root.labelOf(emChip.modelData); color: emChip.on ? Theme.base : Theme.muted; font.pixelSize: Theme.sizeXs }
                                    MouseArea { id: emMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ShellState.toggleExpanderModule(insp.bid, insp.mk, emChip.modelData, true) }
                                }
                            }
                        }
                    }

                    // TAB 1: SURFACE
                    ColumnLayout {
                        visible: insp.inspTab === "surface"
                        Layout.fillWidth: true; spacing: 6

                        Row_ {
                            title: "FILL"; value: insp.title(insp.cur("fill") || "solid"); overridden: insp.isOv("fill")
                            parentText: insp.parentTier("fill") + " / " + insp.title(insp.parentVal("fill") || "solid")
                            resetFn: () => ShellState.resetModule(insp.mk, "fill")
                            options: ["solid", "glass", "gradient", "tinted", "none"].map(v => ({ t: insp.title(v), apply: () => ShellState.setModule(insp.mk, "fill", v) }))
                        }
                        Row_ {
                            readonly property var bn: ({ hairline: "Hair", "double-bevel": "Bevel", brackets: "Brack", stepped: "Step", accent: "Acc", glow: "Glow", dashed: "Dash", none: "None" })
                            title: "BORDER"; value: bn[insp.cur("border") || "hairline"]; overridden: insp.isOv("border")
                            parentText: insp.parentTier("border") + " / " + bn[insp.parentVal("border") || "hairline"]
                            resetFn: () => ShellState.resetModule(insp.mk, "border")
                            options: ["hairline", "double-bevel", "brackets", "stepped", "accent", "glow", "dashed", "none"].map(v => ({ t: bn[v], apply: () => ShellState.setModule(insp.mk, "border", v) }))
                        }
                        Row_ {
                            readonly property var dn: ({ icon: "Icon", compact: "Compact", full: "Full" })
                            title: "DENSITY"; value: dn[insp.cur("density") || "compact"]; overridden: insp.isOv("density")
                            parentText: insp.parentTier("density") + " / " + dn[insp.parentVal("density") || "compact"]
                            resetFn: () => ShellState.resetModule(insp.mk, "density")
                            options: ["icon", "compact", "full"].map(v => ({ t: dn[v], apply: () => ShellState.setModule(insp.mk, "density", v) }))
                        }
                        RowLayout {
                            Layout.fillWidth: true; spacing: 6
                            ParametricSlider {
                                Layout.fillWidth: true; label: "BG OPACITY"; from: 0; to: 1; step: 0.02
                                value: insp.cur("opacity") !== undefined ? insp.cur("opacity") : 0.92
                                onMoved: v => ShellState.setModule(insp.mk, "opacity", v)
                            }
                            ParametricSlider {
                                Layout.fillWidth: true; label: "PADDING"; from: 4; to: 24; step: 1; unit: "px"; displayScale: 1
                                value: insp.ov.padX !== undefined ? Number(insp.ov.padX) : 10
                                onMoved: v => ShellState.setModule(insp.mk, "padX", v)
                            }
                            Label {
                                text: "↺"; color: (insp.isOv("opacity") || insp.isOv("padX")) ? Theme.signal : Theme.elevated; font.pixelSize: Theme.sizeLg + 1
                                Layout.alignment: Qt.AlignBottom
                                MouseArea { anchors.fill: parent; anchors.margins: -6; enabled: insp.isOv("opacity") || insp.isOv("padX"); cursorShape: Qt.PointingHandCursor
                                            onClicked: { ShellState.resetModule(insp.mk, "opacity"); ShellState.resetModule(insp.mk, "padX") } }
                            }
                        }
                    }

                    // TAB 2: SHAPE & BORDERS
                    ColumnLayout {
                        visible: insp.inspTab === "shape"
                        Layout.fillWidth: true; spacing: 6

                        Row_ {
                            readonly property var sn: ({ inherit: "Inherit", pill: "Pill", chamfer: "Chamfer", square: "Square", parallelogram: "Slant -16°" })
                            title: "SHAPE MODE"; value: sn[insp.ov.shapeOverride || "inherit"]; overridden: insp.isOv("shapeOverride")
                            parentText: "Bar / Inherit"
                            resetFn: () => ShellState.resetModule(insp.mk, "shapeOverride")
                            options: ["inherit", "pill", "chamfer", "square", "parallelogram"].map(v => ({ t: sn[v], apply: () => ShellState.setModule(insp.mk, "shapeOverride", v === "inherit" ? undefined : v) }))
                        }
                        Row_ {
                            title: "CORNERS"
                            value: insp.shapeName(insp.cur("cornerRadius") || 0, insp.cur("chamferSize") || 0)
                            overridden: insp.isOv("cornerRadius") || insp.isOv("chamferSize")
                            parentText: insp.parentTier("cornerRadius") + " / " + insp.shapeName(insp.parentVal("cornerRadius") || 0, insp.parentVal("chamferSize") || 0)
                            resetFn: () => { ShellState.resetModule(insp.mk, "cornerRadius"); ShellState.resetModule(insp.mk, "chamferSize") }
                            options: [ { t: "Square", r: 0, c: 0 }, { t: "Soft 8", r: 8, c: 0 }, { t: "Pill", r: 999, c: 0 }, { t: "Chamfer", r: 0, c: 12 }, { t: "Fillet", r: 6, c: 12 } ].map(o => ({
                                t: o.t, apply: () => ShellState.setModuleMany(insp.mk, { cornerRadius: o.r, chamferSize: o.c }) }))
                        }
                        RowLayout {
                            Layout.fillWidth: true; spacing: 8
                            ParametricSlider {
                                Layout.fillWidth: true; label: "RADIUS"; from: 0; to: 32; step: 1; unit: "px"; displayScale: 1
                                value: insp.cur("cornerRadius") || 0
                                onMoved: v => ShellState.setModule(insp.mk, "cornerRadius", v)
                            }
                            ParametricSlider {
                                Layout.fillWidth: true; label: "CHAMFER"; from: 0; to: 24; step: 1; unit: "px"; displayScale: 1
                                value: insp.cur("chamferSize") || 0
                                onMoved: v => ShellState.setModule(insp.mk, "chamferSize", v)
                            }
                        }
                        RowLayout {
                            Layout.fillWidth: true; spacing: 8
                            ParametricSlider {
                                Layout.fillWidth: true; label: "ANGLE"; from: 15; to: 75; step: 1; unit: "°"; displayScale: 1
                                value: insp.cur("chamferAngle") || 45
                                onMoved: v => ShellState.setModule(insp.mk, "chamferAngle", v)
                            }
                            ParametricSlider {
                                Layout.fillWidth: true; label: "BORDER SIZE"; from: 0; to: 4; step: 1; unit: "px"; displayScale: 1
                                value: insp.cur("borderSize") !== undefined ? insp.cur("borderSize") : 1
                                onMoved: v => ShellState.setModule(insp.mk, "borderSize", v)
                            }
                            Label {
                                text: "↺"; color: (insp.isOv("chamferAngle") || insp.isOv("borderSize")) ? Theme.signal : Theme.elevated; font.pixelSize: Theme.sizeLg + 1
                                Layout.alignment: Qt.AlignBottom
                                MouseArea { anchors.fill: parent; anchors.margins: -6; enabled: insp.isOv("chamferAngle") || insp.isOv("borderSize"); cursorShape: Qt.PointingHandCursor
                                            onClicked: { ShellState.resetModule(insp.mk, "chamferAngle"); ShellState.resetModule(insp.mk, "borderSize") } }
                            }
                        }
                    }

                    // TAB 3: COLORS
                    ColumnLayout {
                        visible: insp.inspTab === "colors"
                        Layout.fillWidth: true; spacing: 6

                        Row_ {
                            title: "ACCENT"; value: insp.title(insp.cur("accent") || "signal"); overridden: insp.isOv("accent")
                            parentText: "Theme / Signal"
                            resetFn: () => ShellState.resetModule(insp.mk, "accent")
                            options: ["signal", "nominal", "warning", "text", "muted"].map(v => ({ t: insp.title(v), apply: () => ShellState.setModule(insp.mk, "accent", v) }))
                        }
                        Row_ {
                            title: "TEXT"; value: insp.title(insp.cur("textColor") || "inherit"); overridden: insp.isOv("textColor")
                            parentText: "Theme / Auto"
                            resetFn: () => ShellState.resetModule(insp.mk, "textColor")
                            options: ["text", "secondary", "muted", "signal", "nominal", "warning"].map(v => ({ t: insp.title(v), apply: () => ShellState.setModule(insp.mk, "textColor", v) }))
                        }
                        Row_ {
                            title: "BORDER"; value: insp.title(insp.cur("borderColor") || "inherit"); overridden: insp.isOv("borderColor")
                            parentText: insp.parentTier("borderColor") + " / " + insp.title(insp.parentVal("borderColor") || "hairline")
                            resetFn: () => ShellState.resetModule(insp.mk, "borderColor")
                            options: ["hairline", "signal", "nominal", "warning", "text", "muted"].map(v => ({ t: insp.title(v), apply: () => ShellState.setModule(insp.mk, "borderColor", v) }))
                        }
                    }

                    Rectangle { Layout.fillWidth: true; height: 1; color: Theme.hairline }
                    // Footer: quick section move + STASH + CLOSE
                    RowLayout {
                        Layout.fillWidth: true; spacing: 4
                        Label { text: "SECTION"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
                        Repeater {
                            model: [ { v: "left", t: "L" }, { v: "center", t: "C" }, { v: "right", t: "R" } ]
                            Chip {
                                required property var modelData
                                text: modelData.t; Layout.fillWidth: false; implicitWidth: 24
                                active: insp.sel !== null && insp.sel.section === modelData.v
                                onPicked: root.moveToSection(insp.sel, modelData.v)
                            }
                        }
                        Item { Layout.fillWidth: true }
                        Label { text: "STASH"; color: Theme.textSecondary; font.pixelSize: Theme.sizeXs
                                MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: root.stash(insp.sel) } }
                        Item { Layout.preferredWidth: 10 }
                        Label { text: "CLOSE"; color: Theme.signal; font.pixelSize: Theme.sizeXs
                                MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: Ui.selected = null } }
                    }
                }
            }
        }
    }
}
