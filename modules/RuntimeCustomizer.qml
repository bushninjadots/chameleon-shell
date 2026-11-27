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
        onTriggered: { Hypr.setOptions(root.hyprPending); root.hyprPending = ({}) }
    }
    property int gapsOut: 12
    property int gapsIn: 6
    property int rounding: 0
    Process {
        running: true
        command: ["sh", "-c", "hyprctl getoption general:gaps_out -j; echo; hyprctl getoption general:gaps_in -j; echo; hyprctl getoption decoration:rounding -j"]
        stdout: StdioCollector {
            onStreamFinished: {
                const parts = text.split(/\n(?=\{)/)
                const num = o => { try { const j = JSON.parse(o); if (j.int !== undefined) return j.int; const c = String(j.css || j.custom || "").trim().split(/\s+/)[0]; return parseInt(c) || 0 } catch (e) { return 0 } }
                if (parts.length >= 3) { root.gapsOut = num(parts[0]); root.gapsIn = num(parts[1]); root.rounding = num(parts[2]) }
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
        Layout.fillWidth: true; implicitHeight: 28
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
        margins { top: 12; left: 24; bottom: 24 }
        implicitWidth: 520
        exclusiveZone: 0
        color: "transparent"
        WlrLayershell.namespace: "chameleon-cfg"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

        AdaptiveContainer {
            id: chassis
            barId: root.barId
            width: parent.width
            height: Math.min(parent.height, content.implicitHeight + 48)
            chamfer: (ShellState.barValue(root.barId, "chamferSize") || 0) > 0 ? 14 : 0
            panelOpacity: 0.97
            fillMode: "solid"          // control panels stay readable whatever the bar's fill is
            focus: true
            Keys.onEscapePressed: Ui.settingsOpen = false

            Flickable {
                anchors.fill: parent; anchors.margins: 24
                contentHeight: content.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                ColumnLayout {
                    id: content
                    width: parent.width
                    spacing: 12

                    // header
                    RowLayout {
                        Layout.fillWidth: true
                        Label { text: "SYS.CFG / LIVE CUSTOMIZER"; font.pixelSize: Theme.sizeLg + 2 }
                        Item { Layout.fillWidth: true }
                        Label { text: "✕"; color: Theme.muted; font.pixelSize: Theme.sizeLg
                                MouseArea { anchors.fill: parent; anchors.margins: -6; onClicked: Ui.settingsOpen = false } }
                    }
                    Label { text: "PROFILE / " + root.barId.toUpperCase() + "-BAR  ·  LOCAL PREVIEW"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
                    HazardBar { Layout.fillWidth: true; implicitHeight: 8; variant: "signal"; intensity: 0.9
                                visible: (ShellState.barValue(root.barId, "chamferSize") || 0) > 0 }

                    GridLayout {
                        Layout.fillWidth: true; columns: 2; rowSpacing: 6; columnSpacing: 6
                        Repeater {
                            model: [ { v: "theme", t: "Theme & Palettes" }, { v: "geometry", t: "Geometry & Notches" },
                                     { v: "decals", t: "Decals & Textures" }, { v: "hyprland", t: "Hyprland Rules & Viewport" },
                                     { v: "hud", t: "HUD Frames & Presets" } ]
                            Choice { required property var modelData; text: modelData.t; implicitHeight: 34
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
                        visible: Ui.settingsTab === "theme"; Layout.fillWidth: true; spacing: 12
                        SectionTitle { text: "01 // MATUGEN COLOR // RE-ROUTE" }
                        TacticalToggle { label: "AUTOGEN PALETTE"; checked: ShellState.theme.source === "matugen"
                                         onToggled: on => ShellState.set("theme", "source", on ? "matugen" : "static") }
                        Label { visible: ShellState.theme.source === "matugen" && !Theme.matugenData; color: Theme.warning; font.pixelSize: Theme.sizeXs
                                text: "[!] no Matugen output at " + ShellState.theme.matugenPath + " — install matugen; using static tokens" }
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
                                    Rectangle { Layout.fillWidth: true; implicitHeight: 26; color: parent.modelData.c; border.width: 1; border.color: Theme.hairline }
                                    Label { text: parent.modelData.n; color: Theme.muted; font.pixelSize: Theme.sizeXs }
                                }
                            }
                        }
                        Choice { text: "↺ RESET COLOR SHIFTS"; onPicked: ShellState.set("theme", "hsl", { hue: 0, saturation: 0, contrast: 0 }) }
                    }

                    // ── GEOMETRY ──
                    ColumnLayout {
                        visible: Ui.settingsTab === "geometry"; Layout.fillWidth: true; spacing: 12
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
                        RowLayout {
                            Layout.fillWidth: true; spacing: 16
                            Slider { label: "CORNER RADIUS"; to: 32; step: 1; unit: "px"; displayScale: 1; value: root.g("cornerRadius") || 0; onMoved: v => root.setG("cornerRadius", v) }
                            Slider { label: "CHAMFER CUT"; to: 32; step: 1; unit: "px"; displayScale: 1; value: root.g("chamferSize") || 0; onMoved: v => root.setG("chamferSize", v) }
                        }
                        RowLayout {
                            Layout.fillWidth: true; spacing: 16
                            Slider { label: "CORNER ANGLE"; from: 15; to: 75; step: 1; unit: "°"; displayScale: 1; value: root.g("chamferAngle") || 45; onMoved: v => root.setG("chamferAngle", v) }
                            Slider { label: "BORDER SIZE"; from: 0; to: 4; step: 1; unit: "px"; displayScale: 1; value: root.g("borderSize") || 1; onMoved: v => root.setG("borderSize", v) }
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
                                Choice { text: "−"; Layout.fillWidth: false; implicitWidth: 40
                                         onPicked: root.setBar("notches", (root.bar().notches || []).slice(0, -1)) }
                                Label { text: (root.bar().notches || []).length; font.pixelSize: Theme.sizeLg; Layout.preferredWidth: 30; horizontalAlignment: Text.AlignHCenter }
                                Choice { text: "+"; Layout.fillWidth: false; implicitWidth: 40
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
                                    Layout.fillWidth: true; implicitHeight: ncol.implicitHeight + 16
                                    color: Theme.base; border.width: 1; border.color: Theme.hairline
                                    ColumnLayout {
                                        id: ncol; x: 10; y: 8; width: parent.width - 20; spacing: 6
                                        Label { text: String(nrow.index + 1).padStart(2, "0") + "   " + (nrow.modelData.edge || "bottom").toUpperCase() + "  /  "
                                                      + Math.round(nrow.modelData.pos * 100) + "%  /  " + nrow.modelData.width + " × " + nrow.modelData.depth + "px" }
                                        RowLayout {
                                            Layout.fillWidth: true; spacing: 10
                                            Slider { showHeader: false; from: 0.05; to: 0.95; value: nrow.modelData.pos; onMoved: v => nrow.upd("pos", v) }
                                            Slider { showHeader: false; from: 80; to: 600; step: 4; value: nrow.modelData.width; onMoved: v => nrow.upd("width", v) }
                                            Slider { showHeader: false; from: 8; to: 48; step: 1; value: nrow.modelData.depth; onMoved: v => nrow.upd("depth", v) }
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
                        visible: Ui.settingsTab === "decals"; Layout.fillWidth: true; spacing: 12
                        SectionTitle { text: "03 // DECALS & TEXTURES" }
                        RowLayout {
                            Layout.fillWidth: true; spacing: 16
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
                    }

                    // ── HYPRLAND ──
                    ColumnLayout {
                        visible: Ui.settingsTab === "hyprland"; Layout.fillWidth: true; spacing: 12
                        SectionTitle { text: "04 // WINDOW RULES & VIEWPORT" }
                        Label { text: "FOCUS FRAME"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
                        Picker { options: [ { v: "hairline", t: "HAIRLINE" }, { v: "clamps", t: "CLAMPS" }, { v: "none", t: "NONE" } ]
                                 current: (ShellState.geometry.windowFocus || {}).mode; onChose: v => ShellState.set("geometry", "windowFocus.mode", v) }
                        RowLayout {
                            Layout.fillWidth: true; spacing: 16
                            Slider { label: "FOCUS PADDING"; to: 32; step: 1; unit: "px"; displayScale: 1; value: (ShellState.geometry.windowFocus || {}).padding || 0
                                     onMoved: v => ShellState.set("geometry", "windowFocus.padding", v) }
                            Slider { label: "ROUNDING"; to: 24; step: 1; unit: "px"; displayScale: 1; value: root.rounding
                                     onMoved: v => { root.rounding = v; root.hypr("decoration:rounding", v) } }
                        }
                        RowLayout {
                            Layout.fillWidth: true; spacing: 16
                            Slider { label: "OUTER GAPS"; to: 48; step: 1; unit: "px"; displayScale: 1; value: root.gapsOut
                                     onMoved: v => { root.gapsOut = v; root.hypr("general:gaps_out", v) } }
                            Slider { label: "INNER GAPS"; to: 24; step: 1; unit: "px"; displayScale: 1; value: root.gapsIn
                                     onMoved: v => { root.gapsIn = v; root.hypr("general:gaps_in", v) } }
                        }
                        Label { text: "Applied live — resets when Hyprland reloads its config. To keep them, set them in your Hyprland config."; color: Theme.muted; font.pixelSize: Theme.sizeXs; font.weight: Font.Medium; wrapMode: Text.Wrap; Layout.fillWidth: true }
                    }

                    // ── HUD FRAMES & PRESETS ──
                    ColumnLayout {
                        visible: Ui.settingsTab === "hud"; Layout.fillWidth: true; spacing: 12
                        SectionTitle { text: "05 // HUD FRAMES & PRESETS" }
                        Label { text: "DENSITY PRESETS"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
                        GridLayout {
                            Layout.fillWidth: true; columns: 2; rowSpacing: 6; columnSpacing: 6
                            Repeater {
                                model: [ { v: "whisper-minimal", t: "WHISPER" }, { v: "rounded-islands", t: "ISLANDS" },
                                         { v: "tactical-cockpit", t: "COCKPIT" }, { v: "monochrome-wireframe", t: "MONOCHROME" } ]
                                Choice { required property var modelData; text: modelData.t; implicitHeight: 32; onPicked: ShellState.applyPreset(modelData.v) }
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
                                readonly property var fr: (((ShellState.hud || {}).frames || {})[modelData.id]) || {}
                                Layout.fillWidth: true; spacing: 4
                                RowLayout {
                                    Layout.fillWidth: true
                                    Label { text: hrow.modelData.t; Layout.fillWidth: true }
                                    TacticalToggle { label: ""; checked: hrow.fr.visible === true
                                                     onToggled: on => ShellState.set("hud", "frames." + hrow.modelData.id + ".visible", on) }
                                }
                                Picker {
                                    options: [ { v: "cockpit", t: "COCKPIT" }, { v: "double-bevel", t: "BEVEL" }, { v: "brackets", t: "BRACKETS" },
                                               { v: "hairline", t: "HAIRLINE" }, { v: "frameless", t: "NONE" } ]
                                    current: hrow.fr.style || "cockpit"
                                    onChose: v => ShellState.set("hud", "frames." + hrow.modelData.id + ".style", v)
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
        implicitWidth: 720; implicitHeight: 66
        exclusiveZone: 0
        color: "transparent"
        WlrLayershell.namespace: "chameleon-toast"
        WlrLayershell.layer: WlrLayer.Overlay
        Rectangle {
            anchors.fill: parent
            color: Theme.base; border.width: 1; border.color: Theme.signal
            Column {
                x: 20; anchors.verticalCenter: parent.verticalCenter; spacing: 4
                Label { text: "[LAYOUT UPDATED // AUTO-REVERT IN " + String(root.countdown).padStart(2, "0") + "s]"; font.pixelSize: Theme.sizeMd + 1 }
                Label { text: root.riskText; color: Theme.muted; font.pixelSize: Theme.sizeXs; font.weight: Font.Medium }
            }
            Row {
                anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; spacing: 12
                Rectangle { width: 150; height: 36; color: Theme.signal
                    Label { anchors.centerIn: parent; text: "KEEP CHANGES"; color: Theme.base }
                    MouseArea { anchors.fill: parent; onClicked: root.keep() } }
                Rectangle { width: 90; height: 36; color: "transparent"
                    Label { anchors.centerIn: parent; text: "REVERT" }
                    MouseArea { anchors.fill: parent; onClicked: root.revert() } }
            }
        }
    }
}
