pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import qs.components

// RuntimeCustomizer — "SYS.CFG / LIVE CUSTOMIZER" (Figma slice 05 tabs + v1 section controls).
// Every control writes ShellState immediately (UI morphs this frame); disk + hyprctl are debounced 200ms.
// Risky changes (exclusive zone off, opacity < 15%, bar hidden) open a 10s KEEP / REVERT toast.
Scope {
    id: root
    readonly property string barId: "top"
    readonly property var screenNow: {
        const m = Hyprland.focusedMonitor
        return Quickshell.screens.find(s => m && s.name === m.name) || Quickshell.screens[0]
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
    component SectionTitle: Label { color: Theme.signal; font.pixelSize: Theme.sizeSm; Layout.topMargin: 4 }
    component Choice: Rectangle {
        id: ch
        property string text: ""
        property bool active: false
        signal picked()
        Layout.fillWidth: true; implicitHeight: 18
        color: active ? Theme.signal : (m.containsMouse ? Theme.elevated : Theme.base)
        border.width: active ? 0 : 1; border.color: Theme.hairline
        Label { anchors.centerIn: parent; text: ch.text; color: ch.active ? Theme.base : Theme.muted; font.pixelSize: Theme.sizeXs }
        MouseArea { id: m; anchors.fill: parent; hoverEnabled: true; onClicked: ch.picked() }
    }
    component Picker: RowLayout {
        id: pk
        property var options: []          // [{ v, t }]
        property var current
        signal chose(var v)
        Layout.fillWidth: true; spacing: 4
        Repeater {
            model: pk.options
            Choice { required property var modelData; text: modelData.t; active: pk.current === modelData.v; onPicked: pk.chose(modelData.v) }
        }
    }
    component Slider: ParametricSlider { Layout.fillWidth: true }

    // ── the panel ──────────────────────────────────────────────────────────────────────────────────
    PanelWindow {
        id: panel
        visible: Ui.settingsOpen
        screen: root.screenNow
        anchors { top: true; left: true; bottom: true }
        margins { top: 6; left: 8; bottom: 8 }
        implicitWidth: 380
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
            fillMode: "solid"          // control panels stay readable whatever the bar's fill is
            focus: true
            Keys.onEscapePressed: Ui.settingsOpen = false

            Flickable {
                id: flick
                anchors.fill: parent; anchors.margins: 12
                contentWidth: width                          // vertical only: content never wider than the panel
                contentHeight: content.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                flickableDirection: Flickable.VerticalFlick

                ColumnLayout {
                    id: content
                    width: flick.width
                    spacing: 7

                    // header
                    RowLayout {
                        Layout.fillWidth: true
                        Label { text: "SYS.CFG / LIVE CUSTOMIZER"; font.pixelSize: Theme.sizeLg }
                        Item { Layout.fillWidth: true }
                        Label { text: "✕"; color: Theme.muted; font.pixelSize: Theme.sizeMd
                                MouseArea { anchors.fill: parent; anchors.margins: -6; onClicked: Ui.settingsOpen = false } }
                    }
                    Label { text: "PROFILE / " + root.barId.toUpperCase() + "-BAR  ·  LOCAL PREVIEW"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
                    HazardBar { Layout.fillWidth: true; implicitHeight: 4; variant: "signal"; intensity: 0.9
                                visible: (ShellState.barValue(root.barId, "chamferSize") || 0) > 0 }

                    GridLayout {
                        Layout.fillWidth: true; columns: 2; rowSpacing: 3; columnSpacing: 3
                        Repeater {
                            model: [ { v: "theme", t: "Theme & Palettes" }, { v: "geometry", t: "Geometry & Notches" },
                                     { v: "decals", t: "Decals & Textures" }, { v: "hyprland", t: "Hyprland Rules & Viewport" },
                                     { v: "hud", t: "HUD Frames & Presets" } ]
                            Choice { required property var modelData; text: modelData.t; implicitHeight: 20
                                     active: Ui.settingsTab === modelData.v; onPicked: Ui.settingsTab = modelData.v }
                        }
                    }

                    // presets
                    RowLayout {
                        Layout.fillWidth: true; spacing: 6
                        Label { text: "PRESET"; color: Theme.muted; font.pixelSize: Theme.sizeXs; Layout.preferredWidth: 70 }
                        Choice { text: "MINIMAL ISLANDS"; active: (root.bar().shape || "") === "islands"; onPicked: ShellState.applyPreset("minimal-islands") }
                        Choice { text: "CYBER COCKPIT"; active: (root.bar().shape || "") === "notch" && root.g("hud") !== "max"; onPicked: ShellState.applyPreset("cyber-cockpit") }
                    }
                    RowLayout {
                        Layout.fillWidth: true; spacing: 6
                        Item { Layout.preferredWidth: 70 }
                        Choice { text: "GLASS PILLS"; active: (root.bar().shape || "") === "islands" && root.g("fill") === "glass"; onPicked: ShellState.applyPreset("glass-pills") }
                        Choice { text: "BRUTALIST"; active: (root.bar().shape || "") === "full"; onPicked: ShellState.applyPreset("brutalist") }
                        Choice { text: "HUD MAX"; active: root.g("hud") === "max"; onPicked: ShellState.applyPreset("hud-max") }
                    }
                    Rectangle { Layout.fillWidth: true; height: 1; color: Theme.hairline }

                    // ── THEME ──
                    ColumnLayout {
                        visible: Ui.settingsTab === "theme"; Layout.fillWidth: true; spacing: 8
                        SectionTitle { text: "01 // MATUGEN COLOR // RE-ROUTE" }
                        TacticalToggle { label: "AUTOGEN PALETTE"; checked: ShellState.theme.source === "matugen"
                                         onToggled: on => ShellState.set("theme", "source", on ? "matugen" : "static") }
                        Label { visible: ShellState.theme.source === "matugen" && !Theme.matugenData; color: Theme.warning; font.pixelSize: Theme.sizeXs
                                text: "[!] no Matugen output at " + ShellState.theme.matugenPath + " — install matugen; using static tokens" }
                        RowLayout {
                            Layout.fillWidth: true
                            Label { text: "MATUGEN SCHEME"; color: Theme.muted; font.pixelSize: Theme.sizeXs; Layout.fillWidth: true }
                            Label { text: WallpaperService.activeScheme.replace("scheme-", "").toUpperCase(); color: Theme.signal; font.pixelSize: Theme.sizeXs }
                        }
                        Picker {
                            options: [ { v: "auto", t: "AUTO" }, { v: "scheme-fidelity", t: "FIDELITY" }, { v: "scheme-tonal-spot", t: "TONAL" },
                                       { v: "scheme-expressive", t: "EXPR" }, { v: "scheme-monochrome", t: "MONO" } ]
                            current: ShellState.theme.matugenScheme || "auto"
                            onChose: v => ShellState.set("theme", "matugenScheme", v)
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            Label { text: "HUD READABILITY"; color: Theme.muted; font.pixelSize: Theme.sizeXs; Layout.fillWidth: true }
                            Label { text: "BG LUMA " + Math.round(WallpaperService.bgLuminance * 100) + "%"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
                        }
                        Picker {
                            options: [ { v: "auto", t: "AUTO" }, { v: "scrim", t: "SCRIM" }, { v: "dark", t: "DARK INK" }, { v: "light", t: "LIGHT INK" } ]
                            current: ShellState.theme.hudContrast || "auto"
                            onChose: v => ShellState.set("theme", "hudContrast", v)
                        }
                        Slider { label: "SATURATION"; from: -1; to: 1; value: (ShellState.theme.hsl || {}).saturation || 0
                                 onMoved: v => ShellState.set("theme", "hsl.saturation", v) }
                        Slider { label: "CONTRAST"; from: -1; to: 1; value: (ShellState.theme.hsl || {}).contrast || 0
                                 onMoved: v => ShellState.set("theme", "hsl.contrast", v) }
                        Slider { label: "BASE HUE SHIFT"; from: 0; to: 360; step: 1; unit: "°"; displayScale: 1; rainbow: true
                                 value: (ShellState.theme.hsl || {}).hue || 0; onMoved: v => ShellState.set("theme", "hsl.hue", v) }
                        Label { text: "ACTIVE SWATCHES"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
                        RowLayout {
                            Layout.fillWidth: true; spacing: 8
                            Repeater {
                                model: [ { n: "BASE", c: Theme.base }, { n: "SURF", c: Theme.surface }, { n: "ELEV", c: Theme.elevated },
                                         { n: "SIG", c: Theme.signal }, { n: "NOM", c: Theme.nominal }, { n: "WARN", c: Theme.warning } ]
                                ColumnLayout {
                                    required property var modelData
                                    Layout.fillWidth: true; spacing: 4
                                    Rectangle { Layout.fillWidth: true; implicitHeight: 14; color: parent.modelData.c; border.width: 1; border.color: Theme.hairline }
                                    Label { text: parent.modelData.n; color: Theme.muted; font.pixelSize: Theme.sizeXs }
                                }
                            }
                        }
                        Choice { text: "↺ RESET COLOR SHIFTS"; onPicked: ShellState.set("theme", "hsl", { hue: 0, saturation: 0, contrast: 0 }) }
                    }

                    // ── GEOMETRY ──
                    ColumnLayout {
                        visible: Ui.settingsTab === "geometry"; Layout.fillWidth: true; spacing: 8
                        Label { text: "FRAME MODE"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
                        Label { text: ({ islands: "SPLIT ISLANDS", frameless: "FRAMELESS", pill: "FLOATING PILL", full: "FULL STRIP",
                                         notch: (root.bar().notches || []).length === 2 ? "DUAL-NOTCHED PILL" : "NOTCHED PILL" })[root.bar().shape] || "—"
                                font.pixelSize: Theme.sizeLg }
                        Picker {
                            options: [ { v: "frameless", t: "FRAMELESS" }, { v: "islands", t: "ISLANDS" }, { v: "pill", t: "PILL" },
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
                            Slider { label: "CORNER RADIUS"; to: 32; step: 1; unit: "px"; displayScale: 1; value: root.g("cornerRadius") || 0; onMoved: v => root.setG("cornerRadius", v) }
                            Slider { label: "CHAMFER CUT"; to: 32; step: 1; unit: "px"; displayScale: 1; value: root.g("chamferSize") || 0; onMoved: v => root.setG("chamferSize", v) }
                        }
                        RowLayout {
                            Layout.fillWidth: true; spacing: 8
                            Slider { label: "CORNER ANGLE"; from: 15; to: 75; step: 1; unit: "°"; displayScale: 1; value: root.g("chamferAngle") || 45; onMoved: v => root.setG("chamferAngle", v) }
                            Slider { label: "BORDER SIZE"; from: 0; to: 4; step: 1; unit: "px"; displayScale: 1; value: root.g("borderSize") !== undefined ? root.g("borderSize") : 1; onMoved: v => root.setG("borderSize", v) }
                        }
                        Label { text: "BORDER MODE"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
                        Picker {
                            options: [ { v: "hairline", t: "HAIRLINE" }, { v: "double-bevel", t: "DOUBLE-BEVEL" }, { v: "brackets", t: "BRACKETS" }, { v: "none", t: "NONE" } ]
                            current: root.g("border"); onChose: v => root.setG("border", v)
                        }
                        Picker {
                            options: [ { v: "accent", t: "ACCENT" }, { v: "glow", t: "GLOW" }, { v: "dashed", t: "DASHED" } ]
                            current: root.g("border"); onChose: v => root.setG("border", v)
                        }
                        Label { text: "BORDER COLOR"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
                        Picker {
                            options: [ { v: "", t: "AUTO" }, { v: "hairline", t: "HAIR" }, { v: "signal", t: "SIG" },
                                       { v: "nominal", t: "NOM" }, { v: "warning", t: "WARN" }, { v: "text", t: "TEXT" }, { v: "muted", t: "MUTE" } ]
                            current: root.g("borderColor") || ""
                            onChose: v => root.setG("borderColor", v)
                        }
                        Label { text: "CORNERS"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
                        Picker {
                            options: [ { v: "square", t: "SQUARE" }, { v: "soft", t: "SOFT 8" }, { v: "pill", t: "PILL" }, { v: "chamfer", t: "CHAMFER" }, { v: "fillet", t: "FILLETED" } ]
                            current: { const r = root.g("cornerRadius") || 0, c = root.g("chamferSize") || 0
                                       return c > 0 && r > 0 ? "fillet" : c > 0 ? "chamfer" : r >= 99 ? "pill" : r > 0 ? "soft" : "square" }
                            onChose: v => {
                                const m = { square: [0, 0], soft: [8, 0], pill: [999, 0], chamfer: [0, 14], fillet: [6, 14] }[v]
                                root.setG("cornerRadius", m[0]); root.setG("chamferSize", m[1])
                            }
                        }

                        // notches
                        ColumnLayout {
                            visible: root.bar().shape === "notch"
                            Layout.fillWidth: true; spacing: 8
                            RowLayout {
                                Layout.fillWidth: true
                                Label { text: "NOTCH COUNT"; color: Theme.muted; font.pixelSize: Theme.sizeXs; Layout.fillWidth: true }
                                Choice { text: "−"; Layout.fillWidth: false; implicitWidth: 24
                                         onPicked: root.setBar("notches", (root.bar().notches || []).slice(0, -1)) }
                                Label { text: (root.bar().notches || []).length; font.pixelSize: Theme.sizeLg; Layout.preferredWidth: 30; horizontalAlignment: Text.AlignHCenter }
                                Choice { text: "+"; Layout.fillWidth: false; implicitWidth: 24
                                         onPicked: { const n = (root.bar().notches || []).slice(); if (n.length < 4) { n.push({ edge: "bottom", pos: [0.5, 0.82, 0.18, 0.66][n.length], width: 260, depth: 24, slope: 24, radius: 0 }); root.setBar("notches", n) } } }
                            }
                            Repeater {
                                // model = count, not the array: rows must survive value updates or a drag ends after one step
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
                                        Label { text: String(nrow.index + 1).padStart(2, "0") + "   " + (nrow.modelData.edge || "bottom").toUpperCase() + "  /  "
                                                      + Math.round(nrow.modelData.pos * 100) + "%  /  " + nrow.modelData.width + "×" + nrow.modelData.depth + "  r" + (nrow.modelData.radius || 0) }
                                        RowLayout {
                                            Layout.fillWidth: true; spacing: 8
                                            Slider { showHeader: false; from: 0.05; to: 0.95; value: nrow.modelData.pos; onMoved: v => nrow.upd("pos", v) }
                                            Slider { showHeader: false; from: 80; to: 600; step: 4; value: nrow.modelData.width; onMoved: v => nrow.upd("width", v) }
                                            Slider { showHeader: false; from: 8; to: 48; step: 1; value: nrow.modelData.depth; onMoved: v => nrow.upd("depth", v) }
                                            Slider { showHeader: false; from: 0; to: 20; step: 1; value: nrow.modelData.radius || 0; onMoved: v => nrow.upd("radius", v) }
                                        }
                                    }
                                }
                            }
                            Label { text: "VALID GEOMETRY / AUTO-CLAMPED"; color: Theme.nominal; font.pixelSize: Theme.sizeXs }
                            Label { text: "Radius ≤ min(value, width/2, height/2)\nNotches merge when inner gap ≤ 16px"; font.weight: Font.Medium; font.pixelSize: Theme.sizeXs }
                        }
                        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.hairline }
                        RowLayout {
                            Layout.fillWidth: true
                            Label { text: "EXCLUSIVE ZONE"; Layout.fillWidth: true }
                            TacticalToggle {
                                label: ""; checked: root.bar().exclusiveZone !== false
                                onToggled: on => on ? root.setBar("exclusiveZone", true)
                                                    : root.risky("Exclusive zone disabled", () => root.setBar("exclusiveZone", false))
                            }
                        }
                        Label { text: "UI / IMMEDIATE      SAVE + IPC / " + ShellState.saveDebounceMs + "ms"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
                    }

                    // ── DECALS ──
                    ColumnLayout {
                        visible: Ui.settingsTab === "decals"; Layout.fillWidth: true; spacing: 8
                        SectionTitle { text: "03 // DECALS & TEXTURES" }
                        RowLayout {
                            Layout.fillWidth: true; spacing: 8
                            Slider { label: "PANEL OPACITY"; from: 0; to: 1; value: root.g("opacity") || 0.92
                                     onMoved: v => v < 0.20 ? root.risky("Panel opacity below 20%", () => root.setG("opacity", v)) : root.setG("opacity", v) }
                            Slider { label: "BLUR STRENGTH"; to: 32; step: 1; unit: "px"; displayScale: 1; value: root.g("blur") || 0; onMoved: v => root.setG("blur", v) }
                        }
                        Label { text: "FILL"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
                        Picker { options: [ { v: "solid", t: "SOLID" }, { v: "glass", t: "GLASS" }, { v: "gradient", t: "GRADIENT" }, { v: "tinted", t: "TINTED" }, { v: "none", t: "NONE" } ]
                                 current: root.g("fill"); onChose: v => root.setG("fill", v) }
                        RowLayout {
                            Layout.fillWidth: true
                            TacticalToggle { label: "REAL BLUR"; checked: Hypr.blurEnabled; onToggled: on => Hypr.setBlur(on) }
                            Label { Layout.fillWidth: true; wrapMode: Text.Wrap; color: Theme.muted; font.pixelSize: Theme.sizeXs; font.weight: Font.Medium
                                    text: "Hyprland blur behind glass panels. Also blurs your translucent windows; costs some GPU." }
                        }
                        Label { text: "HUD LEVEL"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
                        Picker { options: [ { v: "off", t: "OFF" }, { v: "edges", t: "DESKTOP DECALS" }, { v: "max", t: "MAX HUD" } ]
                                 current: root.g("hud") === "max" ? "max" : root.g("decals") === true ? "edges" : "off"
                                 onChose: v => { root.setG("decals", v !== "off"); root.setG("hud", v === "max" ? "max" : "off") } }
                        Label { text: "DENSITY"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
                        Picker { options: [ { v: "icon", t: "ICON" }, { v: "compact", t: "COMPACT TAG" }, { v: "full", t: "FULL TELEMETRY" } ]
                                 current: root.g("density"); onChose: v => root.setG("density", v) }
                        TacticalToggle { label: "GRIDS & STAMPS"; checked: root.g("decals") === true; onToggled: on => root.setG("decals", on) }
                        Slider { label: "HAZARD INTENSITY"; value: root.g("hazardIntensity") !== undefined ? root.g("hazardIntensity") : 1; onMoved: v => root.setG("hazardIntensity", v) }

                        // ── audio visualiser (evil-disco's 8 styles; one setting for bar, drawer and HUD card) ──
                        SectionTitle { text: "03b // AUDIO VISUALISER" }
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
                                    MouseArea { id: tm; anchors.fill: parent; hoverEnabled: true; onClicked: root.setG("visStyle", tile.modelData) }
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
                        Label { text: "Runs only while music plays · right-click the bar module to cycle styles"; color: Theme.muted; font.pixelSize: Theme.sizeXs; font.weight: Font.Medium; wrapMode: Text.Wrap; Layout.fillWidth: true }
                    }

                    // ── HYPRLAND ──
                    ColumnLayout {
                        visible: Ui.settingsTab === "hyprland"; Layout.fillWidth: true; spacing: 8
                        SectionTitle { text: "04 // WINDOW RULES & VIEWPORT" }
                        Label { text: "FOCUS OVERLAY FRAME"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
                        Picker { options: [ { v: "hairline", t: "HAIRLINE" }, { v: "clamps", t: "CLAMPS" }, { v: "none", t: "NONE" } ]
                                 current: (ShellState.geometry.windowFocus || {}).mode; onChose: v => ShellState.set("geometry", "windowFocus.mode", v) }
                        Label { text: "FOCUS OVERLAY COLOR"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
                        Picker { options: [ { v: "", t: "AUTO" }, { v: "signal", t: "SIG" }, { v: "nominal", t: "NOM" }, { v: "warning", t: "WARN" }, { v: "text", t: "TEXT" }, { v: "hairline", t: "HAIR" } ]
                                 current: (ShellState.geometry.windowFocus || {}).color || ""; onChose: v => ShellState.set("geometry", "windowFocus.color", v) }
                        RowLayout {
                            Layout.fillWidth: true; spacing: 8
                            Slider { label: "FOCUS PADDING"; to: 32; step: 1; unit: "px"; displayScale: 1; value: (ShellState.geometry.windowFocus || {}).padding || 0
                                     onMoved: v => ShellState.set("geometry", "windowFocus.padding", v) }
                            Slider { label: "FOCUS WIDTH"; from: 1; to: 4; step: 1; unit: "px"; displayScale: 1; value: (ShellState.geometry.windowFocus || {}).thickness || 1
                                     onMoved: v => ShellState.set("geometry", "windowFocus.thickness", v) }
                        }
                        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.hairline }
                        Label { text: "HYPRLAND WINDOW CORNERS & BORDERS"; color: Theme.signal; font.pixelSize: Theme.sizeXs }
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
                        Label { text: "ACTIVE WINDOW BORDER COLOR"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
                        Picker {
                            options: [ { v: "auto", t: "AUTO" }, { v: "signal", t: "SIG" }, { v: "nominal", t: "NOM" },
                                       { v: "warning", t: "WARN" }, { v: "text", t: "TEXT" }, { v: "hairline", t: "HAIR" }, { v: "none", t: "NONE" } ]
                            current: root.activeBorderRole
                            onChose: v => root.applyHyprBorder("active", v, root.borderAngle)
                        }
                        Label { text: "INACTIVE WINDOW BORDER COLOR"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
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
                        Label { text: Hypr.lua ? "Applied live and saved to ~/.config/hypr/chameleon-runtime.lua (loaded last by hyprland.lua)." : "Applied live — resets when Hyprland reloads (classic config: not persisted)."; color: Theme.muted; font.pixelSize: Theme.sizeXs; font.weight: Font.Medium; wrapMode: Text.Wrap; Layout.fillWidth: true }
                    }

                    // ── HUD FRAMES & PRESETS ──
                    ColumnLayout {
                        visible: Ui.settingsTab === "hud"; Layout.fillWidth: true; spacing: 8
                        SectionTitle { text: "05 // HUD FRAMES & PRESETS" }
                        Label { text: "DENSITY PRESETS"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
                        GridLayout {
                            Layout.fillWidth: true; columns: 2; rowSpacing: 3; columnSpacing: 3
                            Repeater {
                                model: [ { v: "whisper-minimal", t: "WHISPER" }, { v: "rounded-islands", t: "ISLANDS" },
                                         { v: "tactical-cockpit", t: "COCKPIT" }, { v: "monochrome-wireframe", t: "MONOCHROME" } ]
                                Choice { required property var modelData; text: modelData.t; implicitHeight: 20; onPicked: ShellState.applyPreset(modelData.v) }
                            }
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            Label { text: "MULTI-WINDOW FRAMES"; Layout.fillWidth: true }
                            TacticalToggle { label: ""; checked: (ShellState.hud || {}).multiWindow === true; onToggled: on => ShellState.set("hud", "multiWindow", on) }
                        }
                        Label { text: "HUD WIDGETS  ·  drag a widget by its header to move it"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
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
                                    color: Theme.base; border.width: 1; border.color: Theme.hairline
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
