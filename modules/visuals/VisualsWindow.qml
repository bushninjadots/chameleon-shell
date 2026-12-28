import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.components

// VisualsWindow — the visualiser screen over everything on one screen. It exists from the moment it is opened until it has
// closed again (PenSurfaces), keeps the keyboard, and keeps the screen awake while music plays.
PanelWindow {
    id: win
    screen: Quickshell.screens.find(s => s.name === VisualsState.screenName) || Quickshell.screens[0]
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    mask: VisualsState.open ? null : letGo       // closing: clicks go to what lies under it
    Region { id: letGo }
    WlrLayershell.namespace: "chameleon-visuals"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: VisualsState.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    IdleInhibitor { window: win; enabled: VisualsState.open && MprisService.playing }
    UsersDemand { service: MprisService }
    VisualsScreen {
        anchors.fill: parent
        open: VisualsState.open && win.width > 0 && win.backingWindowVisible
        output: win.screen ? win.screen.name : ""
        ratio: win.screen ? win.screen.devicePixelRatio : 1
        from: VisualsState.from
        onCloseAsked: VisualsState.close()
        onGone: VisualsState.gone()
    }
}
