pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components
import "RoomMath.js" as RM

// RoomSwell — the whole computer, live: the screen frame's lower edge rises to a sharp point under each number, as high as
// that part is working. The frame draws the points itself (Ui.framePoints, FrameMusicSwell), so there is one edge and one
// line; without a frame only the numbers stand there. Three on the left and three on the right, so the words of RoomFoot
// keep the middle. RoomCost reads every two seconds; the points glide there and stand still again.
Item {
    id: swell
    required property var ov                    // RoomOverview
    anchors.fill: parent
    readonly property real unit: height / 1080
    readonly property bool framed: ov.frame !== null && !ContextProfile.suspendOverlays
    // [name, what it says, how high 0..1], only what this computer can tell
    readonly property var all: {
        const m = ov.costs.machine
        if (!m) return []
        const mb = v => (v / 1e6).toFixed(v < 9.95e6 ? 1 : 0) + " MB/s", pct = v => Math.round(v * 100) + " %"
        const left = [
            [qsTr("Processor"), pct(m.cpu), m.cpu],
            m.gpu >= 0 ? [qsTr("Graphics"), pct(m.gpu), m.gpu] : null,
            [qsTr("Memory"), qsTr("%1 of %2 GB").arg(m.used.toFixed(1)).arg(Math.round(m.total)), m.used / m.total]
        ].filter(Boolean), right = [
            m.heat > 0 ? [qsTr("Heat"), Math.round(m.heat) + " °C", (m.heat - 30) / 65] : null,
            [qsTr("Network"), mb(m.net), 1 - Math.exp(-m.net / 25e6)],
            [qsTr("Disk"), mb(m.disk), 1 - Math.exp(-m.disk / 150e6)]
        ].filter(Boolean)
        while (left.length < 3) left.push(null)       // a missing one leaves its gap in the middle, never at an end
        while (right.length < 3) right.unshift(null)
        return left.concat(right)
    }
    readonly property var places: [0.075, 0.17, 0.265, 0.735, 0.83, 0.925]
    function midOf(i) { return ov.hole.x0 + (ov.hole.x1 - ov.hole.x0) * places[i] }
    // a notch or a widget on the lower edge keeps its place
    function free(i) { const x = midOf(i), r = 76 * unit; return !(ov.frame && ov.frame.below || []).some(b => b.x1 > x - r && b.x0 < x + r) }
    readonly property var goal: places.map((p, i) => all[i] && free(i) ? RM.clamp(all[i][2], 0.03, 1) : 0)
    property var now: [0, 0, 0, 0, 0, 0]
    property var said: [0, 0, 0, 0, 0, 0]      // where the numbers stand: first on the way up and last on the way down, so a point never runs into its own
    property bool moving: false
    InkClock {
        live: swell.moving; fast: false
        onTick: dt => {
            const to = (from, up, down) => from.map((v, i) => v + (swell.goal[i] - v) * (1 - Math.exp(-(swell.goal[i] > v ? up : down) * dt)))
            const next = to(swell.now, 7, 7), words = to(swell.said, 16, 5)
            swell.moving = next.concat(words).some((v, i) => Math.abs(swell.goal[i % 6] - v) > 0.004)
            swell.now = swell.moving ? next : swell.goal
            swell.said = swell.moving ? words : swell.goal
        }
    }
    // the room comes and goes with it; under the music's line it keeps low
    readonly property real there: ov.shown ? RM.clamp(1 - 2.4 * ov.motion.n, 0, 1) : 0
    readonly property real tall: framed ? RM.mix(88, 22, ov.music) * unit * there : 0
    readonly property var rises: now.map(v => v * tall)
    readonly property var xs: places.map((p, i) => midOf(i) - ov.hole.x0)
    readonly property real reach: 22 * unit
    readonly property bool given: framed && there > 0 && all.length > 0
    onGivenChanged: Ui.setFramePoints(ov.outputName, given ? swell : null)
    Component.onDestruction: if (given) Ui.setFramePoints(ov.outputName, null)

    // a frame that swells with music lifts the numbers with it: up at once, down slowly, so they do not tremble
    readonly property var body: framed ? Ui.frameSwells[ov.outputName] || null : null
    property var under: [0, 0, 0, 0, 0, 0]
    Connections {
        target: swell.body
        enabled: swell.given
        function onPresenceChanged() { swell.lift() }
        function onBandsChanged() { swell.lift() }
    }
    onGoalChanged: {
        const still = !ov.running || Theme.reducedMotion
        if (still) { now = goal; said = goal; moving = false }
        else if (goal.some((v, i) => Math.abs(v - now[i]) > 0.015)) moving = true      // a change you would not see draws nothing
        lift(6)
    }
    function lift(fall) {
        if (!body) { under = [0, 0, 0, 0, 0, 0]; return }
        const w = ov.hole.x1 - ov.hole.x0, h = ov.hole.y1 - ov.hole.y0
        under = xs.map((x, i) => { const at = (2 * w + h - x) / (2 * (w + h)), up = body.presence > 0 && body.raises(at) ? body.heightAt(at) : 0; return Math.max(up, under[i] - (fall || 0.5)) })
    }
    opacity: (all.length ? 1 : 0) * there * (ov.searching ? 0.4 : 1)
    Behavior on opacity { enabled: !swell.ov.motion.awake; NumberAnimation { duration: Theme.animMs(260) } }
    visible: opacity > 0.003

    Repeater {
        model: 6
        // the name under its number; beside it while the music's line needs the room above
        Item {
            id: one
            required property int index
            readonly property var what: swell.all[index] || null
            readonly property real beside: swell.ov.music
            readonly property real across: number.width + 7 * swell.unit + name.width
            visible: what !== null && swell.free(index)
            width: 1; height: number.height + name.height * (1 - beside)
            x: Math.round(swell.midOf(index))
            y: Math.round(swell.ov.hole.y1 - swell.said[index] * swell.tall - swell.under[index] - height - 9 * swell.unit)
            Text {
                id: number
                x: Math.round(RM.mix(-width / 2, -one.across / 2, one.beside))
                text: one.what ? one.what[1] : ""
                color: Theme.text
                font { family: Theme.fontDisplay; pixelSize: Theme.sizeLg }
            }
            Text {
                id: name
                x: Math.round(one.beside < 0.5 ? -width / 2 : one.across / 2 - width)
                y: Math.round(one.beside < 0.5 ? number.height : number.baselineOffset - baselineOffset)
                opacity: Math.abs(2 * one.beside - 1)
                text: one.what ? one.what[0] : ""
                color: Theme.muted
                font { family: Theme.fontDisplay; pixelSize: Theme.sizeSm }
            }
        }
    }
}
