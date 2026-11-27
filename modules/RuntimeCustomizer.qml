pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import qs.components

// RuntimeCustomizer — "SYS.CFG // LIVE CUSTOMIZER".
// Organized into 6 focused tabs with collapsible cards:
//   01 BAR & MODS   — bar topology, edge attach, sizing, per-module split/float/flush/notch & inline style editor
//   02 SHAPE        — corners, chamfers, angles, borders, border colors, notch bays
//   03 SURFACE & FX — fill, opacity, blur, HUD level, density, decals, audio visualiser (8 styles)
//   04 THEME & INK  — Matugen source & scheme, HUD background readability, HSL fine-tune, swatches
//   05 HYPRLAND     — window focus overlay, Hyprland window rounding/power/borders/colors/angle, gaps
//   06 HUD WIDGETS  — desktop HUD widget toggles + per-widget frame/accent/border/corner/fill/opacity
Scope {
    id: root
    readonly property string barId: "top"
    readonly property var screenNow: {
        const m = Hyprland.focusedMonitor
        return Quickshell.screens.find(s => m && s.name === m.name) || Quickshell.screens[0]
    }

    readonly property var modNames: ({
        workspaces: "WORKSPACES", clock: "CLOCK", net: "NET", volume: "VOLUME", sysstatus: "SYS.STATUS",
        cpumem: "CPU / MEM", settings: "SETTINGS", cpumeter: "CPU METER", memmeter: "MEM METER",
        audiometer: "AUDIO METER", barcode: "BARCODE", visualizer: "VISUALISER", notifications: "NOTIFICATIONS"
    })
    readonly property var allModKeys: Object.keys(modNames)
    readonly property var activeMods: {
        const b = root.bar()
        const out = []
        for (const sec of ["left", "center", "right"]) {
            for (const k of (b[sec] || [])) out.push({ key: k, section: sec, mk: root.barId + "." + sec + "." + k })
        }
        return out
    }
    readonly property var unusedMods: {
        const b = root.bar()
        return allModKeys.filter(k => ["left", "center", "right"].every(s => (b[s] || []).indexOf(k) < 0))
    }

    // sample spectrum for the visualiser previews: strong bass, a mid bump, airy top
    readonly property var visSample: {
        const out = []
        for (let i = 0; i < 32; i++) {
            const x = i / 31
            out.push(Math.min(1, 0.95 * Math.exp(-x * 5) + 0.45 * Math.exp(-((x - 0.42) * (x - 0.42)) / 0.01)
                               + 0.25 * Math.exp(-((x - 0.75) * (x - 0.75)) / 0.004) + 0.12 * Math.abs(Math.sin(i * 1.7))))
        }
        return out
    }

    // ── helpers ────────────────────────────────────────────────────────────────────────────────────
    function g(key) { return ShellState.barValue(barId, key) }
    function setG(key, v) { ShellState.set("geometry", "global." + key, v) }
    function bar() { return ShellState.bar(barId) }
    function setBar(key, v) { ShellState.set("layout", "bars." + barId + "." + key, v) }

    function addMod(k, sec) {
        const target = sec || "right"
        const arr = (bar()[target] || []).slice()
        if (arr.indexOf(k) < 0) { arr.push(k); setBar(target, arr) }
    }
    function removeMod(k, sec) {
        const arr = (bar()[sec] || []).filter(x => x !== k)
        setBar(sec, arr)
    }
    function moveModSection(k, fromSec, toSec) {
        if (fromSec === toSec) return
        const L = ShellState.clone(ShellState.layout)
        const b = L.bars[barId]
        b[fromSec] = (b[fromSec] || []).filter(x => x !== k)
        const dst = (b[toSec] || []).slice(); dst.push(k); b[toSec] = dst
        const oldK = barId + "." + fromSec + "." + k, newK = barId + "." + toSec + "." + k
        if (L.moduleOverrides && L.moduleOverrides[oldK]) {
            L.moduleOverrides[newK] = L.moduleOverrides[oldK]
            delete L.moduleOverrides[oldK]
        }
        ShellState.layout = L
        ShellState.scheduleSave("layout")
    }

    // risky change → snapshot, apply, start countdown
    property var snapshot: null
    property string riskText: ""
    property int countdown: 0
    function risky(text, apply) {
        if (!snapshot) snapshot = { geometry: ShellState.clone(ShellState.geometry), layout: ShellState.clone(ShellState.layout) }
        apply(); riskText = text; countdown = 10; tick.restart()
    }
    function keep() { snapshot = null; countdown = 0; tick.stop() }
    function revert() {
        if (snapshot) { ShellState.geometry = snapshot.geometry; ShellState.layout = snapshot.layout; ShellState.scheduleSave("geometry"); ShellState.scheduleSave("layout") }
        keep()
    }
    Timer { id: tick; interval: 1000; repeat: true; onTriggered: { root.countdown--; if (root.countdown <= 0) root.revert() } }

    // Hyprland options, debounced (Hypr.setOptions picks Lua eval or classic keyword)
    property var hyprPending: ({})
    function hypr(name, value) { const p = Object.assign({}, hyprPending); p[name] = value; hyprPending = p; hyprTimer.restart() }
    Timer {
        id: hyprTimer; interval: ShellState.saveDebounceMs
        onTriggered: { Hypr.setOptions(root.hyprPending); Hypr.persist(root.hyprPending); root.hyprPending = ({}) }
    }
    property int gapsOut: 12
    property int gapsIn: 6
    property int rounding: 0
    property real roundingPower: 2.0
    property int borderSize: 1
    property string activeBorderRole: ((ShellState.geometry || {}).hyprBorder || {}).active || "auto"
    property string inactiveBorderRole: ((ShellState.geometry || {}).hyprBorder || {}).inactive || "auto"
    property int borderAngle: ((ShellState.geometry || {}).hyprBorder || {}).angle || 0
    property bool presetsOpen: false
    property string expandedModKey: ""

    function applyHyprBorder(which, role, angle) {
        const hb = Object.assign({ active: activeBorderRole, inactive: inactiveBorderRole, angle: borderAngle }, (ShellState.geometry || {}).hyprBorder || {})
        if (which === "active") { hb.active = role; activeBorderRole = role }
        else if (which === "inactive") { hb.inactive = role; inactiveBorderRole = role }
        else if (which === "angle") { hb.angle = angle; borderAngle = angle }
        ShellState.set("geometry", "hyprBorder", hb)

        const key = which === "inactive" ? "general:col:inactive_border" : "general:col:active_border"
        const r = which === "inactive" ? hb.inactive : hb.active
        if (r === "auto") {
            Hypr.persist({ [key]: undefined })
            if (Hypr.lua) {
                Quickshell.execDetached(["hyprctl", "eval", 'pcall(dofile, os.getenv("HOME") .. "/.config/hypr/chameleon-colors.lua")'])
            }
            return
        }
        let val = "rgba(00000000)"
        if (r !== "none") {
            const c1 = Theme.namedColor(r, Theme.signal)
            const a1 = which === "inactive" ? 0.35 : 0.93
            if (which !== "inactive" && hb.angle > 0) {
                const c2 = Theme.hairline
                val = Hypr.colorRgba(c1, a1) + " " + Hypr.colorRgba(c2, 0.55) + " " + Math.round(hb.angle) + "deg"
            } else {
                val = Hypr.colorRgba(c1, a1)
            }
        }
        hypr(key, val)
    }

    Process {
        running: true
        command: ["sh", "-c", "hyprctl getoption general:gaps_out -j; echo; hyprctl getoption general:gaps_in -j; echo; hyprctl getoption decoration:rounding -j; echo; hyprctl getoption general:border_size -j; echo; hyprctl getoption decoration:rounding_power -j"]
        stdout: StdioCollector {
            onStreamFinished: {
                const parts = text.split(/\n(?=\{)/)
                const num = o => { try { const j = JSON.parse(o); if (j.int !== undefined) return j.int; if (j.float !== undefined) return j.float; const c = String(j.css || j.custom || "").trim().split(/\s+/)[0]; return parseFloat(c) || 0 } catch (e) { return 0 } }
                if (parts.length >= 3) { root.gapsOut = Math.round(num(parts[0])); root.gapsIn = Math.round(num(parts[1])); root.rounding = Math.round(num(parts[2])) }
                if (parts.length >= 4) root.borderSize = Math.round(num(parts[3]))
                if (parts.length >= 5) root.roundingPower = Math.max(1.5, Math.min(6.0, num(parts[4]) || 2.0))
            }
        }
    }

    IpcHandler {
        target: "cfg"
        function toggle(): void { Ui.settingsOpen = !Ui.settingsOpen }
        function open(tab: string): void { if (tab) Ui.settingsTab = tab; Ui.settingsOpen = true }
        function close(): void { Ui.settingsOpen = false }
    }

    // ── small building blocks ──────────────────────────────────────────────────────────────────────
    component Label: Text {
        color: Theme.text; font.family: Theme.font; font.features: Theme.fontFeatures
        font.pixelSize: Theme.sizeSm; font.weight: Font.Bold; font.letterSpacing: 0.8
    }
    component Choice: Rectangle {
        id: ch
        property string text: ""
        property bool active: false
        signal picked()
        Layout.fillWidth: true; implicitHeight: 19
        color: active ? Theme.signal : (m.containsMouse ? Theme.elevated : Theme.base)
        border.width: active ? 0 : 1; border.color: Theme.hairline
        Label { anchors.centerIn: parent; text: ch.text; color: ch.active ? Theme.base : Theme.muted; font.pixelSize: Theme.sizeXs }
        MouseArea { id: m; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ch.picked() }
    }
    component Picker: RowLayout {
        id: pk
        property var options: []          // [{ v, t }]
        property var current
        signal chose(var v)
        Layout.fillWidth: true; spacing: 3
        Repeater {
            model: pk.options
            Choice { required property var modelData; text: modelData.t; active: pk.current === modelData.v; onPicked: pk.chose(modelData.v) }
        }
    }
    component Slider: ParametricSlider { Layout.fillWidth: true }

    // Clean collapsible section card
    component Card: Rectangle {
        id: card
        property string title: ""
        property string badge: ""
        property bool open: true
        default property alias body: cardBody.data
        Layout.fillWidth: true
        implicitHeight: headerBar.height + (open ? cardBody.implicitHeight + 14 : 0)
        color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.55)
        border.width: 1; border.color: Theme.hairline

        Rectangle {
            id: headerBar
            width: parent.width; height: 22
            color: hm.containsMouse ? Theme.elevated : Theme.base
            RowLayout {
                anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8; spacing: 6
                Label { text: card.open ? "▾" : "▸"; color: Theme.signal; font.pixelSize: Theme.sizeXs }
                Label { text: card.title; color: Theme.signal; font.pixelSize: Theme.sizeXs; Layout.fillWidth: true }
                Label { visible: card.badge.length > 0; text: card.badge; color: Theme.muted; font.pixelSize: Theme.sizeXs }
            }
            MouseArea { id: hm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: card.open = !card.open }
        }
        ColumnLayout {
            id: cardBody
            visible: card.open
            x: 8; y: headerBar.height + 7
            width: parent.width - 16
            spacing: 7
        }
    }

    // ── the panel ──────────────────────────────────────────────────────────────────────────────────
    PanelWindow {
        id: panel
        visible: Ui.settingsOpen
        screen: root.screenNow
        anchors { top: true; left: true; bottom: true }
        margins { top: ShellState.topBarReservedHeight + 6; left: 8; bottom: ShellState.bottomBarReservedHeight + 6 }
        implicitWidth: 416
        exclusiveZone: 0
        color: "transparent"
        WlrLayershell.namespace: "chameleon-cfg"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

        AdaptiveContainer {
            id: chassis
            barId: root.barId
            width: parent.width
            height: Math.min(parent.height, content.implicitHeight + 24)
            chamfer: Math.min(ShellState.barValue(root.barId, "chamferSize") || 0, 16)
            panelOpacity: 0.97
            fillMode: "solid"
            focus: true
            Keys.onEscapePressed: Ui.settingsOpen = false

            Flickable {
                id: flick
                anchors.fill: parent; anchors.margins: 12
                contentWidth: width
                contentHeight: content.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                flickableDirection: Flickable.VerticalFlick

                ColumnLayout {
                    id: content
                    width: flick.width
                    spacing: 7

                    // ── Header + Live Edit shortcut ──
                    RowLayout {
                        Layout.fillWidth: true; spacing: 6
                        ColumnLayout {
                            Layout.fillWidth: true; spacing: 1
                            Label { text: "SYS.CFG // LIVE CUSTOMIZER"; font.pixelSize: Theme.sizeLg }
                            Label { text: "TOP-BAR  ·  " + (root.bar().shape || "islands").toUpperCase() + "  ·  " + (root.bar().attach || (root.bar().shape === "full" ? "flush" : "floating")).toUpperCase(); color: Theme.muted; font.pixelSize: Theme.sizeXs }
                        }
                        Choice {
                            text: Ui.editMode ? ":: EDITING" : ":: EDIT BAR"
                            active: Ui.editMode
                            Layout.fillWidth: false; implicitWidth: 84; implicitHeight: 20
                            onPicked: Ui.editMode = !Ui.editMode
                        }
                        Label { text: "✕"; color: Theme.muted; font.pixelSize: Theme.sizeMd
                                MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: Ui.settingsOpen = false } }
                    }
                    HazardBar { Layout.fillWidth: true; implicitHeight: 3; variant: "signal"; intensity: 0.9
                                visible: (ShellState.barValue(root.barId, "chamferSize") || 0) > 0 }

                    // ── 6 Focused Tabs (3x2) ──
                    GridLayout {
                        Layout.fillWidth: true; columns: 3; rowSpacing: 3; columnSpacing: 3
                        Repeater {
                            model: [
                                { v: "modules",  t: "01 BAR & MODS" },
                                { v: "geometry", t: "02 SHAPE" },
                                { v: "decals",   t: "03 SURFACE" },
                                { v: "theme",    t: "04 THEME" },
                                { v: "hyprland", t: "05 HYPRLAND" },
                                { v: "hud",      t: "06 HUD CARDS" }
                            ]
                            Choice { required property var modelData; text: modelData.t; implicitHeight: 21
                                     active: Ui.settingsTab === modelData.v; onPicked: Ui.settingsTab = modelData.v }
                        }
                    }

                    // ── Collapsible Presets Bar (keeps main tabs uncluttered) ──
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 20 + (root.presetsOpen ? presetGrid.implicitHeight + 8 : 0)
                        color: Theme.base; border.width: 1; border.color: Theme.hairline
                        Item {
                            width: parent.width; height: 20
                            RowLayout {
                                x: 8; width: parent.width - 16; height: 20
                                Label { text: (root.presetsOpen ? "▾ " : "▸ ") + "PRESETS"; color: Theme.muted; font.pixelSize: Theme.sizeXs; Layout.fillWidth: true }
                                Label { text: "9 SHELL PROFILES"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
                            }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.presetsOpen = !root.presetsOpen }
                        }
                        GridLayout {
                            id: presetGrid
                            visible: root.presetsOpen
                            x: 6; y: 24; width: parent.width - 12
                            columns: 3; rowSpacing: 3; columnSpacing: 3
                            Repeater {
                                model: [
                                    { v: "minimal-islands", t: "MINIMAL" }, { v: "cyber-cockpit", t: "COCKPIT" }, { v: "glass-pills", t: "GLASS PILLS" },
                                    { v: "brutalist", t: "BRUTALIST" }, { v: "hud-max", t: "HUD MAX" }, { v: "whisper-minimal", t: "WHISPER" },
                                    { v: "rounded-islands", t: "ROUNDED" }, { v: "tactical-cockpit", t: "TACTICAL" }, { v: "monochrome-wireframe", t: "MONO" }
                                ]
                                Choice { required property var modelData; text: modelData.t; onPicked: ShellState.applyPreset(modelData.v) }
                            }
                        }
                    }

                    // ══════════════════════════════════════════════════════════════════════════════
                    // TAB 01: BAR & MODULES (Topology + Split/Float/Flush/Notch Per-Module Control)
                    // ══════════════════════════════════════════════════════════════════════════════
                    ColumnLayout {
                        visible: Ui.settingsTab === "modules"; Layout.fillWidth: true; spacing: 7

                        Card {
                            title: "BAR TOPOLOGY & EDGE"
                            badge: (root.bar().shape || "islands").toUpperCase()
                            Label { text: "FRAME MODE"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
                            Picker {
                                options: [ { v: "frameless", t: "RAW" }, { v: "islands", t: "ISLANDS" }, { v: "pill", t: "PILL" },
                                           { v: "notch", t: "NOTCH" }, { v: "full", t: "FULL" } ]
                                current: root.bar().shape
                                onChose: v => {
                                    if (v === "notch" && !(root.bar().notches || []).length)
                                        root.setBar("notches", [{ edge: "bottom", pos: 0.5, width: 300, depth: 28, slope: 28, radius: 0 }])
                                    root.setBar("shape", v)
                                }
                            }
                            Label { text: "EDGE ATTACHMENT"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
                            Picker {
                                options: [ { v: "floating", t: "FLOATING" }, { v: "flush", t: "FLUSH EDGE" }, { v: "center-flush", t: "CENTER NOTCH" } ]
                                current: root.bar().attach || (root.bar().shape === "full" ? "flush" : "floating")
                                onChose: v => root.setBar("attach", v)
                            }
                            RowLayout {
                                Layout.fillWidth: true; spacing: 8
                                Slider { label: "HEIGHT"; from: 22; to: 46; step: 1; unit: "px"; displayScale: 1; value: root.bar().height || 30; onMoved: v => root.setBar("height", v) }
                                Slider { label: "OUTER GAP"; from: 0; to: 24; step: 1; unit: "px"; displayScale: 1; value: root.bar().gapsOut !== undefined ? root.bar().gapsOut : 6; onMoved: v => root.setBar("gapsOut", v) }
                                Slider { label: "SPLIT GAP"; from: 2; to: 24; step: 1; unit: "px"; displayScale: 1; value: root.bar().islandGap !== undefined ? root.bar().islandGap : 8; onMoved: v => root.setBar("islandGap", v) }
                            }
                            RowLayout {
                                Layout.fillWidth: true
                                Label { text: "TOP BAR VISIBLE"; Layout.fillWidth: true }
                                TacticalToggle {
                                    label: ""; checked: root.bar().enabled !== false
                                    onToggled: on => {
                                        const botOff = (ShellState.bar("bottom").mode || "off") === "off"
                                        if (!on && botOff) root.risky("Both top & bottom bars disabled", () => root.setBar("enabled", false))
                                        else root.setBar("enabled", on)
                                    }
                                }
                            }
                            RowLayout {
                                Layout.fillWidth: true
                                Label { text: "EXCLUSIVE ZONE"; Layout.fillWidth: true }
                                TacticalToggle {
                                    label: ""; checked: root.bar().exclusiveZone !== false
                                    onToggled: on => on ? root.setBar("exclusiveZone", true)
                                                        : root.risky("Exclusive zone disabled", () => root.setBar("exclusiveZone", false))
                                }
                            }
                        }

                        Card {
                            title: "BOTTOM BAR (DUAL-EDGE)"
                            badge: (ShellState.bar("bottom").mode || "off").toUpperCase()
                            Label { text: "BOTTOM BAR MODE"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
                            Picker {
                                options: [ { v: "off", t: "OFF" }, { v: "ruler", t: "RULER" }, { v: "islands", t: "ISLANDS" }, { v: "dock", t: "DOCK" }, { v: "notched", t: "NOTCH" } ]
                                current: ShellState.bar("bottom").mode || "off"
                                onChose: v => {
                                    if (v === "off" && root.bar().enabled === false) {
                                        root.risky("Both top & bottom bars disabled", () => ShellState.set("layout", "bars.bottom.mode", "off"))
                                    } else {
                                        ShellState.set("layout", "bars.bottom.mode", v)
                                    }
                                }
                            }
                            Label { visible: (ShellState.bar("bottom").mode || "off") !== "off" && (ShellState.bar("bottom").mode || "off") !== "ruler"; text: "EDGE ATTACHMENT"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
                            Picker {
                                visible: (ShellState.bar("bottom").mode || "off") !== "off" && (ShellState.bar("bottom").mode || "off") !== "ruler"
                                options: [ { v: "floating", t: "FLOATING" }, { v: "flush", t: "FLUSH EDGE" }, { v: "center-flush", t: "CENTER NOTCH" } ]
                                current: ShellState.bar("bottom").attach || "flush"
                                onChose: v => ShellState.set("layout", "bars.bottom.attach", v)
                            }
                            RowLayout {
                                visible: (ShellState.bar("bottom").mode || "off") !== "off"
                                Layout.fillWidth: true; spacing: 8
                                Slider {
                                    label: "HEIGHT"; from: 18; to: 46; step: 1; unit: "px"; displayScale: 1
                                    value: Number(ShellState.bar("bottom").height) || 22
                                    onMoved: v => ShellState.set("layout", "bars.bottom.height", v)
                                }
                                Slider {
                                    label: "OUTER GAP"; from: 0; to: 24; step: 1; unit: "px"; displayScale: 1
                                    value: ShellState.bar("bottom").gapsOut !== undefined ? Number(ShellState.bar("bottom").gapsOut) : 6
                                    onMoved: v => ShellState.set("layout", "bars.bottom.gapsOut", v)
                                }
                            }
                        }

                        Card {
                            title: "INDIVIDUAL MODULES & SPLIT ISLANDS"
                            badge: root.activeMods.length + " ACTIVE"

                            RowLayout {
                                Layout.fillWidth: true; spacing: 4
                                Choice { text: ":: LIVE DRAG"; active: Ui.editMode; onPicked: Ui.editMode = !Ui.editMode }
                                Choice { text: "SPLIT ALL"; onPicked: ShellState.splitAllModules(root.barId, true) }
                                Choice { text: "MERGE ALL"; onPicked: ShellState.splitAllModules(root.barId, false) }
                            }
                            Label {
                                text: "Split any module into its own independent island — float, flush, or notch it with its own visual style."
                                color: Theme.muted; font.pixelSize: Theme.sizeXs; font.weight: Font.Medium; wrapMode: Text.Wrap; Layout.fillWidth: true
                            }

                            Repeater {
                                model: root.activeMods
                                ColumnLayout {
                                    id: mrow
                                    required property var modelData
                                    readonly property string mk: modelData.mk
                                    readonly property var ov: (ShellState.layout.moduleOverrides || {})[mk] || {}
                                    readonly property bool isSplit: ov.split === true || Boolean(ov.attach && ov.attach !== "inherit")
                                    readonly property string curAttach: ov.attach || "inherit"
                                    readonly property bool hasOv: Object.keys(ov).length > 0
                                    readonly property bool expanded: root.expandedModKey === mk
                                    Layout.fillWidth: true; spacing: 4

                                    RowLayout {
                                        Layout.fillWidth: true; spacing: 3
                                        Rectangle {
                                            width: 15; height: 17; color: Theme.base; border.width: 1; border.color: Theme.hairline
                                            Label { anchors.centerIn: parent; text: mrow.modelData.section.charAt(0).toUpperCase(); color: Theme.signal; font.pixelSize: Theme.sizeXs }
                                        }
                                        Label {
                                            text: (root.modNames[mrow.modelData.key] || mrow.modelData.key.toUpperCase()) + (mrow.hasOv ? "*" : "")
                                            color: mrow.isSplit ? Theme.text : Theme.textSecondary
                                            font.pixelSize: Theme.sizeXs; Layout.fillWidth: true; elide: Text.ElideRight
                                        }
                                        Choice {
                                            text: "SPLIT"; active: mrow.isSplit
                                            Layout.fillWidth: false; implicitWidth: 40; implicitHeight: 17
                                            onPicked: mrow.isSplit
                                                ? ShellState.setModuleMany(mrow.mk, { split: undefined, attach: undefined })
                                                : ShellState.setModuleMany(mrow.mk, { split: true })
                                        }
                                        Choice {
                                            text: "FLT"; active: mrow.curAttach === "floating"
                                            Layout.fillWidth: false; implicitWidth: 28; implicitHeight: 17
                                            onPicked: ShellState.setModuleMany(mrow.mk, { split: true, attach: "floating" })
                                        }
                                        Choice {
                                            text: "FLS"; active: mrow.curAttach === "flush"
                                            Layout.fillWidth: false; implicitWidth: 28; implicitHeight: 17
                                            onPicked: ShellState.setModuleMany(mrow.mk, { split: true, attach: "flush" })
                                        }
                                        Choice {
                                            text: "NTC"; active: mrow.curAttach === "notch"
                                            Layout.fillWidth: false; implicitWidth: 28; implicitHeight: 17
                                            onPicked: ShellState.setModuleMany(mrow.mk, { split: true, attach: "notch" })
                                        }
                                        Choice {
                                            text: mrow.expanded ? "▴" : "✎"; active: mrow.expanded
                                            Layout.fillWidth: false; implicitWidth: 22; implicitHeight: 17
                                            onPicked: root.expandedModKey = mrow.expanded ? "" : mrow.mk
                                        }
                                    }

                                    // Inline full module customizer
                                    Rectangle {
                                        visible: mrow.expanded
                                        Layout.fillWidth: true
                                        implicitHeight: mEditCol.implicitHeight + 12
                                        color: Theme.base; border.width: 1; border.color: Theme.signal
                                        ColumnLayout {
                                            id: mEditCol
                                            x: 7; y: 6; width: parent.width - 14; spacing: 5

                                            Label { text: "QUICK LOOK"; color: Theme.signal; font.pixelSize: Theme.sizeXs }
                                            RowLayout {
                                                Layout.fillWidth: true; spacing: 3
                                                Choice { text: "GLASS"; onPicked: ShellState.setModuleMany(mrow.mk, { split: true, attach: "floating", fill: "glass", border: "hairline", cornerRadius: 999, chamferSize: 0 }) }
                                                Choice { text: "NOTCH"; onPicked: ShellState.setModuleMany(mrow.mk, { split: true, attach: "notch", fill: "solid", border: "accent", cornerRadius: 0, chamferSize: 12 }) }
                                                Choice { text: "COCKPIT"; onPicked: ShellState.setModuleMany(mrow.mk, { split: true, attach: "floating", fill: "solid", border: "double-bevel", cornerRadius: 0, chamferSize: 10 }) }
                                                Choice { text: "BRACK"; onPicked: ShellState.setModuleMany(mrow.mk, { split: true, attach: "floating", fill: "none", border: "brackets", cornerRadius: 0, chamferSize: 4 }) }
                                                Choice { text: "RAW"; onPicked: ShellState.setModuleMany(mrow.mk, { split: true, attach: "floating", fill: "none", border: "none" }) }
                                            }
                                            Label { text: "SHAPE OVERRIDE"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
                                            Picker {
                                                options: [ { v: "", t: "AUTO" }, { v: "pill", t: "PILL" }, { v: "chamfer", t: "CHAMF" }, { v: "square", t: "SQR" }, { v: "parallelogram", t: "SLANT" } ]
                                                current: mrow.ov.shapeOverride || ""
                                                onChose: v => ShellState.setModule(mrow.mk, "shapeOverride", v || undefined)
                                            }
                                            Label { text: "FILL"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
                                            Picker {
                                                options: [ { v: "", t: "AUTO" }, { v: "solid", t: "SOLID" }, { v: "glass", t: "GLASS" }, { v: "tinted", t: "TINT" }, { v: "none", t: "NONE" } ]
                                                current: mrow.ov.fill || ""
                                                onChose: v => ShellState.setModule(mrow.mk, "fill", v || undefined)
                                            }
                                            Label { text: "BORDER"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
                                            Picker {
                                                options: [ { v: "", t: "AUTO" }, { v: "hairline", t: "HAIR" }, { v: "double-bevel", t: "BEVEL" }, { v: "brackets", t: "BRACK" }, { v: "stepped", t: "STEP" }, { v: "accent", t: "ACC" }, { v: "none", t: "NONE" } ]
                                                current: mrow.ov.border || ""
                                                onChose: v => ShellState.setModule(mrow.mk, "border", v || undefined)
                                            }
                                            Label { text: "ACCENT / BORDER COLOR"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
                                            Picker {
                                                options: [ { v: "", t: "AUTO" }, { v: "signal", t: "SIG" }, { v: "nominal", t: "NOM" }, { v: "warning", t: "WARN" }, { v: "text", t: "TEXT" }, { v: "muted", t: "MUTE" } ]
                                                current: mrow.ov.accent || ""
                                                onChose: v => ShellState.setModule(mrow.mk, "accent", v || undefined)
                                            }
                                            Picker {
                                                options: [ { v: "", t: "B:AUTO" }, { v: "hairline", t: "B:HAIR" }, { v: "signal", t: "B:SIG" }, { v: "nominal", t: "B:NOM" }, { v: "warning", t: "B:WARN" }, { v: "text", t: "B:TXT" } ]
                                                current: mrow.ov.borderColor || ""
                                                onChose: v => ShellState.setModule(mrow.mk, "borderColor", v || undefined)
                                            }
                                            Label { text: "TEXT COLOR & DENSITY"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
                                            Picker {
                                                options: [ { v: "", t: "AUTO" }, { v: "text", t: "TXT" }, { v: "muted", t: "MUTE" }, { v: "signal", t: "SIG" }, { v: "nominal", t: "NOM" }, { v: "warning", t: "WARN" } ]
                                                current: mrow.ov.textColor || ""
                                                onChose: v => ShellState.setModule(mrow.mk, "textColor", v || undefined)
                                            }
                                            Picker {
                                                options: [ { v: "", t: "AUTO" }, { v: "icon", t: "ICON" }, { v: "compact", t: "COMPACT" }, { v: "full", t: "FULL" } ]
                                                current: mrow.ov.density || ""
                                                onChose: v => ShellState.setModule(mrow.mk, "density", v || undefined)
                                            }
                                            RowLayout {
                                                Layout.fillWidth: true; spacing: 8
                                                Slider { label: "RADIUS"; from: 0; to: 32; step: 1; unit: "px"; displayScale: 1
                                                         value: mrow.ov.cornerRadius !== undefined ? Number(mrow.ov.cornerRadius) : (root.g("cornerRadius") || 0)
                                                         onMoved: v => ShellState.setModule(mrow.mk, "cornerRadius", v) }
                                                Slider { label: "CHAMFER"; from: 0; to: 24; step: 1; unit: "px"; displayScale: 1
                                                         value: mrow.ov.chamferSize !== undefined ? Number(mrow.ov.chamferSize) : (root.g("chamferSize") || 0)
                                                         onMoved: v => ShellState.setModule(mrow.mk, "chamferSize", v) }
                                            }
                                            RowLayout {
                                                Layout.fillWidth: true; spacing: 8
                                                Slider { label: "ANGLE"; from: 15; to: 75; step: 1; unit: "°"; displayScale: 1
                                                         value: mrow.ov.chamferAngle !== undefined ? Number(mrow.ov.chamferAngle) : (root.g("chamferAngle") || 45)
                                                         onMoved: v => ShellState.setModule(mrow.mk, "chamferAngle", v) }
                                                Slider { label: "BORDER"; from: 0; to: 4; step: 1; unit: "px"; displayScale: 1
                                                         value: mrow.ov.borderSize !== undefined ? Number(mrow.ov.borderSize) : (root.g("borderSize") !== undefined ? root.g("borderSize") : 1)
                                                         onMoved: v => ShellState.setModule(mrow.mk, "borderSize", v) }
                                            }
                                            RowLayout {
                                                Layout.fillWidth: true; spacing: 8
                                                Slider { label: "OPACITY"; from: 0; to: 1
                                                         value: mrow.ov.opacity !== undefined ? Number(mrow.ov.opacity) : (root.g("opacity") || 0.92)
                                                         onMoved: v => ShellState.setModule(mrow.mk, "opacity", v) }
                                                Slider { label: "PADDING"; from: 4; to: 24; step: 1; unit: "px"; displayScale: 1
                                                         value: mrow.ov.padX !== undefined ? Number(mrow.ov.padX) : 10
                                                         onMoved: v => ShellState.setModule(mrow.mk, "padX", v) }
                                            }
                                            RowLayout {
                                                Layout.fillWidth: true; spacing: 4
                                                Label { text: "MOVE"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
                                                Choice { text: "LEFT"; active: mrow.modelData.section === "left"; onPicked: { root.expandedModKey = root.barId + ".left." + mrow.modelData.key; root.moveModSection(mrow.modelData.key, mrow.modelData.section, "left") } }
                                                Choice { text: "CENTER"; active: mrow.modelData.section === "center"; onPicked: { root.expandedModKey = root.barId + ".center." + mrow.modelData.key; root.moveModSection(mrow.modelData.key, mrow.modelData.section, "center") } }
                                                Choice { text: "RIGHT"; active: mrow.modelData.section === "right"; onPicked: { root.expandedModKey = root.barId + ".right." + mrow.modelData.key; root.moveModSection(mrow.modelData.key, mrow.modelData.section, "right") } }
                                            }
                                            RowLayout {
                                                Layout.fillWidth: true; spacing: 4
                                                Choice { visible: mrow.hasOv; text: "↺ RESET MODULE"; onPicked: ShellState.clearModule(mrow.mk) }
                                                Choice { text: "HIDE / STASH"; onPicked: { root.expandedModKey = ""; root.removeMod(mrow.modelData.key, mrow.modelData.section) } }
                                            }
                                        }
                                    }
                                }
                            }

                            // Add hidden/unused modules
                            Rectangle { visible: root.unusedMods.length > 0; Layout.fillWidth: true; height: 1; color: Theme.hairline }
                            Label { visible: root.unusedMods.length > 0; text: "+ ADD MODULE TO BAR"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
                            Flow {
                                visible: root.unusedMods.length > 0
                                Layout.fillWidth: true; spacing: 4
                                Repeater {
                                    model: root.unusedMods
                                    Rectangle {
                                        id: uChip
                                        required property string modelData
                                        width: uTxt.implicitWidth + 12; height: 18
                                        color: um.containsMouse ? Theme.signal : Theme.base; border.width: 1; border.color: Theme.hairline
                                        Label { id: uTxt; anchors.centerIn: parent; text: "+ " + (root.modNames[uChip.modelData] || uChip.modelData.toUpperCase()); color: um.containsMouse ? Theme.base : Theme.text; font.pixelSize: Theme.sizeXs }
                                        MouseArea { id: um; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.addMod(uChip.modelData, "right") }
                                    }
                                }
                            }
                        }
                    }

                    // ══════════════════════════════════════════════════════════════════════════════
                    // TAB 02: SHAPE & BORDERS
                    // ══════════════════════════════════════════════════════════════════════════════
                    ColumnLayout {
                        visible: Ui.settingsTab === "geometry"; Layout.fillWidth: true; spacing: 7

                        Card {
                            title: "CORNERS & CHAMFERS"
                            badge: { const r = root.g("cornerRadius") || 0, c = root.g("chamferSize") || 0; return c > 0 && r > 0 ? "FILLET" : c > 0 ? "CHAMFER " + c : r >= 99 ? "PILL" : "R" + r }
                            Picker {
                                options: [ { v: "square", t: "SQUARE" }, { v: "soft", t: "SOFT 8" }, { v: "pill", t: "PILL" }, { v: "chamfer", t: "CHAMFER" }, { v: "fillet", t: "FILLET" } ]
                                current: { const r = root.g("cornerRadius") || 0, c = root.g("chamferSize") || 0
                                           return c > 0 && r > 0 ? "fillet" : c > 0 ? "chamfer" : r >= 99 ? "pill" : r > 0 ? "soft" : "square" }
                                onChose: v => {
                                    const m = { square: [0, 0], soft: [8, 0], pill: [999, 0], chamfer: [0, 14], fillet: [6, 14] }[v]
                                    root.setG("cornerRadius", m[0]); root.setG("chamferSize", m[1])
                                }
                            }
                            RowLayout {
                                Layout.fillWidth: true; spacing: 8
                                Slider { label: "CORNER RADIUS"; to: 32; step: 1; unit: "px"; displayScale: 1; value: root.g("cornerRadius") || 0; onMoved: v => root.setG("cornerRadius", v) }
                                Slider { label: "CHAMFER CUT"; to: 32; step: 1; unit: "px"; displayScale: 1; value: root.g("chamferSize") || 0; onMoved: v => root.setG("chamferSize", v) }
                            }
                            Slider { label: "CORNER ANGLE"; from: 15; to: 75; step: 1; unit: "°"; displayScale: 1; value: root.g("chamferAngle") || 45; onMoved: v => root.setG("chamferAngle", v) }
                        }

                        Card {
                            title: "BORDERS & STROKES"
                            badge: (root.g("border") || "hairline").toUpperCase() + " · " + (root.g("borderSize") !== undefined ? root.g("borderSize") : 1) + "PX"
                            Label { text: "BORDER STYLE"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
                            Picker {
                                options: [ { v: "hairline", t: "HAIRLINE" }, { v: "double-bevel", t: "BEVEL" }, { v: "brackets", t: "BRACKETS" }, { v: "stepped", t: "STEPPED" } ]
                                current: root.g("border"); onChose: v => root.setG("border", v)
                            }
                            Picker {
                                options: [ { v: "accent", t: "ACCENT" }, { v: "glow", t: "GLOW" }, { v: "dashed", t: "DASHED" }, { v: "none", t: "NONE" } ]
                                current: root.g("border"); onChose: v => root.setG("border", v)
                            }
                            Label { text: "BORDER COLOR"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
                            Picker {
                                options: [ { v: "", t: "AUTO" }, { v: "hairline", t: "HAIR" }, { v: "signal", t: "SIG" },
                                           { v: "nominal", t: "NOM" }, { v: "warning", t: "WARN" }, { v: "text", t: "TEXT" }, { v: "muted", t: "MUTE" } ]
                                current: root.g("borderColor") || ""
                                onChose: v => root.setG("borderColor", v)
                            }
                            Slider { label: "BORDER SIZE"; from: 0; to: 4; step: 1; unit: "px"; displayScale: 1; value: root.g("borderSize") !== undefined ? root.g("borderSize") : 1; onMoved: v => root.setG("borderSize", v) }
                        }

                        Card {
                            visible: root.bar().shape === "notch"
                            title: "NOTCH BAYS"
                            badge: (root.bar().notches || []).length + " BAYS"
                            RowLayout {
                                Layout.fillWidth: true
                                Label { text: "COUNT"; color: Theme.muted; font.pixelSize: Theme.sizeXs; Layout.fillWidth: true }
                                Choice { text: "−"; Layout.fillWidth: false; implicitWidth: 26
                                         onPicked: root.setBar("notches", (root.bar().notches || []).slice(0, -1)) }
                                Label { text: (root.bar().notches || []).length; font.pixelSize: Theme.sizeLg; Layout.preferredWidth: 30; horizontalAlignment: Text.AlignHCenter }
                                Choice { text: "+"; Layout.fillWidth: false; implicitWidth: 26
                                         onPicked: { const n = (root.bar().notches || []).slice(); if (n.length < 4) { n.push({ edge: "bottom", pos: [0.5, 0.82, 0.18, 0.66][n.length], width: 260, depth: 24, slope: 24, radius: 0 }); root.setBar("notches", n) } } }
                            }
                            Repeater {
                                model: (root.bar().notches || []).length
                                Rectangle {
                                    id: nrow
                                    required property int index
                                    readonly property var modelData: (root.bar().notches || [])[index] || ({ pos: 0.5, width: 0, depth: 0 })
                                    function upd(k, v) { const n = ShellState.clone(root.bar().notches); n[index][k] = v; if (k === "depth") n[index].slope = v; root.setBar("notches", n) }
                                    Layout.fillWidth: true; implicitHeight: ncol.implicitHeight + 8
                                    color: Theme.base; border.width: 1; border.color: Theme.hairline
                                    ColumnLayout {
                                        id: ncol; x: 6; y: 4; width: parent.width - 12; spacing: 3
                                        Label { text: String(nrow.index + 1).padStart(2, "0") + "  " + Math.round(nrow.modelData.pos * 100) + "%  ·  " + nrow.modelData.width + "×" + nrow.modelData.depth + "  r" + (nrow.modelData.radius || 0) }
                                        RowLayout {
                                            Layout.fillWidth: true; spacing: 6
                                            Slider { showHeader: false; from: 0.05; to: 0.95; value: nrow.modelData.pos; onMoved: v => nrow.upd("pos", v) }
                                            Slider { showHeader: false; from: 80; to: 600; step: 4; value: nrow.modelData.width; onMoved: v => nrow.upd("width", v) }
                                            Slider { showHeader: false; from: 8; to: 48; step: 1; value: nrow.modelData.depth; onMoved: v => nrow.upd("depth", v) }
                                            Slider { showHeader: false; from: 0; to: 20; step: 1; value: nrow.modelData.radius || 0; onMoved: v => nrow.upd("radius", v) }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // ══════════════════════════════════════════════════════════════════════════════
                    // TAB 03: SURFACE & FX (+ AUDIO VISUALISER)
                    // ══════════════════════════════════════════════════════════════════════════════
                    ColumnLayout {
                        visible: Ui.settingsTab === "decals"; Layout.fillWidth: true; spacing: 7

                        Card {
                            title: "FILL, OPACITY & BLUR"
                            badge: (root.g("fill") || "solid").toUpperCase()
                            Picker { options: [ { v: "solid", t: "SOLID" }, { v: "glass", t: "GLASS" }, { v: "gradient", t: "GRADIENT" }, { v: "tinted", t: "TINTED" }, { v: "none", t: "NONE" } ]
                                     current: root.g("fill"); onChose: v => root.setG("fill", v) }
                            RowLayout {
                                Layout.fillWidth: true; spacing: 8
                                Slider { label: "PANEL OPACITY"; from: 0; to: 1; value: root.g("opacity") || 0.92
                                         onMoved: v => v < 0.15 ? root.risky("Panel opacity below 15%", () => root.setG("opacity", v)) : root.setG("opacity", v) }
                                Slider { label: "BLUR STRENGTH"; to: 32; step: 1; unit: "px"; displayScale: 1; value: root.g("blur") || 0; onMoved: v => root.setG("blur", v) }
                            }
                            RowLayout {
                                Layout.fillWidth: true
                                TacticalToggle { label: "REAL BLUR"; checked: Hypr.blurEnabled; onToggled: on => Hypr.setBlur(on) }
                                Label { Layout.fillWidth: true; wrapMode: Text.Wrap; color: Theme.muted; font.pixelSize: Theme.sizeXs; font.weight: Font.Medium
                                        text: "Hyprland compositor blur behind glass surfaces." }
                            }
                        }

                        Card {
                            title: "HUD OVERLAYS & DENSITY"
                            Label { text: "HUD LEVEL"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
                            Picker { options: [ { v: "off", t: "OFF" }, { v: "edges", t: "DESKTOP DECALS" }, { v: "max", t: "MAX HUD" } ]
                                     current: root.g("hud") === "max" ? "max" : root.g("decals") === true ? "edges" : "off"
                                     onChose: v => { root.setG("decals", v !== "off"); root.setG("hud", v === "max" ? "max" : "off") } }
                            Label { text: "BAR DENSITY"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
                            Picker { options: [ { v: "icon", t: "ICON" }, { v: "compact", t: "COMPACT" }, { v: "full", t: "FULL" } ]
                                     current: root.g("density"); onChose: v => root.setG("density", v) }
                            RowLayout {
                                Layout.fillWidth: true; spacing: 8
                                TacticalToggle { label: "GRIDS & STAMPS"; checked: root.g("decals") === true; onToggled: on => root.setG("decals", on) }
                                Slider { label: "HAZARD"; value: root.g("hazardIntensity") !== undefined ? root.g("hazardIntensity") : 1; onMoved: v => root.setG("hazardIntensity", v) }
                            }
                        }

                        Card {
                            title: "EDITABLE DECALS & STAMPS"
                            badge: ((ShellState.decals || {}).stampStyle || "code128").toUpperCase()
                            open: root.g("decals") === true
                            Label { text: "DECAL LAYERS"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
                            GridLayout {
                                Layout.fillWidth: true; columns: 4; rowSpacing: 3; columnSpacing: 3
                                Repeater {
                                    model: [
                                        { k: "showGrid", t: "GRID" }, { k: "showCrosshairs", t: "CROSS" }, { k: "showRuler", t: "RULER" }, { k: "showTopLeft", t: "TL" },
                                        { k: "showTopRight", t: "TR" }, { k: "showBottomLeft", t: "BL" }, { k: "showBottomRight", t: "BR" }
                                    ]
                                    Choice {
                                        required property var modelData
                                        text: modelData.t
                                        active: (ShellState.decals || {})[modelData.k] !== false
                                        onPicked: ShellState.set("decals", modelData.k, !active)
                                    }
                                }
                            }
                            Label { text: "STAMP STYLE"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
                            Picker {
                                options: [ { v: "code128", t: "BARCODE" }, { v: "datamatrix", t: "MATRIX" }, { v: "serial-tag", t: "SERIAL" }, { v: "reticle", t: "RETICLE" }, { v: "custom-text", t: "TEXT" } ]
                                current: (ShellState.decals || {}).stampStyle || "code128"
                                onChose: v => ShellState.set("decals", "stampStyle", v)
                            }
                            RowLayout {
                                Layout.fillWidth: true; spacing: 6
                                Label { text: "LABEL"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
                                Rectangle {
                                    Layout.fillWidth: true; implicitHeight: 20
                                    color: Theme.base; border.width: 1; border.color: stampInput.activeFocus ? Theme.signal : Theme.hairline
                                    TextInput {
                                        id: stampInput
                                        anchors.fill: parent; anchors.leftMargin: 6; anchors.rightMargin: 6
                                        verticalAlignment: TextInput.AlignVCenter
                                        text: (ShellState.decals || {}).customLabel || ""
                                        color: Theme.text; selectionColor: Theme.signal; clip: true
                                        font.family: Theme.font; font.features: Theme.fontFeatures; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold
                                        onTextEdited: ShellState.set("decals", "customLabel", text)
                                    }
                                }
                            }
                            Slider {
                                label: "DECAL SCALE"; from: 0.7; to: 1.4; step: 0.05; unit: "x"; displayScale: 1
                                value: (ShellState.decals || {}).scale || 1.0
                                onMoved: v => ShellState.set("decals", "scale", v)
                            }
                        }

                        Card {
                            title: "AUDIO VISUALISER"
                            badge: (root.g("visStyle") || "strands").toUpperCase()
                            GridLayout {
                                Layout.fillWidth: true; columns: 4; rowSpacing: 4; columnSpacing: 4
                                Repeater {
                                    model: ["waves", "bars", "mirror", "strands", "led", "spikes", "dots", "scope"]
                                    Rectangle {
                                        id: tile
                                        required property string modelData
                                        readonly property bool on: (root.g("visStyle") || "strands") === modelData
                                        Layout.fillWidth: true; implicitHeight: 40
                                        color: Theme.base
                                        border.width: 1; border.color: on ? Theme.signal : (tm.containsMouse ? Theme.textSecondary : Theme.hairline)
                                        SpectrumVis {
                                            x: 4; y: 4; width: parent.width - 8; height: 20
                                            style: tile.modelData
                                            preview: true; wanted: false
                                            levels: root.visSample
                                        }
                                        Label { x: 4; y: 27; text: tile.modelData.toUpperCase(); color: tile.on ? Theme.signal : Theme.muted; font.pixelSize: Theme.sizeXs }
                                        MouseArea { id: tm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.setG("visStyle", tile.modelData) }
                                    }
                                }
                            }
                            Picker {
                                options: [ { v: "gradient", t: "GRADIENT" }, { v: "accent", t: "ACCENT" }, { v: "mono", t: "MONO" } ]
                                current: root.g("visColour") || "gradient"; onChose: v => root.setG("visColour", v)
                            }
                            RowLayout {
                                Layout.fillWidth: true
                                Label { text: "ON THE BAR"; Layout.fillWidth: true }
                                TacticalToggle {
                                    label: ""
                                    checked: ["left", "center", "right"].some(sec => (root.bar()[sec] || []).indexOf("visualizer") !== -1)
                                    onToggled: on => {
                                        for (const sec of ["left", "center", "right"]) {
                                            const arr = (root.bar()[sec] || []).filter(k => k !== "visualizer")
                                            if (on && sec === "center") arr.push("visualizer")
                                            root.setBar(sec, arr)
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // ══════════════════════════════════════════════════════════════════════════════
                    // TAB 04: THEME & INK
                    // ══════════════════════════════════════════════════════════════════════════════
                    ColumnLayout {
                        visible: Ui.settingsTab === "theme"; Layout.fillWidth: true; spacing: 7

                        Card {
                            title: "MATUGEN PALETTE PIPELINE"
                            badge: WallpaperService.activeScheme.replace("scheme-", "").toUpperCase()
                            TacticalToggle { label: "AUTOGEN PALETTE"; checked: ShellState.theme.source === "matugen"
                                             onToggled: on => ShellState.set("theme", "source", on ? "matugen" : "static") }
                            Label { visible: ShellState.theme.source === "matugen" && !Theme.matugenData; color: Theme.warning; font.pixelSize: Theme.sizeXs
                                    text: "[!] no Matugen output at " + ShellState.theme.matugenPath + " — using static tokens" }
                            Label { text: "SCHEME"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
                            Picker {
                                options: [ { v: "auto", t: "AUTO" }, { v: "scheme-fidelity", t: "FIDELITY" }, { v: "scheme-tonal-spot", t: "TONAL" },
                                           { v: "scheme-expressive", t: "EXPR" }, { v: "scheme-monochrome", t: "MONO" } ]
                                current: ShellState.theme.matugenScheme || "auto"
                                onChose: v => ShellState.set("theme", "matugenScheme", v)
                            }
                            RowLayout {
                                Layout.fillWidth: true; spacing: 6
                                Repeater {
                                    model: [ { n: "BASE", c: Theme.base }, { n: "SURF", c: Theme.surface }, { n: "ELEV", c: Theme.elevated },
                                             { n: "SIG", c: Theme.signal }, { n: "NOM", c: Theme.nominal }, { n: "WARN", c: Theme.warning } ]
                                    ColumnLayout {
                                        required property var modelData
                                        Layout.fillWidth: true; spacing: 3
                                        Rectangle { Layout.fillWidth: true; implicitHeight: 14; color: parent.modelData.c; border.width: 1; border.color: Theme.hairline }
                                        Label { text: parent.modelData.n; color: Theme.muted; font.pixelSize: Theme.sizeXs }
                                    }
                                }
                            }
                        }

                        Card {
                            title: "HUD BACKGROUND READABILITY"
                            badge: "BG LUMA " + Math.round(WallpaperService.bgLuminance * 100) + "%"
                            Picker {
                                options: [ { v: "auto", t: "AUTO" }, { v: "scrim", t: "SCRIM" }, { v: "dark", t: "DARK INK" }, { v: "light", t: "LIGHT INK" } ]
                                current: ShellState.theme.hudContrast || "auto"
                                onChose: v => ShellState.set("theme", "hudContrast", v)
                            }
                        }

                        Card {
                            title: "HSL COLOR SHIFTS"
                            open: false
                            Slider { label: "SATURATION"; from: -1; to: 1; value: (ShellState.theme.hsl || {}).saturation || 0
                                     onMoved: v => ShellState.set("theme", "hsl.saturation", v) }
                            Slider { label: "CONTRAST"; from: -1; to: 1; value: (ShellState.theme.hsl || {}).contrast || 0
                                     onMoved: v => ShellState.set("theme", "hsl.contrast", v) }
                            Slider { label: "BASE HUE SHIFT"; from: 0; to: 360; step: 1; unit: "°"; displayScale: 1; rainbow: true
                                     value: (ShellState.theme.hsl || {}).hue || 0; onMoved: v => ShellState.set("theme", "hsl.hue", v) }
                            Choice { text: "↺ RESET COLOR SHIFTS"; onPicked: ShellState.set("theme", "hsl", { hue: 0, saturation: 0, contrast: 0 }) }
                        }
                    }

                    // ══════════════════════════════════════════════════════════════════════════════
                    // TAB 05: HYPRLAND WINDOWS & VIEWPORT
                    // ══════════════════════════════════════════════════════════════════════════════
                    ColumnLayout {
                        visible: Ui.settingsTab === "hyprland"; Layout.fillWidth: true; spacing: 7

                        Card {
                            title: "HYPRLAND WINDOW CORNERS & BORDERS"
                            badge: "R" + root.rounding + " · " + root.borderSize + "PX"
                            RowLayout {
                                Layout.fillWidth: true; spacing: 8
                                Slider { label: "ROUNDING"; to: 24; step: 1; unit: "px"; displayScale: 1; value: root.rounding
                                         onMoved: v => { root.rounding = v; root.hypr("decoration:rounding", v) } }
                                Slider { label: "CORNER POWER"; from: 1.5; to: 6.0; step: 0.5; unit: ""; displayScale: 1; value: root.roundingPower
                                         onMoved: v => { root.roundingPower = v; root.hypr("decoration:rounding_power", v) } }
                            }
                            RowLayout {
                                Layout.fillWidth: true; spacing: 8
                                Slider { label: "WINDOW BORDER"; from: 0; to: 6; step: 1; unit: "px"; displayScale: 1; value: root.borderSize
                                         onMoved: v => { root.borderSize = v; root.hypr("general:border_size", v) } }
                                Slider { label: "BORDER ANGLE"; from: 0; to: 360; step: 5; unit: "°"; displayScale: 1; value: root.borderAngle
                                         onMoved: v => root.applyHyprBorder("angle", root.activeBorderRole, v) }
                            }
                            Label { text: "ACTIVE BORDER COLOR"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
                            Picker {
                                options: [ { v: "auto", t: "AUTO" }, { v: "signal", t: "SIG" }, { v: "nominal", t: "NOM" },
                                           { v: "warning", t: "WARN" }, { v: "text", t: "TEXT" }, { v: "hairline", t: "HAIR" }, { v: "none", t: "NONE" } ]
                                current: root.activeBorderRole
                                onChose: v => root.applyHyprBorder("active", v, root.borderAngle)
                            }
                            Label { text: "INACTIVE BORDER COLOR"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
                            Picker {
                                options: [ { v: "auto", t: "AUTO" }, { v: "hairline", t: "HAIR" }, { v: "muted", t: "MUTE" },
                                           { v: "base", t: "BASE" }, { v: "none", t: "NONE" } ]
                                current: root.inactiveBorderRole
                                onChose: v => root.applyHyprBorder("inactive", v, root.borderAngle)
                            }
                            RowLayout {
                                Layout.fillWidth: true; spacing: 8
                                Slider { label: "OUTER GAPS"; to: 48; step: 1; unit: "px"; displayScale: 1; value: root.gapsOut
                                         onMoved: v => { root.gapsOut = v; root.hypr("general:gaps_out", v) } }
                                Slider { label: "INNER GAPS"; to: 24; step: 1; unit: "px"; displayScale: 1; value: root.gapsIn
                                         onMoved: v => { root.gapsIn = v; root.hypr("general:gaps_in", v) } }
                            }
                        }

                        Card {
                            title: "UNIFIED WINDOW & HUD FRAMES"
                            badge: (((ShellState.geometry || {}).frame || {}).activeFrameMode || "brackets").toUpperCase()
                            Label { text: "ACTIVE FRAME MODE"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
                            Picker {
                                options: [ { v: "none", t: "NONE" }, { v: "hairline", t: "HAIR" }, { v: "brackets", t: "BRACK" }, { v: "double-bevel", t: "BEVEL" }, { v: "stepped", t: "STEP" } ]
                                current: ((ShellState.geometry || {}).frame || {}).activeFrameMode || "brackets"
                                onChose: v => {
                                    ShellState.set("geometry", "frame.activeFrameMode", v)
                                    ShellState.set("geometry", "windowFocus.mode", v === "brackets" ? "clamps" : v)
                                }
                            }
                            Label { text: "UNFOCUSED WINDOW FRAMES"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
                            Picker {
                                options: [ { v: "none", t: "NONE" }, { v: "hairline", t: "HAIRLINE" }, { v: "ticks", t: "CORNER TICKS" } ]
                                current: ((ShellState.geometry || {}).frame || {}).unfocusedFrameMode || "ticks"
                                onChose: v => {
                                    ShellState.set("geometry", "frame.unfocusedFrameMode", v)
                                    ShellState.set("hud", "multiWindow", v !== "none")
                                }
                            }
                            Label { text: "OVERLAY COLOR"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
                            Picker { options: [ { v: "", t: "AUTO" }, { v: "signal", t: "SIG" }, { v: "nominal", t: "NOM" }, { v: "warning", t: "WARN" }, { v: "text", t: "TEXT" }, { v: "hairline", t: "HAIR" } ]
                                     current: (ShellState.geometry.windowFocus || {}).color || ""; onChose: v => ShellState.set("geometry", "windowFocus.color", v) }
                            RowLayout {
                                Layout.fillWidth: true
                                TacticalToggle {
                                    label: "LINK FRAME GEOMETRY"
                                    checked: ((ShellState.geometry || {}).frame || {}).linkFrameGeometry !== false
                                    onToggled: on => ShellState.set("geometry", "frame.linkFrameGeometry", on)
                                }
                            }
                            RowLayout {
                                visible: ((ShellState.geometry || {}).frame || {}).linkFrameGeometry === false
                                Layout.fillWidth: true; spacing: 8
                                Slider { label: "FRAME CHAMFER"; to: 24; step: 1; unit: "px"; displayScale: 1
                                         value: ((ShellState.geometry || {}).frame || {}).frameChamfer !== undefined ? Number(ShellState.geometry.frame.frameChamfer) : 8
                                         onMoved: v => ShellState.set("geometry", "frame.frameChamfer", v) }
                                Slider { label: "FRAME RADIUS"; to: 24; step: 1; unit: "px"; displayScale: 1
                                         value: ((ShellState.geometry || {}).frame || {}).frameRadius !== undefined ? Number(ShellState.geometry.frame.frameRadius) : 0
                                         onMoved: v => ShellState.set("geometry", "frame.frameRadius", v) }
                            }
                            RowLayout {
                                Layout.fillWidth: true; spacing: 8
                                Slider { label: "PADDING"; to: 32; step: 1; unit: "px"; displayScale: 1; value: (ShellState.geometry.windowFocus || {}).padding || 0
                                         onMoved: v => ShellState.set("geometry", "windowFocus.padding", v) }
                                Slider { label: "STROKE"; from: 1; to: 4; step: 1; unit: "px"; displayScale: 1; value: (ShellState.geometry.windowFocus || {}).thickness || 2
                                         onMoved: v => { ShellState.set("geometry", "windowFocus.thickness", v); ShellState.set("geometry", "frame.frameStrokeWidth", v) } }
                                Slider { label: "BRACKET"; from: 6; to: 32; step: 1; unit: "px"; displayScale: 1
                                         value: ((ShellState.geometry || {}).frame || {}).bracketLength !== undefined ? Number(ShellState.geometry.frame.bracketLength) : 16
                                         onMoved: v => ShellState.set("geometry", "frame.bracketLength", v) }
                            }
                            RowLayout {
                                Layout.fillWidth: true; spacing: 8
                                TacticalToggle { label: "NAMEPLATE TAB"; checked: ((ShellState.geometry || {}).frame || {}).showFrameTab !== false; onToggled: on => ShellState.set("geometry", "frame.showFrameTab", on) }
                                TacticalToggle { label: "COORDS"; checked: ((ShellState.geometry || {}).frame || {}).showFrameCoords !== false; onToggled: on => ShellState.set("geometry", "frame.showFrameCoords", on) }
                            }
                            Label { visible: ((ShellState.geometry || {}).frame || {}).showFrameTab !== false; text: "TAB STYLE"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
                            Picker {
                                visible: ((ShellState.geometry || {}).frame || {}).showFrameTab !== false
                                options: [ { v: "clipped", t: "CLIPPED" }, { v: "minimal", t: "MINIMAL" }, { v: "pill", t: "PILL" } ]
                                current: ((ShellState.geometry || {}).frame || {}).frameTabStyle || "clipped"
                                onChose: v => ShellState.set("geometry", "frame.frameTabStyle", v)
                            }
                            Label { text: "HUD TILING MODE"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
                            Picker {
                                options: [ { v: "overlay", t: "OVERLAY" }, { v: "docked-perimeter", t: "DOCKED PERIMETER" } ]
                                current: (ShellState.geometry || {}).hudLayout || "overlay"
                                onChose: v => ShellState.set("geometry", "hudLayout", v)
                            }
                        }
                    }

                    // ══════════════════════════════════════════════════════════════════════════════
                    // TAB 06: DESKTOP HUD WIDGETS
                    // ══════════════════════════════════════════════════════════════════════════════
                    ColumnLayout {
                        visible: Ui.settingsTab === "hud"; Layout.fillWidth: true; spacing: 7

                        Card {
                            title: "DESKTOP HUD WIDGETS"
                            badge: "DRAG BY HEADER"
                            Repeater {
                                model: [ { id: "sys_diag", t: "SYS_DIAG" }, { id: "net_link", t: "NET_LINK" }, { id: "audio_spec", t: "AUDIO_SPEC" },
                                         { id: "optical_gauge", t: "OPTICAL_GAUGE" }, { id: "workspace_matrix", t: "WORKSPACE_MATRIX" } ]
                                ColumnLayout {
                                    id: hrow
                                    required property var modelData
                                    property bool styleOpen: false
                                    readonly property var fr: (((ShellState.hud || {}).frames || {})[modelData.id]) || {}
                                    readonly property bool hasCustom: Boolean(fr.accent || fr.borderColor || fr.fill || fr.opacity !== undefined || fr.borderSize !== undefined || fr.cornerRadius !== undefined || fr.chamferSize !== undefined || fr.chamferAngle !== undefined)
                                    Layout.fillWidth: true; spacing: 4
                                    RowLayout {
                                        Layout.fillWidth: true; spacing: 6
                                        Label { text: hrow.modelData.t; Layout.fillWidth: true }
                                        Choice {
                                            text: hrow.styleOpen ? "STYLE ▴" : (hrow.hasCustom ? "✎ STYLE*" : "✎ STYLE")
                                            Layout.fillWidth: false; implicitWidth: 66
                                            active: hrow.styleOpen
                                            onPicked: hrow.styleOpen = !hrow.styleOpen
                                        }
                                        TacticalToggle { label: ""; checked: hrow.fr.visible === true
                                                         onToggled: on => ShellState.set("hud", "frames." + hrow.modelData.id + ".visible", on) }
                                    }
                                    Picker {
                                        options: [ { v: "cockpit", t: "COCKPIT" }, { v: "double-bevel", t: "BEVEL" }, { v: "brackets", t: "BRACKETS" },
                                                   { v: "hairline", t: "HAIRLINE" }, { v: "frameless", t: "NONE" } ]
                                        current: hrow.fr.style || "cockpit"
                                        onChose: v => ShellState.set("hud", "frames." + hrow.modelData.id + ".style", v)
                                    }
                                    Rectangle {
                                        visible: hrow.styleOpen
                                        Layout.fillWidth: true
                                        implicitHeight: hStyleCol.implicitHeight + 10
                                        color: Theme.base; border.width: 1; border.color: Theme.signal
                                        ColumnLayout {
                                            id: hStyleCol
                                            x: 6; y: 5; width: parent.width - 12; spacing: 5
                                            Label { text: "ACCENT"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
                                            Picker {
                                                options: [ { v: "", t: "AUTO" }, { v: "signal", t: "SIG" }, { v: "nominal", t: "NOM" },
                                                           { v: "warning", t: "WARN" }, { v: "text", t: "TEXT" }, { v: "muted", t: "MUTE" } ]
                                                current: hrow.fr.accent || ""
                                                onChose: v => ShellState.set("hud", "frames." + hrow.modelData.id + ".accent", v)
                                            }
                                            Label { text: "BORDER COLOR"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
                                            Picker {
                                                options: [ { v: "", t: "AUTO" }, { v: "hairline", t: "HAIR" }, { v: "signal", t: "SIG" },
                                                           { v: "nominal", t: "NOM" }, { v: "warning", t: "WARN" }, { v: "text", t: "TEXT" } ]
                                                current: hrow.fr.borderColor || ""
                                                onChose: v => ShellState.set("hud", "frames." + hrow.modelData.id + ".borderColor", v)
                                            }
                                            Label { text: "FILL"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
                                            Picker {
                                                options: [ { v: "", t: "AUTO" }, { v: "solid", t: "SOLID" }, { v: "glass", t: "GLASS" },
                                                           { v: "tinted", t: "TINT" }, { v: "none", t: "NONE" } ]
                                                current: hrow.fr.fill || ""
                                                onChose: v => ShellState.set("hud", "frames." + hrow.modelData.id + ".fill", v)
                                            }
                                            RowLayout {
                                                Layout.fillWidth: true; spacing: 8
                                                Slider {
                                                    label: "RADIUS"; from: 0; to: 24; step: 1; unit: "px"; displayScale: 1
                                                    value: hrow.fr.cornerRadius !== undefined ? Number(hrow.fr.cornerRadius) : (root.g("cornerRadius") || 0)
                                                    onMoved: v => ShellState.set("hud", "frames." + hrow.modelData.id + ".cornerRadius", v)
                                                }
                                                Slider {
                                                    label: "CHAMFER"; from: 0; to: 24; step: 1; unit: "px"; displayScale: 1
                                                    value: hrow.fr.chamferSize !== undefined ? Number(hrow.fr.chamferSize) : (root.g("chamferSize") || 0)
                                                    onMoved: v => ShellState.set("hud", "frames." + hrow.modelData.id + ".chamferSize", v)
                                                }
                                            }
                                            RowLayout {
                                                Layout.fillWidth: true; spacing: 8
                                                Slider {
                                                    label: "ANGLE"; from: 15; to: 75; step: 1; unit: "°"; displayScale: 1
                                                    value: hrow.fr.chamferAngle !== undefined ? Number(hrow.fr.chamferAngle) : (root.g("chamferAngle") || 45)
                                                    onMoved: v => ShellState.set("hud", "frames." + hrow.modelData.id + ".chamferAngle", v)
                                                }
                                                Slider {
                                                    label: "BORDER"; from: 0; to: 4; step: 1; unit: "px"; displayScale: 1
                                                    value: hrow.fr.borderSize !== undefined ? Number(hrow.fr.borderSize) : (root.g("borderSize") !== undefined ? root.g("borderSize") : 1)
                                                    onMoved: v => ShellState.set("hud", "frames." + hrow.modelData.id + ".borderSize", v)
                                                }
                                            }
                                            Slider {
                                                label: "OPACITY"; from: 0; to: 1
                                                value: hrow.fr.opacity !== undefined ? Number(hrow.fr.opacity) : (root.g("opacity") || 0.92)
                                                onMoved: v => ShellState.set("hud", "frames." + hrow.modelData.id + ".opacity", v)
                                            }
                                            Choice {
                                                visible: hrow.hasCustom
                                                text: "↺ RESET WIDGET STYLE"
                                                onPicked: {
                                                    const H = ShellState.clone(ShellState.hud)
                                                    if (H.frames && H.frames[hrow.modelData.id]) {
                                                        const f = H.frames[hrow.modelData.id]
                                                        delete f.accent; delete f.borderColor; delete f.fill; delete f.opacity
                                                        delete f.borderSize; delete f.cornerRadius; delete f.chamferSize; delete f.chamferAngle
                                                        ShellState.hud = H
                                                        ShellState.scheduleSave("hud")
                                                    }
                                                }
                                            }
                                        }
                                    }
                                    Rectangle { Layout.fillWidth: true; height: 1; color: Theme.hairline; opacity: 0.45 }
                                }
                            }
                        }
                    }

                    Rectangle { Layout.fillWidth: true; height: 1; color: Theme.hairline }
                    RowLayout {
                        Layout.fillWidth: true; spacing: 6
                        Choice { text: "↺ SAFE RESET"; onPicked: root.risky("Reset to safe defaults", () => ShellState.resetSafe()) }
                        Choice { text: "CLOSE  [ESC]"; onPicked: Ui.settingsOpen = false }
                    }
                }
            }
        }
    }

    // ── 10s auto-revert toast ──────────────────────────────────────────────────────────────────────
    PanelWindow {
        visible: root.countdown > 0
        screen: root.screenNow
        anchors.bottom: true
        margins.bottom: 40
        implicitWidth: 520; implicitHeight: 38
        exclusiveZone: 0
        color: "transparent"
        WlrLayershell.namespace: "chameleon-toast"
        WlrLayershell.layer: WlrLayer.Overlay
        Rectangle {
            anchors.fill: parent
            color: Theme.base; border.width: 1; border.color: Theme.signal
            Column {
                x: 12; anchors.verticalCenter: parent.verticalCenter; spacing: 1
                Label { text: "[LAYOUT UPDATED // AUTO-REVERT IN " + String(root.countdown).padStart(2, "0") + "s]"; font.pixelSize: Theme.sizeSm }
                Label { text: root.riskText; color: Theme.muted; font.pixelSize: Theme.sizeXs; font.weight: Font.Medium }
            }
            Row {
                anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter; spacing: 6
                Rectangle { width: 104; height: 22; color: Theme.signal
                    Label { anchors.centerIn: parent; text: "KEEP CHANGES"; color: Theme.base }
                    MouseArea { anchors.fill: parent; onClicked: root.keep() } }
                Rectangle { width: 60; height: 22; color: "transparent"
                    Label { anchors.centerIn: parent; text: "REVERT" }
                    MouseArea { anchors.fill: parent; onClicked: root.revert() } }
            }
        }
    }
}
