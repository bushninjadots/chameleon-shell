pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

// Overview IPC — registered once by shell.qml; each call targets the focused screen's bar.
Scope {
    id: root
    required property var host

    Connections {
        target: Ui
        function onControlCentreAsked() { const b = root.host.bentoBar(); if (b && !b.bentoView) { b.syncBentoHost(); b.toggleBento("home") } }
    }
    IpcHandler {
        target: "overview"
        function toggle(): void { const b = root.host.focusedBar(), t = root.host._ov(b); if (t) b.popouts.toggle("overview", t.item, t.host, false) }
        function open(): void { const b = root.host.focusedBar(), t = root.host._ov(b); if (t && (!b.popouts.open || b.popouts.current !== "overview")) b.popouts.toggle("overview", t.item, t.host, false) }
        function close(): void { const b = root.host.focusedBar(); if (b && b.popouts && b.popouts.open && b.popouts.current === "overview") b.popouts.close() }
        // style("strip" | "pins") sets the focused bar's overview style; any other argument (e.g. "") only reads it
        function style(next: string): string {
            const t = root.host._ov(root.host.focusedBar()), m = t && t.item ? t.item : null
            if (!m) return ""
            if ((next === "strip" || next === "pins") && m.moduleKey) {
                const err = ShellState.setModule(m.moduleKey, "style", next)
                return err ? String(err) : next
            }
            return m.overviewStyle
        }
    }
}
