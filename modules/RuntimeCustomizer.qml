pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import qs.components
import qs.modules.customizer
import "../services/state/StateDiff.js" as SD

// RuntimeCustomizer — slim host for "SYS.CFG // LIVE CUSTOMIZER".
// Sub-tabs live in modules/customizer/: BarDecalsTab, GeometryTab, ThemeTab, FramesTab, HyprTab.
Scope {
    id: root
    readonly property string barId: "top"
    readonly property var screenNow: {
        const m = Hyprland.focusedMonitor
        return Quickshell.screens.find(s => m && s.name === m.name) || Quickshell.screens[0]
    }

    // ── shared state & helpers passed to sub-tabs via `ctx: root` ──
    function g(key) { return ShellState.barValue(barId, key) }
    function setG(key, v) {
        const scope = ShellState.sourceOf(barId, "", key) === "bar" ? "bars." + barId : "global"
        ShellState.set("geometry", scope + "." + key, v)
    }
    readonly property var resetDomains: ["theme", "geometry", "layout", "hud", "decals", "hypr"]
    function previewPreset(name, label) { risky("Apply " + label + " preset", () => ShellState.applyPreset(name)) }
    function bar() { return ShellState.bar(barId) }
    function setBar(key, v) { ShellState.set("layout", "bars." + barId + "." + key, v) }

    // 10s risky change safety auto-revert
    property var snapshot: null
    property string riskText: ""
    property int countdown: 0
    function risky(text, apply) {
        if (!snapshot) {
            const before = {}
            for (const domain of resetDomains) before[domain] = ShellState.clone(ShellState[domain])
            snapshot = before
        }
        apply()
        let n = 0
        for (const d of ["theme", "geometry", "layout"]) n += SD.count(snapshot[d], ShellState[d])
        riskText = text + (n > 0 ? " · " + n + " VALUES" : "")
        countdown = 10; tick.restart()
    }
    function keep() { snapshot = null; countdown = 0; tick.stop() }
    function revert() {
        if (snapshot) {
            const refreshHypr = JSON.stringify(snapshot.hypr) !== JSON.stringify(ShellState.hypr)
                || JSON.stringify(snapshot.geometry.hyprPersist) !== JSON.stringify(ShellState.geometry.hyprPersist)
            hyprTimer.stop()
            hyprPending = ({})
            for (const domain of resetDomains) {
                ShellState[domain] = snapshot[domain]
                ShellState.scheduleSave(domain)
            }
            if (refreshHypr) Hypr.refreshRuntime()
        }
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
    readonly property int gapsOut: Hypr.baselineGaps
    readonly property int gapsIn: Hypr.edgeValue(Hypr.decorationValue("gaps_in", 6), "top")
    readonly property int rounding: Number(Hypr.decorationValue("rounding", 4))
    readonly property real roundingPower: Number(Hypr.decorationValue("rounding_power", 2))
    readonly property int borderSize: Number(Hypr.decorationValue("border_size", 1))
    readonly property string activeBorderRole: ((ShellState.geometry || {}).hyprBorder || {}).active || "auto"
    readonly property string inactiveBorderRole: ((ShellState.geometry || {}).hyprBorder || {}).inactive || "auto"
    readonly property int borderAngle: ((ShellState.geometry || {}).hyprBorder || {}).angle || 0

    function applyHyprBorder(which, role, angle) {
        const hb = Object.assign({ active: activeBorderRole, inactive: inactiveBorderRole, angle: borderAngle }, (ShellState.geometry || {}).hyprBorder || {})
        if (which === "active") hb.active = role
        else if (which === "inactive") hb.inactive = role
        else if (which === "angle") hb.angle = angle
        ShellState.set("geometry", "hyprBorder", hb)

        const key = which === "inactive" ? "general:col:inactive_border" : "general:col:active_border"
        const r = which === "inactive" ? hb.inactive : hb.active
        if (r === "auto") {
            const pending = Object.assign({}, hyprPending)
            delete pending[key]
            hyprPending = pending
            Hypr.persist({ [key]: undefined })
            Hypr.refreshRuntime()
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

    // Normalize legacy tab names seamlessly
    readonly property int changedCount: ShellState.diffCount("theme") + ShellState.diffCount("geometry") + ShellState.diffCount("layout")
    function resetDomain(file, label) { risky("Reset " + label, () => ShellState.resetDomain(file)) }

    // five plain tabs; old names (and search entries from the sub-tabs) map onto them
    readonly property string activeTab: {
        const t = Ui.settingsTab || "home"
        if (t === "modules" || t === "bar") return "bar"
        if (t === "geometry" || t === "theme" || t === "look" || t === "decals") return "look"
        if (t === "hyprland" || t === "hypr" || t === "windows") return "hypr"
        if (t === "hud" || t === "frames") return "frames"
        return "home"
    }

    IpcHandler {
        target: "cfg"
        function toggle(): void { Ui.settingsOpen = !Ui.settingsOpen }
        function open(tab: string): void {
            if (tab) { Ui.settingsTab = tab; flick.contentY = 0 }
            Ui.settingsOpen = true
        }
        function close(): void { Ui.settingsOpen = false }
        function find(q: string): void { Ui.settingsOpen = true; Ui.settingsQuery = q; settingsSearch.focusInput() }
    }

    PanelWindow {
        id: panel
        visible: Ui.settingsOpen
        screen: root.screenNow
        // full-screen transparent layer; the chassis is what moves, so dragging never fights the compositor
        anchors { top: true; bottom: true; left: true; right: true }
        readonly property string outputName: screen ? screen.name : ""
        readonly property real homeX: Math.ceil(ShellState.bezelWidth) + 8
        readonly property real homeY: Math.max(ShellState.barExclusiveExtent("top", panel.outputName), ShellState.bezelCutTop, ShellState.barInFrame("top") ? 0 : ShellState.topBarReservedHeight) + 6
        readonly property real maxX: Math.max(4, panel.width - chassis.width - 4)
        readonly property real maxY: Math.max(4, panel.height - 160)
        function targetX() { return Math.max(4, Math.min(panel.maxX, Ui.settingsX >= 0 ? Ui.settingsX : panel.homeX)) }
        function targetY() { return Math.max(4, Math.min(panel.maxY, Ui.settingsY >= 0 ? Ui.settingsY : panel.homeY)) }
        function moveTo(x, y) {
            Ui.settingsX = Math.max(4, Math.min(panel.maxX, x))
            Ui.settingsY = Math.max(4, Math.min(panel.maxY, y))
            posSave.restart()
        }
        function resetPos() { Ui.settingsX = -1; Ui.settingsY = -1; Ui.settingsW = -1; Ui.settingsH = -1; posSave.restart() }
        function resizeTo(w, h) {
            if (w > 0) Ui.settingsW = Math.max(320, Math.min(560, w, panel.width - 16))
            if (h > 0) Ui.settingsH = Math.max(160, Math.min(h, panel.height - panel.targetY() - 8))
            posSave.restart()
        }
        exclusionMode: ExclusionMode.Ignore
        mask: Region { x: chassis.x; y: chassis.y; width: chassis.width; height: chassis.height }
        color: "transparent"
        WlrLayershell.namespace: "chameleon-cfg"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

        FileView {
            id: posFile
            path: Quickshell.env("HOME") + "/.local/state/chameleon/settings-window.json"
            atomicWrites: true
            printErrors: false
            onLoaded: {
                try {
                    const j = JSON.parse(posFile.text())
                    if (Number.isFinite(j.x) && Number.isFinite(j.y)) { Ui.settingsX = j.x; Ui.settingsY = j.y }
                    if (Number.isFinite(j.w)) Ui.settingsW = j.w
                    if (Number.isFinite(j.h)) Ui.settingsH = j.h
                    Ui.settingsAdvanced = j.adv === true
                    Ui.settingsTipsSeen = j.tips === true
                } catch (e) {}
            }
        }
        Connections {
            target: Ui
            function onSettingsAdvancedChanged() { posSave.restart() }
            function onSettingsTipsSeenChanged() { posSave.restart() }
        }
        Timer {
            id: posSave; interval: 400
            onTriggered: posFile.setText(JSON.stringify({
                x: Math.round(Ui.settingsX), y: Math.round(Ui.settingsY),
                w: Math.round(Ui.settingsW), h: Math.round(Ui.settingsH),
                adv: Ui.settingsAdvanced, tips: Ui.settingsTipsSeen
            }) + "\n")
        }

        AdaptiveContainer {
            id: chassis
            barId: root.barId
            x: panel.targetX()
            y: panel.targetY()
            width: Ui.settingsW > 0
                 ? Math.max(320, Math.min(560, Ui.settingsW, panel.width - 16))
                 : Math.max(220, Math.min(416, panel.width - 24 - 2 * ShellState.bezelWidth))
            height: Ui.settingsH > 0
                  ? Math.max(160, Math.min(Ui.settingsH, panel.height - y - 8))
                  : Math.min(panel.height - y - 8, navigation.implicitHeight + content.implicitHeight + 32)
            chamfer: Math.min(ShellState.barValue(root.barId, "chamferSize") || 0, 16)
            radius: Math.min(inh("cornerRadius", 8), 12)   // a pill bar (radius 999) must not turn the panel into a capsule
            panelOpacity: 0.97
            fillMode: "solid"
            focus: true
            onVisibleChanged: if (visible) forceActiveFocus()
            Keys.onEscapePressed: Ui.settingsOpen = false
            Keys.onPressed: (event) => { if (event.key === Qt.Key_K && (event.modifiers & Qt.ControlModifier)) { settingsSearch.focusInput(); event.accepted = true } }

            ColumnLayout {
                id: navigation
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.margins: 12
                spacing: 7

                // Header + quick triggers
                RowLayout {
                    Layout.fillWidth: true; spacing: 5
                    ColumnLayout {
                        id: titleCol
                        Layout.fillWidth: true; Layout.minimumWidth: 40; spacing: 1   // the subtitle elides; the chips keep their width
                        CustomizerLabel { text: ":: SYS.CFG"; font.pixelSize: Theme.sizeLg }
                        CustomizerLabel {
                            text: (root.bar().shape || "islands").toUpperCase() + " · BOTTOM " + (ShellState.bar("bottom").mode || "off").toUpperCase()
                                  + (root.changedCount > 0 ? " · " + root.changedCount + " CHANGED" : "")
                            color: Theme.muted; font.pixelSize: Theme.sizeRead
                            Layout.fillWidth: true; elide: Text.ElideRight   // "· 19 CHANGED" pushed the header (and every row under it) off the panel
                        }

                        // drag the whole panel by its header (the chassis moves inside a fixed full-screen layer)
                        DragHandler {
                            target: null
                            property real startX: 0
                            property real startY: 0
                            onActiveChanged: {
                                if (active) { startX = chassis.x; startY = chassis.y }
                                else posSave.restart()
                            }
                            onTranslationChanged: if (active) panel.moveTo(startX + translation.x, startY + translation.y)
                        }
                        HoverHandler { cursorShape: Qt.SizeAllCursor }
                    }
                    CustomizerChoice { text: "ADVANCED"; active: Ui.settingsAdvanced; hint: "Show every option (search finds them either way)"; Layout.fillWidth: false; implicitWidth: 70; implicitHeight: 20; onPicked: Ui.settingsAdvanced = !Ui.settingsAdvanced }
                    CustomizerChoice { text: "HOME"; hint: "Reset the panel position and size"; Layout.fillWidth: false; implicitWidth: 40; implicitHeight: 20; onPicked: panel.resetPos() }
                    CustomizerChoice { text: "EDIT"; hint: "Toggle bar editing and drag modules between sections"; active: Ui.editMode; Layout.fillWidth: false; implicitWidth: 58; implicitHeight: 20; onPicked: Ui.editMode = !Ui.editMode }
                    CustomizerChoice { text: "✕"; hint: "Close settings"; Layout.fillWidth: false; implicitWidth: 24; onPicked: Ui.settingsOpen = false }
                }

                // 5 Modular Tabs
                RowLayout {
                    Layout.fillWidth: true; spacing: 3
                    Repeater {
                        model: [ { v: "home", t: "HOME" }, { v: "bar", t: "BAR" }, { v: "look", t: "LOOK" },
                                 { v: "frames", t: "FRAMES" }, { v: "hypr", t: "WINDOWS" } ]
                        CustomizerChoice { required property var modelData; text: modelData.t; implicitHeight: 21
                                           active: root.activeTab === modelData.v; onPicked: { Ui.settingsTab = modelData.v; flick.contentY = 0 } }
                    }
                }
                SettingsSearchField { id: settingsSearch; onAccepted: searchPopup.jumpCurrent() }
            }

            Flickable {
                id: flick
                anchors.top: navigation.bottom
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.margins: 12
                anchors.topMargin: 8
                contentWidth: width
                contentHeight: content.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                flickableDirection: Flickable.VerticalFlick
                readonly property Item focusTarget: Window.window?.activeFocusItem || null
                onFocusTargetChanged: {
                    let item = focusTarget
                    while (item && item !== content) item = item.parent
                    if (!item) return
                    const y = focusTarget.mapToItem(content, 0, 0).y
                    const bottom = y + focusTarget.height
                    if (y < contentY) contentY = Math.max(0, y - 4)
                    else if (bottom > contentY + height)
                        contentY = Math.min(Math.max(0, contentHeight - height), bottom - height + 4)
                }
                Controls.ScrollBar.vertical: Controls.ScrollBar { width: 6; policy: Controls.ScrollBar.AsNeeded }

                ColumnLayout {
                    id: content
                    width: flick.width - 6
                    spacing: 16

                    FirstRunTips {}

                    // Sub-tabs (loaded modularly from modules/customizer/)
                    HomeTab      { visible: root.activeTab === "home";     ctx: root }
                    BarDecalsTab { visible: root.activeTab === "bar";      ctx: root }
                    ColumnLayout {                                  // LOOK: colours, glass, motion, corners, borders
                        id: lookTab
                        readonly property var ctx: root
                        readonly property string settingsTab: "look"
                        visible: root.activeTab === "look"
                        Layout.fillWidth: true
                        spacing: 16
                        ThemeTab     { ctx: root }
                        DecalsFxCard { tab: lookTab }
                        GeometryTab  { ctx: root }
                    }
                    FramesTab    { visible: root.activeTab === "frames";   ctx: root }
                    HyprTab      { visible: root.activeTab === "hypr";     ctx: root }

                    Rectangle { Layout.fillWidth: true; height: 1; color: Theme.hairline }
                    RowLayout {
                        Layout.fillWidth: true; spacing: 4
                        CustomizerChoice { text: "↺ THEME"; hint: "Reset colours, contrast and motion to factory defaults"; onPicked: root.resetDomain("theme", "theme") }
                        CustomizerChoice { text: "↺ SHAPE"; hint: "Reset corner, border and notch geometry"; onPicked: root.resetDomain("geometry", "shape") }
                        CustomizerChoice { text: "↺ LAYOUT"; hint: "Reset bar modules, shapes and presets"; onPicked: root.resetDomain("layout", "layout") }
                    }
                    RowLayout {
                        Layout.fillWidth: true; spacing: 6
                        CustomizerChoice { text: "↺ SAFE RESET"; hint: "Restore all shell defaults. You have 10 seconds to undo."; onPicked: root.risky("Reset to safe defaults", () => { ShellState.resetSafe(); Hypr.refreshRuntime() }) }
                        CustomizerChoice { text: "CONFIG"; hint: "Open the state folder"; onPicked: Quickshell.execDetached(["xdg-open", ShellState.dir]) }
                        CustomizerChoice { text: "CLOSE  [ESC]"; onPicked: Ui.settingsOpen = false }
                    }
                }
            }

            PanelResizeGrips { panel: panel }
            SettingsSearchPopup { id: searchPopup; flick: flick; contentArea: content; below: navigation }
        }
    }

    AutoRevertToast {
        targetScreen: root.screenNow
        countdown: root.countdown
        riskText: root.riskText
        onKeep: root.keep()
        onRevert: root.revert()
    }
}
