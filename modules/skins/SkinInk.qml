import QtQuick
import qs.services

// SkinInk — the colours of the skins view: the shell's own, or those of the skin you look at (from: { base, text, … }), gliding.
QtObject {
    id: root
    property var from: null
    property color base: root.from && root.from.base || Theme.base
    property color surface: root.from && root.from.surface || Theme.surface
    property color elevated: root.from && root.from.elevated || Theme.elevated
    property color text: root.from && root.from.text || Theme.text
    property color muted: root.from && root.from.text ? Qt.tint(root.text, Qt.rgba(root.base.r, root.base.g, root.base.b, 0.32)) : Theme.textSecondary
    property color signal: root.from && root.from.signal || Theme.signal
    Behavior on base { ColorAnimation { duration: Theme.animMs(700) } }
    Behavior on surface { ColorAnimation { duration: Theme.animMs(700) } }
    Behavior on elevated { ColorAnimation { duration: Theme.animMs(700) } }
    Behavior on text { ColorAnimation { duration: Theme.animMs(700) } }
    Behavior on signal { ColorAnimation { duration: Theme.animMs(700) } }
}
