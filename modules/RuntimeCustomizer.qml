pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import qs.components
import qs.modules.customizer

// RuntimeCustomizer — slim host for "SYS.CFG // LIVE CUSTOMIZER".
// Sub-tabs live in modules/customizer/: BarDecalsTab, GeometryTab, ThemeTab, FramesTab, RadialHubTab.
Scope {
    id: root
    readonly property string barId: "top"
    readonly property var screenNow: {
        const m = Hyprland.focusedMonitor
        return Quickshell.screens.find(s => m && s.name === m.name) || Quickshell.screens[0]
    }

    // ── shared state & helpers passed to sub-tabs via `ctx: root` ──
    function g(key) { return ShellState.barValue(barId, key) }
    function setG(key, v) { ShellState.set("geometry", "global." + key, v) }
    function bar() { return ShellState.bar(barId) }
    function setBar(key, v) { ShellState.set("layout", "bars." + barId + "." + key, v) }

    // 10s risky change safety auto-revert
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

    // Debounced Hyprland runtime options + chameleon-runtime.lua persistence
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
            if (Hypr.lua) Quickshell.execDetached(["hyprctl", "eval", 'pcall(dofile, os.getenv("HOME") .. "/.config/hypr/chameleon-colors.lua")'])
            return
        }
        let val = "rgba(00000000)"
        if (r !== "none") {
            const c1 = Theme.namedColor(r, Theme.signal)
            const a1 = which === "inactive" ? 0.35 : 0.93
            val = (which !== "inactive" && hb.angle > 0)
                ? Hypr.colorRgba(c1, a1) + " " + Hypr.colorRgba(Theme.hairline, 0.55) + " " + Math.round(hb.angle) + "deg"
                : Hypr.colorRgba(c1, a1)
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

    // Normalize legacy tab names seamlessly
    readonly property string activeTab: {
        const t = Ui.settingsTab || "bar"
        if (t === "modules" || t === "decals" || t === "bar") return "bar"
        if (t === "hyprland" || t === "hypr") return "hypr"
        if (t === "hud" || t === "frames") return "frames"
        if (t === "geometry" || t === "theme" || t === "radial") return t
        return "bar"
    }

    IpcHandler {
        target: "cfg"
        function toggle(): void { Ui.settingsOpen = !Ui.settingsOpen }
        function open(tab: string): void { if (tab) Ui.settingsTab = tab; Ui.settingsOpen = true }
        function close(): void { Ui.settingsOpen = false }
        function toggleRadialHub(): void { Ui.radialHold = false; Ui.radialOpen = !Ui.radialOpen }
        function openRadialHold(): void { Ui.radialHold = true; Ui.radialOpen = true }
        function releaseRadialHold(): void { if (Ui.radialOpen && Ui.radialHold) Ui.radialHoldRelease(); else { Ui.radialHold = false; Ui.radialOpen = false } }
    }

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

                    // Header + quick triggers
                    RowLayout {
                        Layout.fillWidth: true; spacing: 5
                        ColumnLayout {
                            Layout.fillWidth: true; spacing: 1
                            CustomizerLabel { text: "SYS.CFG // CUSTOMIZER"; font.pixelSize: Theme.sizeLg }
                            CustomizerLabel { text: (root.bar().shape || "islands").toUpperCase() + " · BOT:" + (ShellState.bar("bottom").mode || "off").toUpperCase(); color: Theme.muted; font.pixelSize: Theme.sizeXs }
                        }
                        CustomizerChoice { text: "◎ HUB"; active: Ui.radialOpen; Layout.fillWidth: false; implicitWidth: 54; implicitHeight: 20; onPicked: Ui.radialOpen = !Ui.radialOpen }
                        CustomizerChoice { text: ":: EDIT"; active: Ui.editMode; Layout.fillWidth: false; implicitWidth: 58; implicitHeight: 20; onPicked: Ui.editMode = !Ui.editMode }
                        CustomizerLabel { text: "✕"; color: Theme.muted; font.pixelSize: Theme.sizeMd
                                          MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: Ui.settingsOpen = false } }
                    }
                    HazardBar { Layout.fillWidth: true; implicitHeight: 3; variant: "signal"; intensity: 0.9
                                visible: (ShellState.barValue(root.barId, "chamferSize") || 0) > 0 }

                    // 6 Modular Tabs
                    RowLayout {
                        Layout.fillWidth: true; spacing: 3
                        Repeater {
                            model: [ { v: "bar", t: "BAR/FX" }, { v: "geometry", t: "SHAPE" }, { v: "theme", t: "THEME" },
                                     { v: "frames", t: "FRAMES" }, { v: "hypr", t: "HYPR" }, { v: "radial", t: "RADIAL" } ]
                            CustomizerChoice { required property var modelData; text: modelData.t; implicitHeight: 21
                                               active: root.activeTab === modelData.v; onPicked: Ui.settingsTab = modelData.v }
                        }
                    }

                    // Collapsible Presets strip
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 20 + (root.presetsOpen ? presetGrid.implicitHeight + 8 : 0)
                        color: Theme.base; border.width: 1; border.color: Theme.hairline
                        Item {
                            width: parent.width; height: 20
                            RowLayout {
                                x: 8; width: parent.width - 16; height: 20
                                CustomizerLabel { text: (root.presetsOpen ? "▾ " : "▸ ") + "PRESETS"; color: Theme.muted; font.pixelSize: Theme.sizeXs; Layout.fillWidth: true }
                                CustomizerLabel { text: "9 SHELL PROFILES"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
                            }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.presetsOpen = !root.presetsOpen }
                        }
                        GridLayout {
                            id: presetGrid; visible: root.presetsOpen
                            x: 6; y: 24; width: parent.width - 12; columns: 3; rowSpacing: 3; columnSpacing: 3
                            Repeater {
                                model: [ { v: "minimal-islands", t: "MINIMAL" }, { v: "cyber-cockpit", t: "COCKPIT" }, { v: "glass-pills", t: "GLASS PILLS" },
                                         { v: "brutalist", t: "BRUTALIST" }, { v: "hud-max", t: "HUD MAX" }, { v: "whisper-minimal", t: "WHISPER" },
                                         { v: "rounded-islands", t: "ROUNDED" }, { v: "tactical-cockpit", t: "TACTICAL" }, { v: "monochrome-wireframe", t: "MONO" } ]
                                CustomizerChoice { required property var modelData; text: modelData.t; onPicked: ShellState.applyPreset(modelData.v) }
                            }
                        }
                    }

                    // Sub-tabs (loaded modularly from modules/customizer/)
                    BarDecalsTab { visible: root.activeTab === "bar";      ctx: root }
                    GeometryTab  { visible: root.activeTab === "geometry"; ctx: root }
                    ThemeTab     { visible: root.activeTab === "theme";    ctx: root }
                    FramesTab    { visible: root.activeTab === "frames";   ctx: root }
                    HyprTab      { visible: root.activeTab === "hypr";     ctx: root }
                    RadialHubTab { visible: root.activeTab === "radial";   ctx: root }

                    Rectangle { Layout.fillWidth: true; height: 1; color: Theme.hairline }
                    RowLayout {
                        Layout.fillWidth: true; spacing: 6
                        CustomizerChoice { text: "↺ SAFE RESET"; onPicked: root.risky("Reset to safe defaults", () => ShellState.resetSafe()) }
                        CustomizerChoice { text: "CLOSE  [ESC]"; onPicked: Ui.settingsOpen = false }
                    }
                }
            }
        }
    }

    // 10s auto-revert safety toast
    PanelWindow {
        visible: root.countdown > 0
        screen: root.screenNow
        anchors.bottom: true
        margins.bottom: ShellState.bottomBarReservedHeight + 40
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
                CustomizerLabel { text: "[LAYOUT UPDATED // AUTO-REVERT IN " + String(root.countdown).padStart(2, "0") + "s]"; font.pixelSize: Theme.sizeSm }
                CustomizerLabel { text: root.riskText; color: Theme.muted; font.pixelSize: Theme.sizeXs; font.weight: Font.Medium }
            }
            Row {
                anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter; spacing: 6
                Rectangle { width: 104; height: 22; color: Theme.signal
                    CustomizerLabel { anchors.centerIn: parent; text: "KEEP CHANGES"; color: Theme.base }
                    MouseArea { anchors.fill: parent; onClicked: root.keep() } }
                Rectangle { width: 60; height: 22; color: "transparent"
                    CustomizerLabel { anchors.centerIn: parent; text: "REVERT" }
                    MouseArea { anchors.fill: parent; onClicked: root.revert() } }
            }
        }
    }
}
