// Chameleon Shell — entry point.   Run:  qs -p ~/.config/quickshell/chameleon
//
// IPC (also for keybinds):
//   qs ipc -p ~/.config/quickshell/chameleon call chameleon preset minimal-islands
//   qs ipc -p … call chameleon set geometry global.cornerRadius 18      (value is JSON: 18, "glass", true, [..])
//   qs ipc -p … call chameleon get layout bars.top.shape
//   qs ipc -p … call chameleon resetSafe                                  (panic recovery)
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.services
import qs.modules

ShellRoot {
    Variants {
        id: bars
        model: Quickshell.screens
        DynamicBar {
            required property var modelData
            screen: modelData
        }
    }
    Variants {
        model: Quickshell.screens
        DecalLayer {
            required property var modelData
            screen: modelData
        }
    }
    Variants {
        model: Quickshell.screens
        WindowFocusOverlay {
            required property var modelData
            screen: modelData
        }
    }

    RuntimeCustomizer {}
    LiveBarEditor {}

    IpcHandler {
        target: "chameleon"
        function preset(name: string): void { ShellState.applyPreset(name) }
        function set(file: string, path: string, json: string): void {
            let v
            try { v = JSON.parse(json) } catch (e) { v = json }
            ShellState.set(file, path, v)
        }
        // same as set, but the JSON is base64 (qs ipc splits arguments on commas): `… setb64 layout bars.top.left $(echo -n '["clock"]' | base64 -w0)`
        function setb64(file: string, path: string, b64: string): void { ShellState.set(file, path, JSON.parse(Qt.atob(b64))) }
        function unset(file: string, path: string): void { ShellState.set(file, path, undefined) }
        function get(file: string, path: string): string { return JSON.stringify(ShellState.get(file, path)) }
        function resetSafe(): void { ShellState.resetSafe() }
        function edit(): void { Ui.editMode = !Ui.editMode }
        // open/close the media & telemetry drawer on the focused screen
        function drawer(): void {
            const m = Hyprland.focusedMonitor
            const b = bars.instances.find(i => m && i.screen && i.screen.name === m.name) || bars.instances[0]
            if (b) b.drawerOpen = !b.drawerOpen
        }
    }
}
