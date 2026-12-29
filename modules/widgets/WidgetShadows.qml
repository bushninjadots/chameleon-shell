pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.components

// WidgetShadows — the shadows of one display's desktop widgets, in a window of their own under the widgets' (DesktopWidgetsLayer).
// Hyprland frosts everything a glass window draws, a shadow's faint edge too, so it can't be in theirs. It draws only when
// a widget moves or changes, takes no input, and exists only while a widget has a shadow.
PanelWindow {
    id: win
    required property var frames          // the WidgetFrames
    required property bool editing        // they draw their own then, above the editor's backdrop
    visible: !editing && frames.some(f => f && f.shadow !== null)
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    mask: Region {}
    WlrLayershell.namespace: "chameleon-widget-shadow"
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    Repeater {
        model: win.frames.length
        SoftShadow {
            required property int index
            readonly property var frame: win.frames[index] ?? null
            spec: frame ? frame.shadow : null
            of: frame ? Qt.rect(frame.x, frame.y, frame.width, frame.height) : Qt.rect(0, 0, 0, 0)
            radius: frame ? frame.panel.effRadius : 0
            chamfer: frame ? frame.panel.effChamfer : 0
            opacity: frame ? frame.opacity : 0
        }
    }
}
