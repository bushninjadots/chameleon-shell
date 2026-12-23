import QtQuick
import "Inkwell.js" as I

// InkwellKey — a button on the player's neck; `at`: its place along it, in shares of the dial's radius.
InkwellButton {
    id: key
    required property var host           // InkwellControls
    property real at: 0
    size: key.host.size
    x: key.host.px(key.at) - key.width / 2
    y: key.host.py(I.NECK.mid) - key.height / 2
}
