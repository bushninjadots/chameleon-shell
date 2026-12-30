import QtQuick
import Quickshell.Hyprland
import qs.services
import qs.components
import "Inkline.js" as I
import "../island/BarPopoutMath.js" as M
import "../inkwell/Inkwell.js" as Well

// InklineLayer — Inkline on one bar (layout.inkline): the ink line on the edge that faces the desktop, the pictures it makes in
// the bar's panels, and the news it writes in the middle. It lies over the bar and takes no input of its own; every module,
// shape and panel underneath works as before. Mounted by bar/InklineMount.qml.
Item {
    id: host
    required property var bar
    anchors.fill: parent
    readonly property int outward: host.bar.isBottom ? -1 : 1
    // a full-screen window hides the bar: the news goes back to its own windows, which show over it. A maximised one
    // leaves the bar in sight, so the line stays
    readonly property var desk: host.bar.screen ? Hyprland.monitorFor(host.bar.screen)?.activeWorkspace ?? null : null
    readonly property bool filled: host.desk?.hasFullscreen === true
    readonly property bool covered: host.filled && host.desk.toplevels.values.some(t => t.wayland?.fullscreen === true)
    readonly property bool awake: host.bar.visible && !Ui.editMode && !host.covered

    // ── where the line runs ──
    readonly property var box: host.bar.chassis
    readonly property var pieces: {
        const b = host.bar, out = host.outward, c = host.box, framed = b.bezelMerged && b.frameMode === "fused"      // the frame's edge is the bar's
        let o = []
        if (b.isRuler || b.revealFrac < 0.02) return o
        if (b.pillMode && b.pillHost.visible) {
            const p = b.pillHost, r = p.height / 2
            o = o.concat(I.edge(p.x + r, p.x + p.width - r, (b.isBottom ? p.y : p.y + p.height) - out, out))
        }
        if (c) {
            const r = Math.min(b.barH / 2, Math.max(c.effRadius || 0, c.effChamfer || 0)), cut = c.cutout
            const bays = (b.notchList || []).filter(n => n.edge !== "left" && n.edge !== "right").map(n => {
                const pos = Number(n.pos)
                return M.notchInfo(n, pos > 1 ? c.x + pos : c.x + (isFinite(pos) ? pos : 0.5) * c.width, Number(n.width) || 0)
            })
            const half = cut ? cut.w / 2 + (cut.gap || 0) + 12 : 0
            o = o.concat(I.edge(c.x + r, c.x + c.width - r, (framed ? (b.isBottom ? b.height - b.frameRim : b.frameRim) : b.isBottom ? c.y + c.topDepth : c.y + b.barH) - out, out, bays, cut ? [{ a: c.x + cut.cx - half, b: c.x + cut.cx + half }] : []))
        } else for (const n of ["left", "center", "right"]) {
            const s = b.sectionItem(n)
            if (!s || !s.edgeSpans || !s.visible) continue
            for (const e of s.edgeSpans()) o = o.concat(I.edge(e.x0, e.x1, e.y - out, out))
        }
        return o.sort((p, q) => p[0] - q[0])
    }
    readonly property real x0: host.pieces.length ? host.pieces[0][0] : 0
    readonly property real x1: host.pieces.length ? host.pieces[host.pieces.length - 1][2] : 0
    readonly property real edgeY: host.pieces.length ? host.pieces[0][1] : 0

    readonly property string output: host.bar.outputName
    readonly property bool primary: host.bar.barId === "top" || ShellState.bar("top").enabled === false
    // the search hangs from the lowest part of the edge, so a bay in the middle stays in sight
    readonly property real lowY: host.pieces.reduce((y, p) => host.outward > 0 ? Math.max(y, p[1], p[3]) : Math.min(y, p[1], p[3]), host.edgeY)
    readonly property real searchW: I.searchWidth(host.bar.width)
    readonly property bool joins: host.box !== null && I.covers(host.pieces, host.edgeY, (host.bar.width - host.searchW) / 2, (host.bar.width + host.searchW) / 2, host.bar.barH / 3)
    readonly property var stroke: host.stage && host.stage.line && host.stage.line.on ? host.stage.line : null
    readonly property var dock: host.awake && host.primary && host.pieces.length
        ? { bar: host.bar.barId, edge: host.bar.edge, y: host.bar.screenOriginY + (host.joins ? host.edgeY : host.lowY), x0: host.x0, x1: host.x1, mid: host.bar.width / 2, whole: host.joins,
            line: host.stroke ? String(host.stroke.color) : "", lineW: host.stroke ? host.stroke.width : 0, r: host.box ? Math.min(18, Math.max(host.box.effRadius || 0, host.box.effChamfer || 0)) : 12 } : null
    // a bay that grows or folds while the search is open must not make the search jump
    readonly property bool searched: InklineState.searchOn !== "" && InklineState.searchOn === host.output
    onDockChanged: if (host.primary && (!host.searched || !host.dock)) InklineState.setDock(host.output, host.dock)
    onSearchedChanged: if (host.primary && !host.searched) InklineState.setDock(host.output, host.dock)
    Component.onDestruction: { if (host.primary) InklineState.setDock(host.output, null); hold.spec(false); hold.writer(false) }

    // ── what it shows ── a level for a moment, else the song, the day, or simply lit
    property real level: -1
    Timer { id: levelTimer; interval: 1600; onTriggered: host.level = -1 }
    property real day: 0
    Timer {
        running: host.awake && InklineState.show && InklineState.line === "day"
        interval: 60000; repeat: true; triggeredOnStart: true
        onTriggered: { const d = ChronoService.zoned(new Date()); host.day = (d.getHours() * 60 + d.getMinutes()) / 1440 }
    }
    readonly property bool song: InklineState.line === "song"
    readonly property real rest: host.song ? (MprisService.hasPlayer ? MprisService.live ? 1 : MprisService.progress : 0) : InklineState.line === "day" ? host.day : 1
    readonly property bool low: BatteryWatch.discharging && BatteryWatch.pct >= 0 && BatteryWatch.pct < 0.2
    property bool dropped: false                // the network went away a moment ago
    Timer { id: droppedTimer; interval: 5000; onTriggered: host.dropped = false }
    readonly property bool faulty: (host.low || host.dropped) && host.level < 0

    // A bar in the moving screen frame: the ink rides on the frame's edge while that idles. While music plays the frame's own
    // line is the one that moves, and the ink steps aside unless it has something to say or the pointer is on the bar.
    readonly property var frameSwell: { const s = host.bar.bezelMerged ? Ui.frameSwells[host.output] || null : null; return s && s.active && s.edges.indexOf(host.bar.edge) >= 0 ? s : null }
    readonly property real ride: host.frameSwell ? host.outward * host.frameSwell.depth * host.frameSwell.presence * (0.04 + host.frameSwell.thickness * 0.2) : 0
    readonly property bool aside: Boolean(host.frameSwell && host.frameSwell.playing) && host.level < 0 && !host.faulty && !host.near && !host.searched
    property real shown: host.aside ? 0 : 1
    Behavior on shown { NumberAnimation { duration: Theme.animMs(320); easing.type: Easing.OutCubic } }

    InklineLine {
        id: line
        anchors.fill: parent
        transform: Translate { y: host.ride }
        opacity: host.awake ? Math.min(1, host.bar.revealFrac) * host.shown : 0
        visible: InklineState.show && opacity > 0
        pieces: host.pieces
        outward: host.outward
        lit: host.level >= 0 ? host.level : host.rest
        // a second of a song is less than a pixel: only a jump is worth a glide
        Behavior on lit { enabled: Math.abs(line.lit - (host.level >= 0 ? host.level : host.rest)) > 0.004; NumberAnimation { duration: Theme.animMs(260); easing.type: Easing.OutCubic } }
        bead: host.level >= 0 || host.song && MprisService.hasPlayer || InklineState.line === "day" ? 1 : 0
        fault: host.faulty ? 1 : 0
        Behavior on fault { NumberAnimation { duration: Theme.animMs(300) } }
        amp: hold.hears && !host.faulty && host.level < 0 ? 1 : 0
        Behavior on amp { NumberAnimation { duration: Theme.animMs(350) } }
        skip: host.opening
        ptrX: hover.hovered ? hover.point.position.x : 0
        ptrK: host.near && !Theme.reducedMotion ? 1 : 0
        Behavior on ptrK { NumberAnimation { duration: Theme.animMs(200); easing.type: Easing.OutCubic } }
    }
    // where a panel hangs from the bar the line opens with it, as the bar's own border does: from, to, how far
    readonly property vector4d opening: {
        const b = host.bar.bentoPanel || null, s = host.stage, k = v => Math.min(1, v / 0.03)
        if (host.searched && host.joins) return Qt.vector4d((host.bar.width - host.searchW) / 2 - 16, (host.bar.width + host.searchW) / 2 + 16, 1, 0)
        if (b && b.morph && b.openT > 0) {
            const g = M.grownSpan(b.openT < 1 ? b.notchJoin : null, b.dx1, b.dx1 + b.panelW, b.st.s, M.growth(b.openT))
            return Qt.vector4d(g.x0 - b.st.s, g.x1 + b.st.s, k(b.openT), 0)
        }
        if (!s || !(s.reveal > 0) || s.detached && host.bar.shape !== "frameless") return Qt.vector4d(0, 0, 0, 0)
        const g = s.growItem, f = s.detached ? null : g.flares
        // a scrap of line between the panel and the bar's end says nothing
        const l = g.x - (f?.left || 0), r = g.x + g.width + (f?.right || 0)
        return Qt.vector4d(l - host.x0 < 60 ? host.x0 - 12 : l, host.x1 - r < 60 ? host.x1 + 12 : r, k(s.reveal), 0)
    }
    // on the window's own item: over the bar it would keep the pointer from every module and the day ribbon beneath
    HoverHandler { id: hover; parent: host.bar.contentItem || host.parent; enabled: host.awake }
    readonly property bool near: hover.hovered && Math.abs(hover.point.position.y - I.yAt(host.pieces, hover.point.position.x, host.edgeY)) < host.bar.barH + 6

    // a swell that runs along the line from one place to another
    function run(from, to, height) {
        if (Theme.reducedMotion || !host.awake || !InklineState.show) return
        swell.stop()
        line.pulseX = from
        swellX.from = from; swellX.to = to; swellK.to = height || 9
        swellX.duration = Theme.animMs(260 + Math.min(420, Math.abs(to - from) * 0.45))
        swell.start()
    }
    SequentialAnimation {
        id: swell
        NumberAnimation { id: swellK; target: line; property: "pulseK"; from: 0; duration: Theme.animMs(90) }
        NumberAnimation { id: swellX; target: line; property: "pulseX"; easing.type: Easing.InOutCubic }
        NumberAnimation { target: line; property: "pulseK"; to: 0; duration: Theme.animMs(220); easing.type: Easing.OutCubic }
    }

    // workspaces: the ink jumps from the old one to the new one (WorkspacesModule)
    InklineHop { id: hopInk; anchors.fill: parent; outward: host.outward; opacity: line.opacity }
    function hop(a, b) {
        if (!host.awake || !a || !b || a === b || !(a.width > 0) || !(b.width > 0)) return
        const p = a.mapToItem(host, a.width / 2, a.height / 2), q = b.mapToItem(host, b.width / 2, b.height / 2)
        hopInk.go(Qt.vector4d(p.x, p.y, a.width * 0.4, a.height * 0.35), Qt.vector4d(q.x, q.y, b.width * 0.4, b.height * 0.35))
        host.run(p.x, q.x, 7)
    }

    // ── services held ── only while they are needed
    UsersDemand { service: MprisService; active: host.awake && InklineState.show && host.song }
    QtObject {
        id: hold
        readonly property bool hears: host.awake && InklineState.show && InklineState.sound && MprisService.playing && !AudioService.muted && !Theme.reducedMotion && !ContextProfile.lowMotion && !line.plain
        property bool _spec: false
        property bool _writer: false
        function spec(on) { if (on === hold._spec) return; hold._spec = on; AudioService.spectrumUsers = Math.max(0, AudioService.spectrumUsers + (on ? 1 : -1)) }
        function writer(on) { if (on === hold._writer) return; hold._writer = on; InklineState.writers += on ? 1 : -1; ActivityService.users = Math.max(0, ActivityService.users + (on ? 1 : -1)) }
        onHearsChanged: hold.spec(hold.hears)
        Component.onCompleted: hold.spec(hold.hears)
    }
    property var bins: []
    Connections {
        target: AudioService
        enabled: hold.hears
        function onSpectrumChanged() {
            host.bins = I.follow(host.bins, AudioService.spectrum, 1 / 30)
            line.specA = Qt.matrix4x4(...Well.slice16(host.bins, 0)); line.specB = Qt.matrix4x4(...Well.slice16(host.bins, 16))
        }
    }

    // ── pictures ── two, so one can leave while the other comes
    readonly property var stage: host.bar.popouts
    readonly property string pictured: host.awake && InklineState.pictures && host.stage && host.stage.open ? I.pictureOf(host.stage.shownName) : ""
    property bool second: false
    onPicturedChanged: {
        const was = host.second ? picB : picA, now = host.second ? picA : picB
        if (was.wanted) was.close(host.pictured ? 260 : 190)
        if (!host.pictured) return
        if (!now.away) now.drop()
        now.frozen = false
        now.open(host.pictured)
        host.second = !host.second
    }
    readonly property real size: host.bar.ink ? host.bar.ink.pictureSize : 140
    component Picture: InklinePicture {
        id: p
        property bool frozen: false
        property rect kept: Qt.rect(0, 0, 0, 0)
        readonly property rect here: {
            const s = host.stage, g = s ? s.panelItem : null, page = s ? s.page : null
            return g && page ? Qt.rect(g.x + (g.width - page.width) / 2 + 12, g.y + (s.isBottom ? g.height - page.height : 0) + 12 + page.notchPad + host.outward * s.growItem.over, host.size, host.size) : p.kept
        }
        anchors.fill: parent
        box: p.wanted ? p.here : p.kept
        onHereChanged: if (p.wanted) p.kept = p.here
        onWantedChanged: if (p.wanted) p.kept = p.here
        mouth: Qt.vector4d(host.stage ? host.stage.center : 0, host.stage ? I.yAt(host.pieces, host.stage.center, host.stage.hostBounds.T) : 0, 90, host.outward)
        clipAt: host.stage ? (host.stage.isBottom ? host.stage.growItem.y : host.stage.growItem.y + host.stage.growItem.height) : 1e6
        clipL: host.stage ? host.stage.growItem.x + 1 : -1e6; clipR: host.stage ? host.stage.growItem.x + host.stage.growItem.width - 1 : 1e6
        ptr: host.stir
        ptrK: p.wanted && host.stir.x > -900 && !Theme.reducedMotion ? 1 : 0
    }
    property point stir: Qt.point(-999, -999)   // the pointer over a picture (InklinePictureArea)
    Picture { id: picA }
    Picture { id: picB }

    // ── words ──
    readonly property var midSec: host.bar.sectionItem("center")
    readonly property real wordsX: host.midSec && host.midSec.width > 1 ? (host.box ? host.box.x : 0) + host.midSec.x + host.midSec.width / 2 : host.bar.width / 2
    readonly property real wordsRoom: {
        const l = host.bar.sectionItem("left"), r = host.bar.sectionItem("right"), o = host.box ? host.box.x : 0
        const a = l && l.visible && l.width > 1 ? o + l.x + l.width : host.x0, b = r && r.visible && r.width > 1 ? o + r.x : host.x1
        return Math.min(620, 2 * Math.min(host.wordsX - a, b - host.wordsX) - 40)
    }
    readonly property bool canWrite: host.awake && !host.filled && InklineState.news && host.primary && host.pieces.length > 0 && host.wordsRoom >= 150
        && !host.bar.prismCenter && !host.bar.isCutout && !host.bar.pillMode && !ActivityService.enabled
    onCanWriteChanged: { hold.writer(host.canWrite); if (!host.canWrite) words.hush() }
    Component.onCompleted: { hold.writer(host.canWrite); if (host.primary) InklineState.setDock(host.output, host.dock) }
    // the middle's own modules make room while it speaks (DynamicBar, SectionStrip)
    property real dim: words.shown ? 0 : 1
    Behavior on dim { NumberAnimation { duration: Theme.animMs(150) } }
    InklineWords {
        id: words
        anchors.fill: parent
        bar: host.bar
        cx: host.wordsX
        // words wider than the bay under them rise from the straight edge: beside the bay its floor is out over the desktop
        readonly property real floorY: I.yAt(host.pieces, host.wordsX, host.edgeY)
        lineY: I.yAt(host.pieces, host.wordsX - words.wide * 0.75, host.edgeY) === words.floorY ? words.floorY : host.edgeY
        cy: host.box ? host.edgeY - host.outward * (host.bar.barH / 2 - 1) + (host.midSec && host.bar.notchDepth > 0 ? host.midSec.y : 0) : host.edgeY - host.outward * (host.bar.barH / 2 - 1)
        room: Math.max(60, host.wordsRoom)
        outward: host.outward
        island: !host.box && host.bar.shape !== "frameless"
        hostW: host.midSec ? host.midSec.width : 0
        onPicked: kind => {
            const page = kind === "music" ? "player" : "notifications"
            if (host.stage && host.stage.triggers.some(t => t.name === page)) host.stage.toggleNamed(page, false)
            else if (kind === "notify") Ui.notificationsOpen = true
        }
    }
    readonly property var terms: ({ volume: qsTr("Volume"), muted: qsTr("Muted"), brightness: qsTr("Brightness"), charging: qsTr("Charging") })
    function tell(e) {
        if (!host.canWrite) return
        const w = I.words(e, host.terms)
        if (!w) return
        if (I.isLevel(e.kind)) { host.level = e.muted ? 0 : I.clamp(e.value, 0, 1); levelTimer.restart() }
        words.say(w)
    }
    // ActivityService is the shell's one list of what just happened; its values arrive one by one, so read them together
    property bool heard: false
    function listen() {
        host.heard = false
        const a = ActivityService
        if (a.transientKind === "") { if (!own.running) words.hush(); return }
        if (a.transientKind === "notify" && Ui.notchOwnsNotifications) return
        own.stop()
        host.tell({ kind: a.transientKind, title: a.transientTitle, body: a.transientBody, app: a.transientApp, value: a.transientValue, muted: a.transientMuted, urgency: a.transientUrgency })
    }
    function later() { if (!host.heard) { host.heard = true; Qt.callLater(host.listen) } }
    Connections {
        target: ActivityService
        enabled: host.canWrite
        function onTransientKindChanged() { host.later() }
        function onTransientTitleChanged() { host.later() }
        function onTransientBodyChanged() { host.later() }
        function onTransientValueChanged() { host.later() }
        function onTransientMutedChanged() { host.later() }
    }
    // news of its own: brightness, recording, the network
    Timer { id: own; interval: 2600; onTriggered: if (ActivityService.transientKind === "") words.hush() }
    function mine(e, ms) { host.tell(e); own.interval = ms; own.restart() }
    readonly property double born: Date.now()
    Connections {
        target: InklineState
        enabled: host.canWrite
        function onLevelled(kind, value, muted) { host.mine({ kind: kind, value: value, muted: muted }, 1500) }
    }
    Connections {
        target: CaptureService
        enabled: host.canWrite
        function onRecordingChanged() { host.mine({ kind: "recording", title: CaptureService.recording ? qsTr("Recording the screen") : qsTr("Recording stopped") }, 2400) }
    }
    Connections {
        target: NetworkService
        function onConnectedChanged() {
            if (Date.now() - host.born < 8000) return
            if (NetworkService.connected) { host.dropped = false; host.mine({ kind: "net", title: qsTr("Connected"), body: NetworkService.ssid }, 2600) }
            else { host.dropped = true; droppedTimer.restart(); host.mine({ kind: "net", title: qsTr("No network"), fault: true }, 4500) }
        }
    }
    // the search opens from the bar: the ink runs to its mouth
    Connections {
        target: Ui
        enabled: InklineState.search
        function onLauncherOpenChanged() {
            if (!Ui.launcherOpen || !host.dock) return
            const t = []
            for (const n of ["left", "center", "right"]) host.bar.collectSlots(host.bar.sectionItem(n), t)
            const b = t.find(s => s.key === "launcher" && s.visible)
            host.run(b ? b.mapToItem(host, b.width / 2, 0).x : host.x0, host.dock.mid, 11)
        }
    }
}
