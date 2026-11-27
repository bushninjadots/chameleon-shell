pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import qs.components

// LiveBarEditor — edit mode (Figma slices 03 & 04).
//   • bottom dock: ":: EDIT MODE  ·  + ADD MODULE  ·  DONE"; ADD MODULE lists unused modules (click = add to Right)
//   • per-module inspector under the selected module: FILL / BORDER / SHAPE / DENSITY, each showing the
//     override and the parent tier's value with a ↺ reset; STASH moves the module to the unused list.
// Drag & drop between Left / Center / Right lives in DynamicBar (same window as the modules).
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
                                    audiometer: "AUDIO METER", barcode: "BARCODE", visualizer: "VISUALISER", notifications: "NOTIFICATIONS" })
    readonly property var allKeys: Object.keys(names)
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

    component Label: Text {
        color: Theme.text; font.family: Theme.font; font.features: Theme.fontFeatures
        font.pixelSize: Theme.sizeSm; font.weight: Font.Bold; font.letterSpacing: 0.8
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
        Layout.fillWidth: true; spacing: 6
        Label { text: row.title; color: Theme.muted; font.pixelSize: Theme.sizeXs }
        RowLayout {
            Layout.fillWidth: true
            Label { text: row.value; font.pixelSize: Theme.sizeMd; color: row.overridden ? Theme.text : Theme.textSecondary; Layout.preferredWidth: 150 }
            Label { text: row.parentText; color: Theme.muted; font.pixelSize: Theme.sizeXs; font.weight: Font.Medium; Layout.fillWidth: true }
            Label { text: "↺"; color: row.overridden ? Theme.signal : Theme.elevated; font.pixelSize: Theme.sizeLg + 2
                    MouseArea { anchors.fill: parent; anchors.margins: -6; enabled: row.overridden; onClicked: row.resetFn() } }
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 4
            Repeater {
                model: row.options
                Rectangle {
                    id: opt
                    required property var modelData
                    Layout.fillWidth: true; implicitHeight: 16
                    readonly property bool on: opt.modelData.t === row.value
                    color: on ? Theme.signal : (om.containsMouse ? Theme.elevated : Theme.base)
                    border.width: on ? 0 : 1; border.color: Theme.hairline
                    Label { anchors.centerIn: parent; text: opt.modelData.t.toUpperCase(); color: opt.on ? Theme.base : Theme.muted; font.pixelSize: Theme.sizeXs }
                    MouseArea { id: om; anchors.fill: parent; hoverEnabled: true; onClicked: opt.modelData.apply() }
                }
            }
        }
        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.hairline }
    }


    // ── dock ───────────────────────────────────────────────────────────────────────────────────────
    PanelWindow {
        visible: Ui.editMode
        screen: root.screenNow
        anchors.bottom: true
        margins.bottom: 16
        implicitWidth: 480
        implicitHeight: 54 + (Ui.addOpen ? addList.implicitHeight + 10 : 0)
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
                    Repeater {
                        model: root.unused
                        Rectangle {
                            id: chip
                            required property string modelData
                            width: chipT.implicitWidth + 12; height: 18
                            color: m.containsMouse ? Theme.signal : Theme.base; border.width: 1; border.color: Theme.hairline
                            Label { id: chipT; anchors.centerIn: parent; text: "+ " + root.names[chip.modelData]; color: m.containsMouse ? Theme.base : Theme.text; font.pixelSize: Theme.sizeXs }
                            MouseArea { id: m; anchors.fill: parent; hoverEnabled: true; onClicked: root.addModule(chip.modelData) }
                        }
                    }
                    Label { visible: root.unused.length === 0; text: "ALL MODULES ARE ON THE BAR"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
                }
                RowLayout {
                    Layout.fillWidth: true; Layout.preferredHeight: 24; Layout.leftMargin: 12; Layout.rightMargin: 12; spacing: 4
                    Label { text: "EDGE ATTACH"; color: Theme.muted; font.pixelSize: Theme.sizeXs; Layout.rightMargin: 6 }
                    Repeater {
                        model: [ { v: "floating", t: "FLOATING" }, { v: "flush", t: "FLUSH EDGE" }, { v: "center-flush", t: "CENTER NOTCH" } ]
                        Rectangle {
                            id: attChip
                            required property var modelData
                            readonly property string curAttach: root.bar.attach || (root.bar.shape === "full" ? "flush" : "floating")
                            readonly property bool on: curAttach === modelData.v
                            Layout.fillWidth: true; implicitHeight: 16
                            color: on ? Theme.signal : (am.containsMouse ? Theme.elevated : Theme.base)
                            border.width: on ? 0 : 1; border.color: Theme.hairline
                            Label { anchors.centerIn: parent; text: attChip.modelData.t; color: attChip.on ? Theme.base : Theme.muted; font.pixelSize: Theme.sizeXs }
                            MouseArea { id: am; anchors.fill: parent; hoverEnabled: true; onClicked: ShellState.set("layout", "bars.top.attach", attChip.modelData.v) }
                        }
                    }
                }
                Rectangle { Layout.fillWidth: true; height: 1; color: Theme.hairline }
                RowLayout {
                    Layout.fillWidth: true; Layout.preferredHeight: 29; Layout.leftMargin: 12; Layout.rightMargin: 12
                    Label { text: ":: EDIT MODE"; color: Theme.signal; font.pixelSize: Theme.sizeMd }
                    Item { Layout.fillWidth: true }
                    Label { text: (Ui.addOpen ? "− " : "+ ") + "ADD MODULE"; font.pixelSize: Theme.sizeMd
                            MouseArea { anchors.fill: parent; anchors.margins: -8; onClicked: Ui.addOpen = !Ui.addOpen } }
                    Item { Layout.fillWidth: true }
                    Label { text: "DRAG TO MOVE · CLICK TO INSPECT"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
                    Item { Layout.preferredWidth: 18 }
                    Label { text: "DONE"; font.pixelSize: Theme.sizeSm
                            MouseArea { anchors.fill: parent; anchors.margins: -8; onClicked: Ui.editMode = false } }
                }
            }
        }
    }

    // ── per-module inspector ───────────────────────────────────────────────────────────────────────
    PanelWindow {
        id: insp
        readonly property var sel: Ui.selected
        visible: Ui.editMode && sel !== null
        screen: root.screenNow
        anchors { top: true; left: true }
        margins.top: sel ? sel.y + 8 : 0
        margins.left: sel ? Math.max(16, Math.min((screen ? screen.width : 1920) - implicitWidth - 16, sel.x + sel.w / 2 - implicitWidth / 2)) : 0
        implicitWidth: 380
        implicitHeight: Math.min(540, col.implicitHeight + 24)
        exclusiveZone: 0
        color: "transparent"
        WlrLayershell.namespace: "chameleon-inspector"
        WlrLayershell.layer: WlrLayer.Overlay

        readonly property string mk: sel ? sel.moduleKey : ""
        readonly property string bid: sel ? sel.barId : "top"
        function cur(k) { return ShellState.resolve(bid, mk, k) }
        function parentVal(k) { return ShellState.barValue(bid, k) }
        function parentTier(k) { const bp = ((ShellState.geometry.bars || {})[bid]) || {}; return bp[k] !== undefined ? "Bar" : "Global" }
        function isOv(k) { return ShellState.sourceOf(bid, mk, k) === "module" }
        function shapeName(r, c) { return c > 0 ? "Chamfer " + c + "px" : r >= 99 ? "Pill" : r > 0 ? "Rounded " + r + "px" : "Square" }
        function title(s) { return s ? s.charAt(0).toUpperCase() + s.slice(1) : "Inherit" }

        AdaptiveContainer {
            barId: "top"
            anchors.fill: parent
            panelOpacity: 0.98
            fillMode: "solid"
            Flickable {
                anchors.fill: parent
                anchors.margins: 12
                contentHeight: col.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                ColumnLayout {
                    id: col
                    width: parent.width
                    spacing: 7
                Label { text: (insp.sel ? root.names[insp.sel.key] || insp.sel.key.toUpperCase() : "") + " / MODULE INSPECTOR"; font.pixelSize: Theme.sizeLg }
                Label { text: "INSTANCE  /  " + insp.mk.toUpperCase().replace(/^TOP\./, "TOP-BAR."); color: Theme.muted; font.pixelSize: Theme.sizeXs }
                Rectangle {
                    Layout.fillWidth: true; implicitHeight: 24
                    color: "transparent"; border.width: 1; border.color: Theme.hairline
                    Label { x: 10; anchors.verticalCenter: parent.verticalCenter; text: "GLOBAL  →  BAR  →  MODULE"; font.pixelSize: Theme.sizeSm }
                }

                Row_ {
                    title: "FILL"; value: insp.title(insp.cur("fill") || "solid"); overridden: insp.isOv("fill")
                    parentText: insp.parentTier("fill") + " / " + insp.title(insp.parentVal("fill") || "solid")
                    resetFn: () => ShellState.resetModule(insp.mk, "fill")
                    options: ["solid", "glass", "gradient", "tinted", "none"].map(v => ({ t: insp.title(v), apply: () => ShellState.setModule(insp.mk, "fill", v) }))
                }
                Row_ {
                    readonly property var bn: ({ hairline: "Hairline", "double-bevel": "Bevel", brackets: "Brackets", accent: "Accent", glow: "Glow", dashed: "Dashed", none: "None" })
                    title: "BORDER"; value: bn[insp.cur("border") || "hairline"]; overridden: insp.isOv("border")
                    parentText: insp.parentTier("border") + " / " + bn[insp.parentVal("border") || "hairline"]
                    resetFn: () => ShellState.resetModule(insp.mk, "border")
                    options: ["hairline", "double-bevel", "brackets", "accent", "glow", "dashed", "none"].map(v => ({ t: bn[v], apply: () => ShellState.setModule(insp.mk, "border", v) }))
                }
                Row_ {
                    title: "BORDER COLOR"; value: insp.title(insp.cur("borderColor") || "inherit"); overridden: insp.isOv("borderColor")
                    parentText: insp.parentTier("borderColor") + " / " + insp.title(insp.parentVal("borderColor") || "hairline")
                    resetFn: () => ShellState.resetModule(insp.mk, "borderColor")
                    options: ["hairline", "signal", "nominal", "warning", "text", "muted"].map(v => ({ t: insp.title(v), apply: () => ShellState.setModule(insp.mk, "borderColor", v) }))
                }
                Row_ {
                    title: "SHAPE"
                    value: insp.shapeName(insp.cur("cornerRadius") || 0, insp.cur("chamferSize") || 0)
                    overridden: insp.isOv("cornerRadius") || insp.isOv("chamferSize")
                    parentText: insp.parentTier("cornerRadius") + " / " + insp.shapeName(insp.parentVal("cornerRadius") || 0, insp.parentVal("chamferSize") || 0)
                    resetFn: () => { ShellState.resetModule(insp.mk, "cornerRadius"); ShellState.resetModule(insp.mk, "chamferSize") }
                    options: [ { t: "Square", r: 0, c: 0 }, { t: "Rounded 8px", r: 8, c: 0 }, { t: "Pill", r: 999, c: 0 }, { t: "Chamfer 12px", r: 0, c: 12 } ].map(o => ({
                        t: o.t, apply: () => { ShellState.setModule(insp.mk, "cornerRadius", o.r); ShellState.setModule(insp.mk, "chamferSize", o.c) } }))
                }
                RowLayout {
                    Layout.fillWidth: true; spacing: 6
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
                    Layout.fillWidth: true; spacing: 6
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
                        text: "↺"; color: (insp.isOv("chamferAngle") || insp.isOv("borderSize")) ? Theme.signal : Theme.elevated; font.pixelSize: Theme.sizeLg + 2
                        Layout.alignment: Qt.AlignBottom
                        MouseArea { anchors.fill: parent; anchors.margins: -6; enabled: insp.isOv("chamferAngle") || insp.isOv("borderSize")
                                    onClicked: { ShellState.resetModule(insp.mk, "chamferAngle"); ShellState.resetModule(insp.mk, "borderSize") } }
                    }
                }
                Row_ {
                    readonly property var dn: ({ icon: "Icon", compact: "Compact Tag", full: "Full Telemetry" })
                    title: "DENSITY"; value: dn[insp.cur("density") || "compact"]; overridden: insp.isOv("density")
                    parentText: insp.parentTier("density") + " / " + dn[insp.parentVal("density") || "compact"]
                    resetFn: () => ShellState.resetModule(insp.mk, "density")
                    options: ["icon", "compact", "full"].map(v => ({ t: dn[v], apply: () => ShellState.setModule(insp.mk, "density", v) }))
                }
                Row_ {
                    title: "ACCENT COLOR"; value: insp.title(insp.cur("accent") || "signal"); overridden: insp.isOv("accent")
                    parentText: "Theme / Signal"
                    resetFn: () => ShellState.resetModule(insp.mk, "accent")
                    options: ["signal", "nominal", "warning", "text", "muted"].map(v => ({ t: insp.title(v), apply: () => ShellState.setModule(insp.mk, "accent", v) }))
                }
                Row_ {
                    title: "TEXT COLOR"; value: insp.title(insp.cur("textColor") || "inherit"); overridden: insp.isOv("textColor")
                    parentText: "Theme / Auto"
                    resetFn: () => ShellState.resetModule(insp.mk, "textColor")
                    options: ["text", "secondary", "muted", "signal", "nominal", "warning"].map(v => ({ t: insp.title(v), apply: () => ShellState.setModule(insp.mk, "textColor", v) }))
                }
                RowLayout {
                    Layout.fillWidth: true; spacing: 6
                    ParametricSlider {
                        Layout.fillWidth: true
                        label: "BG OPACITY"
                        from: 0; to: 1; step: 0.02
                        value: insp.cur("opacity") !== undefined ? insp.cur("opacity") : 0.92
                        onMoved: v => ShellState.setModule(insp.mk, "opacity", v)
                    }
                    Label {
                        text: "↺"; color: insp.isOv("opacity") ? Theme.signal : Theme.elevated; font.pixelSize: Theme.sizeLg + 2
                        Layout.alignment: Qt.AlignBottom
                        MouseArea { anchors.fill: parent; anchors.margins: -6; enabled: insp.isOv("opacity"); onClicked: ShellState.resetModule(insp.mk, "opacity") }
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    Label { text: "↺ Reset one field to its parent tier"; color: Theme.signal; font.pixelSize: Theme.sizeXs; Layout.fillWidth: true }
                    Label { text: "STASH MODULE"; color: Theme.muted; font.pixelSize: Theme.sizeXs
                            MouseArea { anchors.fill: parent; anchors.margins: -6; onClicked: root.stash(insp.sel) } }
                    Item { Layout.preferredWidth: 16 }
                    Label { text: "CLOSE"; font.pixelSize: Theme.sizeXs
                            MouseArea { anchors.fill: parent; anchors.margins: -6; onClicked: Ui.selected = null } }
                }
                }
            }
        }
    }
}
