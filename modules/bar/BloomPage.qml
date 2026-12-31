import QtQuick

// BloomPage — the page a corner piece opens into (CornerBloom), said by the window that holds it (IslandPopup, the Control Center):
// how large it is, and whether it is open. `of` is null anywhere but in a corner, and then this does nothing.
QtObject {
    id: page
    required property var bar
    property bool open: true
    property real w: 0
    property real h: 0
    property real max: 0            // the tallest it can get
    readonly property var of: bar && bar.isCorner && bar.bloom || null
    readonly property bool ready: !of || of.ready
    readonly property bool low: Boolean(of && bar.isBottom)
    readonly property bool right: Boolean(of && bar.isRight)
    function tell() { if (of) { if (open) of.show(page); else of.hide(page) } }
    onOpenChanged: tell()
    onOfChanged: tell()
    Component.onCompleted: tell()
    Component.onDestruction: if (of) of.hide(page)
}
