pragma ComponentBehavior: Bound
import QtQuick
import qs.services

// DeckRunInk — ink that answers a run. flow(): grains leave the letter, follow its line down to the row and spread along
// it. While a background run goes, they keep drifting there. settle(): it worked, they sink into one line and fade.
// scatter(): it failed, they burst apart and fall. Its clock runs only while there are grains; none under reduced motion.
Item {
    id: root
    property real fromX: 0
    property real fromY: 0
    property real rowX: 0
    property real rowY: -1
    property real rowW: 0
    readonly property int flowMs: 240
    readonly property bool can: visible && !Theme.reducedMotion && rowY > 0
    property string phase: ""
    property double since: 0
    property var grains: []

    // a run can be over before the ink has arrived: it arrives first
    property string next: ""
    Timer { id: arrive; onTriggered: { const n = root.next; root.next = ""; if (n === "settle") root.settle(); else if (n) root.scatter() } }
    function early(name) {
        const left = phase === "flow" ? flowMs + 60 - (Date.now() - since) : 0
        if (left > 0) { next = name; arrive.interval = left; arrive.restart() }
        return left > 0
    }
    function start(name) { phase = name; since = Date.now(); field.requestPaint() }
    function flow() {
        if (!can) return
        const g = []
        for (let i = 0; i < 220; i++) g.push({ a: Math.random(), b: Math.random(), s: Math.random(), x: fromX, y: fromY })
        grains = g; start("flow")
    }
    function settle() { if (grains.length && !early("settle")) start("settle") }
    function scatter() {
        if (!grains.length || early("scatter")) return
        grains.forEach(g => { const w = Math.random() * Math.PI * 2, v = 40 + Math.random() * 150; g.ox = g.x; g.oy = g.y; g.vx = Math.cos(w) * v; g.vy = Math.sin(w) * v - 60 })
        start("scatter")
    }
    onCanChanged: if (!can) { grains = []; phase = ""; field.requestPaint() }      // or its last picture stays

    // a run that goes on and on drifts at a third of the frames
    property int frame: 0
    FrameAnimation {
        running: root.can && root.phase !== ""
        onTriggered: { root.frame++; if (root.phase !== "flow" || Date.now() - root.since < 700 || root.frame % 3 === 0) field.requestPaint() }
    }
    Canvas {
        id: field
        anchors.fill: parent
        renderTarget: Canvas.FramebufferObject
        onPaint: {
            const c = getContext("2d"); if (!c) return
            c.clearRect(0, 0, width, height)
            const ms = Date.now() - root.since, sec = ms / 1000, r = root
            if (!r.phase) return
            const ink = r.phase === "scatter" ? Theme.warning : r.phase === "settle" ? Theme.nominal : Theme.prismPrimary
            const css = k => "rgba(" + Math.round(ink.r * 255) + "," + Math.round(ink.g * 255) + "," + Math.round(ink.b * 255) + "," + k + ")"
            const end = r.phase === "settle" ? 620 : r.phase === "scatter" ? 760 : 0
            if (end && ms > end) { r.grains = []; r.phase = ""; return }
            for (const g of r.grains) {
                // its place on the row, drifting a little
                const hx = r.rowX + 6 + g.a * (r.rowW - 12), hy = r.rowY + (g.b - 0.5) * 24 + Math.sin(sec * (1.5 + g.s * 2) + g.a * 9) * 2
                let alpha = 0.35 + g.s * 0.55
                if (r.phase === "flow") {
                    const u = Math.max(0, Math.min(1, (ms / r.flowMs - g.s * 0.35) / 0.65)), bend = Math.min(1, u * 2), out = Math.max(0, u * 2 - 1), ease = 1 - (1 - out) * (1 - out)
                    // down the letter's line first, then along the row
                    const lx = r.fromX + (r.rowX - r.fromX) * bend * bend - Math.sin(bend * Math.PI) * 14, ly = r.fromY + (r.rowY - r.fromY) * bend
                    g.x = lx + (hx - r.rowX) * ease + (g.b - 0.5) * 6 * (1 - ease); g.y = ly + (hy - r.rowY) * ease
                    if (u <= 0) continue
                } else if (r.phase === "settle") {
                    const u = Math.min(1, ms / 300), e = u * u * (3 - 2 * u)
                    g.y = hy + (r.rowY + 15 - hy) * e; g.x = hx; alpha *= 1 - Math.max(0, (ms - 300) / 320)
                } else {
                    g.x = g.ox + g.vx * sec; g.y = g.oy + g.vy * sec + 260 * sec * sec; alpha *= 1 - ms / end
                }
                const size = 1 + g.s * 1.2
                c.fillStyle = css(Math.max(0, alpha).toFixed(2)); c.fillRect(g.x, g.y, size, size)
            }
        }
    }
}
