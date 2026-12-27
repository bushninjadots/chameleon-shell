import QtQuick
import qs.services
import "Inkwell.js" as I

// InkwellWheel — the songs (or playlists, albums, lines) beside the large cover, along its curve. It scrolls plainly: it
// follows the wheel or the finger, and comes to rest on a whole row. A click on a row plays it. Seven rows are reused
// whatever the list's length. Left alone, it goes back to the song that plays.
Item {
    id: wheel
    required property var host
    readonly property var list: wheel.host.list
    readonly property bool lines: wheel.list.tab === "lyrics"
    property real pos: 0
    property real target: 0                       // where it is going; between two rows only while it is being turned
    property double touched: 0
    readonly property int count: wheel.list.items.length
    readonly property int mid: I.clamp(Math.round(wheel.target), 0, Math.max(0, wheel.count - 1))
    readonly property bool busy: wheel.pos !== wheel.target
    readonly property var current: wheel.list.items[wheel.mid] || null
    clip: true

    function to(v) {
        wheel.target = I.clamp(v, 0, Math.max(0, wheel.count - 1))
        if (!wheel.host.animate) wheel.pos = wheel.target
    }
    function turn(n) {                            // by whole rows
        if (!wheel.count) return
        wheel.to(Math.round(wheel.target) + n)
        wheel.touched = Date.now()
        if (wheel.target > wheel.count - 12) wheel.list.more(false)
    }
    function slide(d) {                           // freely
        if (!wheel.count) return
        wheel.to(wheel.target + d)
        wheel.touched = Date.now()
        settle.restart()
        if (wheel.target > wheel.count - 12) wheel.list.more(false)
    }
    function scroll(w) { wheel.slide(-(w.angleDelta.y || w.angleDelta.x) / 110) }
    Timer { id: settle; interval: 140; onTriggered: if (!drag.moving) wheel.turn(0) }
    function jump(i) { settle.stop(); wheel.target = I.clamp(i, 0, Math.max(0, wheel.count - 1)); wheel.pos = wheel.target }
    // the list changed under the wheel (a song moved, went, or MPD sent another stretch of the queue): the same row stays in the middle
    property var _seen: []
    function keepPlace() {
        const was = wheel._seen[wheel.mid], now = wheel.list.items
        const i = was ? now.findIndex(x => x.key === was.key) : -1
        if (i >= 0) { const d = i - wheel.mid; wheel.target += d; wheel.pos += d }
        const end = Math.max(0, now.length - 1)
        wheel.target = Math.min(wheel.target, end); wheel.pos = I.clamp(wheel.pos, 0, end)
    }
    function follow() {                           // the row that plays, or the line being sung
        if (!wheel.count || drag.moving) return
        const i = wheel.lines ? (LyricsService.synced.length ? Math.max(0, LyricsService.index) : wheel.mid) : wheel.list.home
        const idle = Date.now() - wheel.touched
        if (i !== wheel.target && idle > (wheel.lines ? 4000 : 8000) && (wheel.lines || wheel.list.tab === "queue")) wheel.to(i)
    }
    function step(dt) {
        if (!wheel.busy) return
        wheel.pos += (wheel.target - wheel.pos) * (1 - Math.exp(-dt * 10))
        if (Math.abs(wheel.pos - wheel.target) < 0.002) wheel.pos = wheel.target
    }
    Connections {
        target: wheel.list
        function onRebuilt(fresh) {
            if (fresh) { wheel.touched = 0; wheel.jump(wheel.lines ? Math.max(0, LyricsService.index) : wheel.list.home) }
            else { wheel.keepPlace(); if (!wheel.host.animate) wheel.pos = wheel.target; wheel.follow() }
            wheel._seen = wheel.list.items
        }
        function onHomeChanged() { wheel.follow() }
    }
    Connections { target: LyricsService; enabled: wheel.lines && wheel.host.listed; function onIndexChanged() { wheel.follow() } }
    Timer { interval: 500; repeat: true; running: wheel.host.listed && wheel.count > 1; onTriggered: wheel.follow() }

    MouseArea {
        id: drag
        anchors.fill: parent
        hoverEnabled: true
        property real y0: 0
        property real p0: 0
        property bool moving: false
        readonly property int over: drag.containsMouse && !drag.moving && !wheel.busy ? wheel.mid + I.rowAt(drag.mouseY - wheel.height / 2) : -1
        cursorShape: drag.moving ? Qt.ClosedHandCursor : drag.over >= 0 && drag.over < wheel.count ? Qt.PointingHandCursor : Qt.ArrowCursor
        onPressed: mouse => { drag.y0 = mouse.y; drag.p0 = wheel.target; wheel.host.takeFocus() }
        onPositionChanged: mouse => {
            if (!drag.pressed) return
            const dy = mouse.y - drag.y0
            if (!drag.moving && Math.abs(dy) > 7) drag.moving = true
            if (drag.moving) { wheel.to(drag.p0 - dy / I.STEP2); wheel.touched = Date.now() }
        }
        onReleased: mouse => {
            if (drag.moving) { drag.moving = false; wheel.turn(0); return }
            const i = wheel.mid + I.rowAt(mouse.y - wheel.height / 2)
            if (i < 0 || i >= wheel.count) return
            wheel.turn(i - wheel.mid)
            wheel.list.act(wheel.list.items[i])
            if (wheel.lines) wheel.touched = 0
        }
        onCanceled: { drag.moving = false; wheel.turn(0) }
        onWheel: w => wheel.scroll(w)
    }
    readonly property int hovered: drag.over
    Repeater {
        model: 7
        InkwellRow {
            required property int index
            host: wheel.host
            drum: wheel
            slot: index
        }
    }
    Column {
        anchors.verticalCenter: parent.verticalCenter
        readonly property real room: wheel.host.lay.rw + 14 + wheel.host.lay.R + 30
        x: wheel.host.flip ? 24 : room
        width: parent.width - room - 24
        spacing: 12
        visible: wheel.count === 0
        readonly property bool lost: InkwellState.lostName !== "" && !MprisService.hasPlayer && wheel.list.tab === "queue"
        Text {
            visible: parent.lost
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
        InkwellChip { visible: parent.lost && InkwellState.canReopen; text: qsTr("Open it again"); onPicked: InkwellState.reopen() }
    }
}
