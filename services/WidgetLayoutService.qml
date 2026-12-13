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
    readonly property var allByOutput: (ShellState.hud && ShellState.hud.desktopWidgets) || ({})
    readonly property bool hasAny: Object.keys(allByOutput).some(k => Array.isArray(allByOutput[k]) && allByOutput[k].length > 0)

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

    IpcHandler {
        target: "widgets"
        function edit(): void { root.editMode = !root.editMode }
        function add(type: string): string {
            const m = Hyprland.focusedMonitor || Quickshell.screens[0]
            if (!m) return "ERR: no monitor"
            root.add(m.name, type || "clock", { x: 24, y: 56, w: (m.width || 1920) - 48, h: (m.height || 1080) - 80 })
            return "OK"
        }
        function clear(output: string): void {
            const name = output || (Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : "")
            if (name) root.clear(name)
        }
    }
}
