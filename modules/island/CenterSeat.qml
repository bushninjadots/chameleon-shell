import QtQuick

// CenterSeat — the middle of a bar without a notch, as something a panel can hang from (ActivityStageBridge): the island as a
// whole, not one module of it. `beside` is a module of that island. Input is never taken.
Item {
    id: root
    required property var bar
    property Item beside: null
    readonly property alias handle: grip
    anchors.fill: parent

    // full: the size of an island of its own
    readonly property var seat: {
        void bar.width; void bar.height
        const up = bar.isBottom, box = bar.single ? bar.chassis : bar.sectionItem("center")
        if (!box) return { cx: bar.width / 2, edge: up ? bar.height - bar.barH : bar.barH, mid: up ? bar.height - bar.barH / 2 : bar.barH / 2, full: null }
        void box.x; void box.y; void box.width; void box.height
        const edge = up ? box.y : box.y + box.height
        if (!bar.single) return { cx: box.x + box.width / 2, edge: edge, mid: edge + (up ? 1 : -1) * bar.barH / 2, full: Qt.size(box.width, bar.barH) }
        const sec = bar.sectionItem("center"), there = sec && sec.width > 0
        void sec?.x; void sec?.y
        return { cx: box.x + (there ? sec.x + sec.width / 2 : box.width / 2), edge: edge,
            mid: (up ? box.y + bar.notchDepth : box.y) + bar.barH / 2 + (there ? sec.y : 0), full: null }
    }
    Item {
        id: grip
        width: 40; height: root.bar.barH; x: root.seat.cx - width / 2; y: root.seat.mid - height / 2
        function hostInfo() {
            const h = root.beside && typeof root.beside.hostInfo === "function" ? root.beside.hostInfo() : null
            if (h) return h
            const s = root.seat, half = (s.full ? s.full.width : root.bar.width) / 2      // that module is gone: a prism unloads the faces it turned away
            return { T: s.edge, x1: s.full ? s.cx - half : 0, x2: s.full ? s.cx + half : root.bar.width, item: null }
        }
    }
}
