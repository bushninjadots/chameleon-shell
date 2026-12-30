import QtQuick

// Holder — the mouse on something you can pick up and carry (Carry). A click without a pull is `picked`.
MouseArea {
    id: area
    required property var carry            // null = it stays where it is
    property string key: ""
    property string label: ""
    property point start
    readonly property bool mine: carry !== null && carry.on && carry.key === key
    signal picked()
    enabled: carry !== null
    hoverEnabled: enabled; preventStealing: true
    cursorShape: mine ? Qt.ClosedHandCursor : Qt.OpenHandCursor
    onPressed: e => start = mapToItem(carry, e.x, e.y)
    onPositionChanged: e => {
        if (!pressed) return
        const p = mapToItem(carry, e.x, e.y)
        if (!carry.on && Math.hypot(p.x - start.x, p.y - start.y) > 6 * carry.px) carry.take(key, label)
        if (mine) carry.move(p)
    }
    onReleased: if (mine) carry.drop(); else picked()
    onCanceled: if (mine) carry.cancel()
}
