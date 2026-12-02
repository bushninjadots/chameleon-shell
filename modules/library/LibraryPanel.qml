pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services

// LibraryPanel — Loader-gated overlay for the Safe Library Companion (`chameleon library`).
// Zero idle memory or background processes while Ui.libraryOpen is false.
Scope {
    id: panelScope

    Loader {
        id: gate
        active: Ui.libraryOpen
        sourceComponent: PanelWindow {
            id: win
            screen: {
                const m = Hyprland.focusedMonitor
                return Quickshell.screens.find(s => m && s.name === m.name) || Quickshell.screens[0]
            }
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            WlrLayershell.namespace: "chameleon-library"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

            HyprlandFocusGrab { windows: [win]; active: win.visible; onCleared: Ui.libraryOpen = false }

            Component.onCompleted: {
                LibraryService.users += 1
                if (Ui.libraryQuery) {
                    view.activeTab = "online"
                    view.queryText = Ui.libraryQuery
                    LibraryService.searchOnline(Ui.libraryQuery, view.sourceFilter)
                }
                view.focusSearch()
            }
            Component.onDestruction: LibraryService.users = Math.max(0, LibraryService.users - 1)

            Rectangle { anchors.fill: parent; color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.42) }
            MouseArea {
                anchors.fill: parent
                Accessible.role: Accessible.Button
                Accessible.name: "Close library panel"
                Accessible.onPressAction: Ui.libraryOpen = false
                onClicked: Ui.libraryOpen = false
            }

            LibraryView {
                id: view
                anchors.centerIn: parent
                width: Math.min(920, Math.max(360, win.width - 48))
                height: Math.min(620, Math.max(320, win.height - 96))
                onCloseRequested: Ui.libraryOpen = false
            }
        }
    }
}
