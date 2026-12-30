pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import qs.components

// SetupsPanel — Super+U: pick a workspace setup from ~/.config/hypr/setups.json (code, gaming, study, chill).
// Lists with `tools/setups.py list`, launches with `tools/setups.py <id>` (the script opens the apps and turns on its modes).
// Keyboard: ↑↓ / JK / Tab to select, Enter to launch, Esc closes.
Scope {
    id: root
    readonly property string script: Quickshell.shellDir + "/tools/setups.py"
    readonly property var screenNow: {
        const m = Hyprland.focusedMonitor
        return Quickshell.screens.find(s => m && s.name === m.name) || Quickshell.screens[0]
    }
    property var setups: []
    readonly property var mergedSetups: {
        const seen = {}
        const out = []
        for (const s of setups) { if (s && s.id) { seen[s.id] = true; out.push(s) } }
        for (const u of (SessionService.sessions || [])) { if (u && u.id && !seen[u.id]) { seen[u.id] = true; out.push(u) } }
        return out
    }
    property string error: ""

    function launch(i) {
        const s = mergedSetups[i]
        if (!s) return
        Ui.setupsOpen = false
        if (s.userSaved) SessionService.restore(s.id)
        else Quickshell.execDetached(["python3", root.script, s.id])
    }

    Connections {
        target: Ui
        function onSetupsOpenChanged() {
            // a restore that went wrong after the panel closed is still told on the next opening; good news is not
            if (!Ui.setupsOpen || !SessionService.statusFault) SessionService.status = ""
            if (!Ui.setupsOpen) return
            lister.running = true
            SessionService.refresh()
        }
    }
    Process {
        id: lister
        command: ["python3", root.script, "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const list = JSON.parse(text)
                    if (!Array.isArray(list)) throw new Error()
                    root.setups = list.filter(s => s && typeof s.id === "string" && s.id)
                    root.error = ""
                }
                catch (e) { root.setups = []; root.error = "setups.json unreadable" }
            }
        }
        onExited: code => { if (code !== 0) root.error = "setups.json could not be read" }
    }

    LazyLoader {
        active: Ui.setupsOpen
        PanelWindow {
            id: win
            visible: Ui.setupsOpen
            Component.onCompleted: { sheet.reset(); sheet.forceActiveFocus() }
            screen: root.screenNow
            readonly property real room: Shadows.room      // around the panel, for its shadow
            implicitWidth: sheet.implicitWidth + 2 * room
            implicitHeight: sheet.implicitHeight + 2 * room
            mask: Region { item: sheet }
            exclusiveZone: 0
            color: "transparent"
            WlrLayershell.namespace: "chameleon-setups"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

            HyprlandFocusGrab { windows: [win]; active: win.visible; onCleared: Ui.setupsOpen = false }

            PanelShadows {}
            SetupsSheet {
                id: sheet; casts: true
                anchors { fill: parent; margins: win.room }
                focus: true
                setups: root.mergedSetups
                status: root.error ? "[!] " + root.error : lister.running ? qsTr("Loading…") : qsTr("Nothing saved yet. Arrange your windows, then choose Save these windows.")
                onDismiss: Ui.setupsOpen = false
                onLaunch: index => root.launch(index)
                notice: SessionService.status
                onSaveSessionRequested: SessionService.saveCurrent("", ContextProfile.current)
                onRemoveRequested: id => SessionService.remove(id)
                onChoose: mode => {
                    const error = ShellState.set("layout", "contextProfile", mode)
                    if (!error) Ui.setupsOpen = false
                    else console.warn(error)
                }
            }
        }
    }
}
