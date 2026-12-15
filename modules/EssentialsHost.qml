pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import "essentials"

// EssentialsHost — lazy Wayland hosts and `essentials` IPC handler for desktop utilities.
Scope {
    id: root

    Component.onCompleted: {
        InputWatchService.refreshDevices()
        DriveService.refresh()
        DisplayService.refresh()
    }

    PolkitOverlay { id: polkit }
    DriveToast {}

    LazyLoader { active: Ui.keybindsOpen; source: Qt.resolvedUrl("essentials/KeybindsSheet.qml") }
    LazyLoader { active: Ui.drivesOpen; source: Qt.resolvedUrl("essentials/DrivesPopup.qml") }
    LazyLoader { active: Ui.tasksOpen; source: Qt.resolvedUrl("essentials/TaskManagerDrawer.qml") }
    LazyLoader { active: Ui.altTabOpen; source: Qt.resolvedUrl("essentials/AltTabSwitcher.qml") }
    LazyLoader { active: Ui.displaysOpen; source: Qt.resolvedUrl("essentials/DisplayPopup.qml") }
    LazyLoader { active: Ui.colorPickerOpen; source: Qt.resolvedUrl("essentials/ColorPickerPopup.qml") }
    LazyLoader { active: Ui.pinnedSnips.length > 0; source: Qt.resolvedUrl("essentials/PinnedSnipHost.qml") }
    LazyLoader { active: Boolean((ShellState.layout.appDock || {}).enabled); source: Qt.resolvedUrl("essentials/AppDock.qml") }

    IpcHandler {
        target: "essentials"
        function keybinds(): void { Ui.keybindsOpen = !Ui.keybindsOpen }
        function safeReset(): string {
            ShellState.set("layout", "bars.top.enabled", true)
            ShellState.set("layout", "bars.top.mode", "normal")
            ShellState.set("layout", "bars.top.shape", "islands")
            ShellState.set("layout", "contextProfile", "off")
            WidgetLayoutService.editMode = false
            InputWatchService.osdRequested("SAFE", 1, true, "BAR RESTORED")
            return "OK"
        }
        function drives(): void { Ui.drivesOpen = !Ui.drivesOpen }
        function tasks(): void { Ui.tasksOpen = !Ui.tasksOpen }
        function displays(): void { Ui.displaysOpen = !Ui.displaysOpen }
        function alttab(dir: string): void {
            if (dir === "toggle") { Ui.altTabOpen = !Ui.altTabOpen; return }
            Ui.altTabStepDir = dir === "prev" ? -1 : 1
            if (!Ui.altTabOpen) Ui.altTabOpen = true
            else Ui.altTabStepSeq += 1
        }
        function colorpick(): void { ColorPickService.pick() }
        function colorPopup(): void { Ui.colorPickerOpen = !Ui.colorPickerOpen }
        function pin(path: string): void { Ui.pinSnip(path) }
        function unpinAll(): void { Ui.clearSnips() }
        function dock(): string {
            const on = !((ShellState.layout.appDock || {}).enabled === true)
            ShellState.set("layout", "appDock.enabled", on)
            return on ? "ON" : "OFF"
        }
        function kbLayout(): string { InputWatchService.cycleLayout(); return InputWatchService.layoutCode }
        function polkitState(): string { return (polkit.registered ? "registered" : "unregistered") + " active=" + (polkit.active ? 1 : 0) }
        function osd(kind: string): void {
            if (kind === "mic") {
                const live = !AudioService.micMuted
                InputWatchService.osdRequested("MIC", live ? 1 : 0, live, live ? qsTr("LIVE") : qsTr("MUTED"))
            } else if (kind === "caps") {
                InputWatchService.osdRequested("CAPS", InputWatchService.capsOn ? 1 : 0, InputWatchService.capsOn, InputWatchService.capsOn ? qsTr("LOCK ON") : qsTr("LOCK OFF"))
            } else if (kind === "kbd") {
                InputWatchService.osdRequested("KBD", InputWatchService.kbdBacklight, InputWatchService.kbdBacklight > 0, "")
            } else if (kind === "keymap") {
                InputWatchService.osdRequested("KEYMAP", 0, true, InputWatchService.layoutCode + " · " + InputWatchService.layoutName)
            }
        }
    }
}
