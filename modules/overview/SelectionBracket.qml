import QtQuick
import qs.services

// SelectionBracket — the strip's selection frame (sandbox .sw-sel): cut corners top-right / bottom-left with a diagonal
// tick across each cut. Its two edges ride separate springs; the leading edge is stiffer than the trailing one, so a
// move stretches the frame towards the new thumb and lets it catch up.
Item {
    id: sel
    property real from: 0               // target left edge of the selected thumb
    property real to: 0                 // target right edge
    property bool live: true            // gate: no frame work while the overview is hidden
    property color ink: (ShellState.layout.skin || "none") === "cyber" ? Theme.nominal : Theme.signal

    function place(a, b, snap) {
        if (snap) { sa.snap(a); sb.snap(b); return }
        const fwd = a > sa.target
        // stiffen the leading edge (right on a forward move, left on a backward move)
        ;(fwd ? sb : sa).k = 1.5
        ;(fwd ? sa : sb).k = 0.6
        sa.set(a); sb.set(b)
    }

    SpringValue { id: sa; k: 1.4; enabled: sel.live }
    SpringValue { id: sb; k: 0.7; enabled: sel.live }

    x: Math.min(sa.value, sb.value) - 5
    width: Math.abs(sb.value - sa.value) + 10

    CutShape {
        anchors.fill: parent
        tr: 10; bl: 10
        fill: "transparent"
        stroke: sel.ink
        strokeWidth: 1.5
    }
    Rectangle { width: 15; height: 1.5; color: sel.ink; rotation: 45; x: sel.width - 12; y: 4 }
    Rectangle { width: 15; height: 1.5; color: sel.ink; rotation: 45; x: -3; y: sel.height - 5.5 }
}
