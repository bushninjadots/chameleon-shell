import QtQuick
import qs.services
import "Inkwell.js" as I
import "../PenWheel.js" as PenWheel

// InkwellWheel — the songs (or playlists, albums, lines) on a wheel that turns round the well: the middle row large, its
// neighbours along the circle's curve. Nine rows are reused whatever the list's length. Scroll or drag turns it, a click
// on a row brings it to the middle, a click on the middle row plays it. Left alone, it goes back to the song that plays.
Item {
    id: wheel
    required property var host
    readonly property var list: wheel.host.list
    readonly property bool lines: wheel.list.tab === "lyrics"
    property real pos: 0
    property real _v: 0
    property int target: 0
    property real enter: 1                        // rows come in one after another when a list is new
    property double touched: 0
    readonly property int count: wheel.list.items.length
    readonly property bool busy: Math.abs(wheel.pos - wheel.target) > 0.001 || Math.abs(wheel._v) > 0.001 || wheel.enter < 1 || drag.moving
    readonly property var current: wheel.list.items[Math.max(0, Math.min(wheel.count - 1, wheel.target))] || null
    clip: true

    function turn(n) {
        if (!wheel.count) return
        wheel.target = I.clamp(wheel.target + n, 0, wheel.count - 1)
        wheel.touched = Date.now()
        if (wheel.target > wheel.count - 12) wheel.list.more(false)
        if (!wheel.host.animate) wheel.pos = wheel.target
    }
    function jump(i) { wheel.target = I.clamp(i, 0, Math.max(0, wheel.count - 1)); wheel.pos = wheel.target; wheel._v = 0 }
    // the list changed under the wheel (a song moved, went, or MPD sent another stretch of the queue): the same row stays in the middle
    property var _seen: []
    function keepPlace() {
        const was = wheel._seen[wheel.target], now = wheel.list.items
        const i = was ? now.findIndex(x => x.key === was.key) : -1
        if (i >= 0) { wheel.pos += i - wheel.target; wheel.target = i }
        else wheel.pos = I.clamp(wheel.pos, 0, Math.max(0, now.length - 1))
    }
    function follow() {                           // the row that plays, or the line being sung
        if (!wheel.count || drag.moving) return
        const i = wheel.lines ? (LyricsService.synced.length ? Math.max(0, LyricsService.index) : wheel.target) : wheel.list.home
        const idle = Date.now() - wheel.touched
        if (i !== wheel.target && idle > (wheel.lines ? 4000 : 8000) && (wheel.lines || wheel.list.tab === "queue")) { wheel.target = i; if (!wheel.host.animate) wheel.pos = i }
    }
    function step(dt) {
        if (wheel.enter < 1) wheel.enter = Math.min(1, wheel.enter + dt / 0.42)
        if (drag.moving) return
        const w = 14, x = wheel.pos - wheel.target, B = wheel._v + w * x, e = Math.exp(-w * dt)
        wheel.pos = wheel.target + (x + B * dt) * e
        wheel._v = (B - w * (x + B * dt)) * e
        if (Math.abs(wheel.pos - wheel.target) < 0.001 && Math.abs(wheel._v) < 0.01) { wheel.pos = wheel.target; wheel._v = 0 }
    }
    Connections {
        target: wheel.list
        function onRebuilt(fresh) {
            if (fresh) { wheel.touched = 0; wheel.jump(wheel.lines ? Math.max(0, LyricsService.index) : wheel.list.home); wheel.enter = wheel.host.animate ? 0 : 1 }
            else { wheel.keepPlace(); if (wheel.target > wheel.count - 1) wheel.target = Math.max(0, wheel.count - 1); if (!wheel.host.animate) wheel.pos = wheel.target; wheel.follow() }
            wheel._seen = wheel.list.items
        }
        function onHomeChanged() { wheel.follow() }
    }
    Timer { interval: 500; repeat: true; running: wheel.host.open && wheel.count > 1; onTriggered: wheel.follow() }

    MouseArea {
        id: drag
        anchors.fill: parent
        property real y0: 0
        property real p0: 0
        property bool moving: false
        property real acc: 0
        cursorShape: drag.moving ? Qt.ClosedHandCursor : Qt.PointingHandCursor
        function rowAt(y) {                      // which row is under this height
            const d = y - wheel.height / 2, a = Math.abs(d), s1 = wheel.host.step1, s2 = wheel.host.step2
            return Math.round(wheel.pos) + (a < s1 * 0.55 ? 0 : (d < 0 ? -1 : 1) * (1 + Math.max(0, Math.round((a - s1) / s2))))
        }
        onPressed: mouse => { drag.y0 = mouse.y; drag.p0 = wheel.pos; wheel.host.takeFocus() }
        onPositionChanged: mouse => {
            const dy = mouse.y - drag.y0
            if (!drag.moving && Math.abs(dy) > 7) drag.moving = true
            if (drag.moving) { wheel.pos = I.clamp(drag.p0 - dy / wheel.host.step2, -0.3, wheel.count - 0.7); wheel.target = I.clamp(Math.round(wheel.pos), 0, Math.max(0, wheel.count - 1)); wheel.touched = Date.now() }
        }
        onReleased: mouse => {
            if (drag.moving) { drag.moving = false; wheel.turn(0); return }
            const i = drag.rowAt(mouse.y)
            if (i < 0 || i >= wheel.count) return
            if (i === wheel.target || wheel.lines) { wheel.turn(i - wheel.target); wheel.list.act(wheel.list.items[i]); if (wheel.lines) wheel.touched = 0 }
            else wheel.turn(i - wheel.target)
        }
        onCanceled: { drag.moving = false; wheel.turn(0) }
        onWheel: w => { const r = PenWheel.take(drag.acc, w); drag.acc = r.acc; if (r.steps) wheel.turn(-r.steps) }
    }
    Repeater {
        model: 9
        InkwellRow {
            required property int index
            host: wheel.host
            drum: wheel
            slot: index
        }
    }
    Column {
        anchors.verticalCenter: parent.verticalCenter
        x: wheel.host.flip ? 24 : 66
        width: parent.width - 90
        spacing: 12
        visible: wheel.count === 0
        Text {
            visible: InkwellState.lostName !== "" && !MprisService.hasPlayer && wheel.list.tab === "queue"
            width: parent.width
            wrapMode: Text.WordWrap
            text: qsTr("[!] %1 closed while it was playing.").arg(InkwellState.lostName)
            textFormat: Text.PlainText
            color: Theme.warning
            font.family: Theme.font
            font.pixelSize: InkwellState.textMain
        }
        Text {
            width: parent.width
            wrapMode: Text.WordWrap
            textFormat: Text.PlainText
            text: wheel.list.emptyText
            color: Theme.textSecondary
            font.family: Theme.font
            font.pixelSize: InkwellState.textMain
            lineHeight: 1.3
        }
        InkwellChip { visible: InkwellState.lostName !== "" && InkwellState.canReopen && !MprisService.hasPlayer && wheel.list.tab === "queue"; text: qsTr("Open it again"); onPicked: InkwellState.reopen() }
    }
}
