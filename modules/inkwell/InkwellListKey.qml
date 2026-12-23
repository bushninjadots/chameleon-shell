import QtQuick

// InkwellListKey — one of the buttons above Inkwell's lists, `d` px out from the large cover (InkwellLists).
InkwellButton {
    id: key
    required property var host
    property real d
    x: key.host.out(key.d) - key.width / 2
    y: key.host.lay.box.y + 30 - key.height / 2
}
