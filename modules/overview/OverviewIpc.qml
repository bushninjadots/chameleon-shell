pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io

// Overview IPC — registered once by shell.qml; each call targets the focused screen's bar.
Scope {
    id: root
    required property var host

    IpcHandler {
        target: "overview"
        function toggle(): void { const b = root.host.focusedBar(), t = root.host._ov(b); if (t) b.popouts.toggle("overview", t.item, t.host, false) }
        function open(): void { const b = root.host.focusedBar(), t = root.host._ov(b); if (t && (!b.popouts.open || b.popouts.current !== "overview")) b.popouts.toggle("overview", t.item, t.host, false) }
        function close(): void { const b = root.host.focusedBar(); if (b && b.popouts && b.popouts.open && b.popouts.current === "overview") b.popouts.close() }
        function style(next: string): string { const t = root.host._ov(root.host.focusedBar()); return t && t.item ? t.item.overviewStyle : "pins" }
    }
}
