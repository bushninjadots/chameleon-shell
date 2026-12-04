import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services

// RelayDesk — Overcast Relay desktop HUD (pen.dev sandbox hudwidgets.js): a spec-sheet widget on the Bottom layer,
// under windows, no exclusive zone. The surface is only as big as the widget and the mask is the widget itself, so
// the rest of the desktop stays click-through. Position: sandbox widgetX/widgetY (48, 128).
// Enable from shell.qml with: LazyLoader { active: ShellState.layout.deskHud === true; … RelayDesk { screen: … } }
PanelWindow {
    id: win
    required property var modelData
    screen: win.modelData

    anchors { top: true; left: true }
    margins { top: 128; left: 48 }
    implicitWidth: content.implicitWidth
    implicitHeight: content.implicitHeight
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "chameleon-relay-desk"
    WlrLayershell.layer: WlrLayer.Bottom
    mask: Region { item: content }

    RelayDeskContent { id: content; screen: win.screen }
}
