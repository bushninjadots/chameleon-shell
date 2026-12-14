pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "./widgets/WidgetLayoutMath.js" as WM

// WidgetLayoutService — manages per-monitor desktop widget placement, edit mode, and HudState persistence.
Singleton {
    id: root
    property bool editMode: false
    property string selectedId: ""
    readonly property var catalog: WM.CATALOG
    readonly property var presets: WM.PRESETS
    readonly property var allByOutput: (ShellState.hud && ShellState.hud.desktopWidgets) || ({})
    readonly property bool hasAny: Object.keys(allByOutput).some(k => Array.isArray(allByOutput[k]) && allByOutput[k].length > 0)

    function _defaultBounds(m) {
        return { x: 24, y: 56, w: ((m && m.width) || 1920) - 48, h: ((m && m.height) || 1080) - 80 }
    }

    function widgetsFor(output) {
        const list = allByOutput[String(output || "")]
        return Array.isArray(list) ? list : []
    }

    function _write(output, nextList) {
        const out = String(output || "")
        if (!out) return
        const nextMap = ShellState.clone(allByOutput || {})
        nextMap[out] = nextList
        ShellState.set("hud", "desktopWidgets", nextMap)
    }

    function add(output, type, bounds) {
        const list = widgetsFor(output)
        const next = WM.addWidget(list, type, bounds)
        _write(output, next)
        if (next.length) selectedId = next[next.length - 1].id
    }

    function update(output, id, patch, bounds) {
        _write(output, WM.updateWidget(widgetsFor(output), id, patch, bounds))
    }

    function remove(output, id) {
        if (selectedId === id) selectedId = ""
        _write(output, WM.removeWidget(widgetsFor(output), id))
    }

    function clear(output) {
        selectedId = ""
        _write(output, [])
    }

    function applyPreset(output, presetId, bounds) {
        const next = WM.applyPreset(presetId, bounds)
        if (!next) return false
        selectedId = next.length ? next[0].id : ""
        _write(output, next)
        return true
    }

    IpcHandler {
        target: "widgets"
        function edit(): void { root.editMode = !root.editMode }
        function add(type: string): string {
            const m = Hyprland.focusedMonitor || Quickshell.screens[0]
            if (!m) return "ERR: no monitor"
            root.add(m.name, type || "clock", root._defaultBounds(m))
            return "OK"
        }
        function preset(name: string): string {
            const m = Hyprland.focusedMonitor || Quickshell.screens[0]
            if (!m) return "ERR: no monitor"
            return root.applyPreset(m.name, name, root._defaultBounds(m)) ? "OK" : "ERR: unknown preset '" + name + "'"
        }
        function clear(output: string): void {
            const name = output || (Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : "")
            if (name) root.clear(name)
        }
    }
}
