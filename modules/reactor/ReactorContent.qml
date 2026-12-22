pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components
import qs.modules.reactor
import "../../components/Spring.js" as Spring
import "ReactorGeom.js" as G

// ReactorContent — the Corner Reactor as a plain Item, so CornerReactor hosts it and tools/reactor-check.mjs mounts it
// offscreen (design/corner-reactor-handoff.md). Collapsed: the dial (one face, see dialStyle). A click pins it open (hover peeks):
// particle tendrils leave the dial's rim (reach), a thin bar (ReactorFlow draws it, ReactorBar holds its content)
// follows along the screen edge with a little overshoot and a droplet end, and the content rises in, left to right.
// Closing runs it back: content first, the bar retracts and the ribbons spiral into the dial, then one ring pulse.
// Motion is springs (Spring.step), so a toggle mid-way reverses without a jump. Frames run only while visible, motion
// is on and something moves (playing, the pointer over it, or a spring settling); reduced motion snaps, no particles.
// Per-skin look from layout.skin: none (Chameleon), cyber (Neon Noir), relay (Overcast).
Item {
    id: root
    property bool active: true
    property string screenName: ""
    property real screenWidth: 1920
    property real screenHeight: 1080

    readonly property var cfg: ShellState.layout.reactor || {}
    readonly property var side: G.corner(root.cfg.corner)
    readonly property bool atLeft: root.side.left
    readonly property bool atTop: root.side.top
    readonly property real r0: Math.max(50, Math.min(150, (Number(root.cfg.size) || 150) / 2))
    readonly property string dialStyle: root.cfg.dial === "vinyl" ? "vinyl" : root.cfg.dial === "hud" ? "hud" : "monolith"   // Monolith C-ring | HUD dial | record
    readonly property string triggerMode: root.cfg.trigger === "hover+click" ? "hover+click" : "click"   // hover peeks only in hover+click
    readonly property string visStyle: root.cfg.visStyle || "dots"                          // dots | bars | mirror | wave
    readonly property var sections: G.shownSections(root.cfg.sections, root.barLen)         // the bar's blocks that fit, in order
    function slotV(i) { return [root.c0, root.c1, root.c2, root.c3][Math.max(0, Math.min(3, i))] }
    readonly property real visV: root.sections.indexOf("vis") < 0 ? 0 : root.slotV(root.sections.indexOf("vis"))

    // ── skin ── (themed presets: signal = accent, nominal = accent2)
    readonly property string skin: ShellState.layout.skin || "none"
    readonly property bool cyber: root.skin === "cyber"
    readonly property bool relay: root.skin === "relay"
    readonly property bool neon: root.cyber || (root.skin === "none" && ShellState.theme.lockPalette === true
        && (ShellState.geometry.global?.border === "glow" || ShellState.geometry.global?.border === "accent"))
    readonly property color ink: (root.skin === "none" && !root.neon) ? Theme.decor : Theme.signal
    readonly property color ink2: (root.skin === "none" && !root.neon) ? Theme.muted : Theme.nominal
    // the bar's decorative accent (ribbons, waveform, spectrum): the prism tokens, so Matugen and skins recolour it live
    readonly property color accent: (root.skin === "none" && !root.neon) ? Theme.prismPrimary : Theme.signal
    readonly property color accent2: (root.skin === "none" && !root.neon) ? Theme.prismTertiary : Theme.nominal
    readonly property color progInk: root.neon ? Theme.nominal : Theme.signal
    readonly property color dim: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.18)
    readonly property bool glow: root.neon
    readonly property real segW: root.relay ? 2 : root.neon ? 7 : 4
    readonly property real segWOpen: root.relay ? 1 : root.neon ? 3 : 2

    // ── open / close ── want: pinned (click, IPC) or hovered (peek, hover+click only)
    property bool hovered: false
    property bool peekSpent: false
    onTriggerModeChanged: if (triggerMode === "click") hovered = false
    readonly property bool pinned: ReactorState.pinned && (!ReactorState.screenName || ReactorState.screenName === root.screenName)
    readonly property bool want: root.pinned || (root.triggerMode === "hover+click" && root.hovered)
    readonly property bool animate: root.active && root.visible && !Theme.reducedMotion
    property real tOpen: 9                   // seconds since want last changed
    property real reach: 0; property real reachV: 0
    property real bar: 0; property real barV: 0
    property real press: 0; property real pressV: 0
    property real c0: 0; property real c1: 0; property real c2: 0; property real c3: 0; property real c4: 0
    property real ringK: -1                  // rest pulse 0..1 after closing, -1 idle
    // the shelf: a scrollable list (ReactorShelf) that rises out of the bar above the tabs: next | playlists | songs | favs | search
    property string shelfKind: ""
    property real shelf: 0; property real shelfV: 0
    function openShelf(kind) {
        if (!kind) { root.closeShelf(); return }
        if (!root.pinned) ReactorState.toggle(root.screenName)   // the shelf takes typing: pin so the window can hold focus
        root.shelfKind = kind
        if (!root.animate) root.shelf = 1
    }
    function closeShelf() {
        root.shelfKind = ""
        if (!root.animate) root.shelf = 0
        dialHit.focusQuietly()
    }
    property bool ringArmed: false
    readonly property real e: Math.max(0, Math.min(1.1, root.bar))   // the dial's ring unwind follows the bar
    readonly property bool barOpen: root.active && root.bar > 0.02
    readonly property real openKick: G.kickAt(root.want, root.tOpen, Theme.animMs(220) / 1000)
    readonly property real kick: MprisService.playing ? G.kick(AudioService.spectrum) : 0   // the beat (dial beat ring, disc)
    readonly property real swallow: G.swallowAt(root.want, root.tOpen, Theme.animMs(280) / 1000, Math.max(0.001, Theme.animMs(440) / 1000))
    onWantChanged: {
        root.tOpen = 0
        root.pressV += root.want ? 14 : 9
        root.ringArmed = !root.want
        if (!root.want) root.shelfKind = ""
        if (!root.animate) root.snap()
    }
    // closing by hand under the pointer also ends the peek, until the pointer has left and come back
    onPinnedChanged: if (root.pinned) dialHit.focusQuietly(); else if (root.inZone) { root.peekSpent = true; root.hovered = false }
    // out, on the way out or folding back: the window sits above other windows for all of it (CornerReactor)
    readonly property bool raised: root.want || root.bar > 0.004 || root.reach > 0.004
    onAnimateChanged: if (!root.animate) root.snap()
    function snap() {                        // reduced motion / hidden: land at once, no particles
        const v = root.want ? 1 : 0
        root.reach = 0; root.reachV = 0; root.bar = v; root.barV = 0; root.press = 0; root.pressV = 0
        root.c0 = v; root.c1 = v; root.c2 = v; root.c3 = v; root.c4 = v
        root.ringK = -1; root.ringArmed = false; root.plumeA = 0
        root.shelf = root.shelfKind ? 1 : 0; root.shelfV = 0
        root.spin = v; root.spinV = 0
        media.resync()
    }

    // ── placement ── the dial sits in the corner; the bar runs along the edge away from it
    readonly property real rr: root.r0 * (1 - 0.06 * root.press)
    readonly property real margin: 22
    readonly property real off: G.dialOffset(root.margin, root.r0)
    readonly property real barLen: G.barLength(root.cfg.fit === true ? G.fitLength(root.cfg.sections) : root.cfg.barLength, root.screenWidth, root.off + root.r0 * 0.72)
    readonly property real cx: root.atLeft ? root.off : root.width - root.off
    readonly property real cy: root.atTop ? root.off : root.height - root.off
    readonly property var rect: G.barRect(root.cx, root.cy, root.r0, root.atLeft, root.barLen)
    readonly property real bx: root.rect.x
    readonly property real by: root.rect.y
    readonly property real bw: root.rect.w
    readonly property real bh: root.rect.h
    implicitWidth: Math.ceil(root.off + root.r0 * 0.72 + root.barLen + 110)
    // the island sizes to what it shows (a short list is short) and eases between heights when the list changes. The
    // window always has room for the tallest: resizing a layer surface mid-animation makes the dial jump for a frame.
    readonly property real shelfMax: Math.max(150, Math.min(G.SHELF_MAX, root.screenHeight - root.off - G.BAR_H / 2 - 114))
    readonly property real shelfHWant: Math.min(root.shelfMax, root._shelfFor === "artist" ? G.SHELF_MAX : shelfBox.wantH)
    property real shelfH: G.SHELF_H
    Binding on shelfH { value: root.shelfHWant; when: !root.animate || root.shelf < 0.01 }
    implicitHeight: Math.ceil(root.off + Math.max(root.r0 * 1.64 + 12, G.BAR_H / 2 + 34 + root.shelfMax))

    // ── media ── the clock, the scrub and the services held (ReactorMedia)
    ReactorMedia { id: media; host: root }
    property alias pos: media.pos
    property alias scrubbing: media.scrubbing
    property alias scrubFrac: media.scrubFrac
    readonly property real len: media.len
    readonly property real shownPos: media.shownPos
    readonly property real prog: media.prog
    function seekTo(sec) { media.seekTo(sec) }
    function flash(text) { cue.flash(text) }

    // ── audio ── the live spectrum while the bar is out (smoothed bass / energy, peak hold for the visualiser)
    readonly property var spec: root.barOpen && MprisService.playing ? AudioService.spectrum : []
    property var peaks: []
    property real bass: 0
    property real energy: 0
    // reduced motion: the dots still follow the music, at 10 Hz
    Timer { interval: 100; repeat: true; running: !root.animate && root.barOpen && MprisService.playing; onTriggered: root.peaks = G.peaks(root.peaks, root.spec, 0.1) }

    // ── pointer ── a passive hover over the dial and the bar (the window's input mask) stirs the flow, raises the
    // plume in the nearer bar edge and leans the dial
    property real mouseX: -999
    property real mouseY: -999
    property real mouseVX: 0
    property real mouseVY: 0
    readonly property bool pointerIn: hover.hovered
    property real plumeX: 0
    property real plumeA: 0
    property real plumeSide: -1
    property real leanX: 0
    property real leanY: 0
    property real leanTX: 0; property real leanTY: 0; property real plumeT: 0   // where lean / plume settle for the pointer
    property bool pointerSettling: false   // the pointer moved: frames until it is still and lean / plume have caught up
    readonly property bool dialHover: root.pointerIn && Math.hypot(root.mouseX - root.cx, root.mouseY - root.cy) < root.r0 * 1.3
    property real hoverK: root.dialHover ? 1 : 0            // the faces' hover look, eased both ways
    Behavior on hoverK { NumberAnimation { duration: Theme.animMs(180); easing.type: Easing.OutCubic } }

    // ── frame loop ──
    property real clock: 0
    property real inkClock: 0; property real inkRate: 0   // the Monolith ring's own time: it runs with the beat, the pointer and the bar, and coasts to a stop
    property real flowPhase: 0
    property real swirlPhase: 0
    property real rotT: 0; property real rotS: 0; property real rotX: 0; property real rotO: 0
    property real angle: 0; property real spin: 0; property real spinV: 0
    property real spinRate: 0                            // the record/dial turn: spins up on play, coasts down on pause
    readonly property bool sprung: Math.abs(root.barV) < 0.001 && Math.abs(root.reachV) < 0.001 && Math.abs(root.pressV) < 0.01
        && root.ringK < 0 && Math.abs(root.plumeA - root.plumeT) < 0.01 && Math.abs(root.spin - (root.want ? 1 : 0)) < 0.001
        && Math.abs(root.c0 - root.c4) < 0.001 && (root.c4 < 0.001 || root.c4 > 0.999)
        && Math.abs(root.leanX - root.leanTX) < 0.05 && Math.abs(root.leanY - root.leanTY) < 0.05 && Math.abs(root.shelfV) < 0.001
        && Math.abs(root.shelf - (root.shelfKind && root.bar > 0.9 ? 1 : 0)) < 0.002 && Math.abs(root.shelfH - root.shelfHWant) < 0.5
    readonly property bool settled: root.sprung && root.spinRate === 0
    function step(dt) {
        const want = root.want, speed = Math.max(0.2, Theme.motionPreset ? Theme.motionPreset.speed : 1), ds = dt / speed
        root.tOpen += dt
        root.clock = (root.clock + dt) % 1000
        const ms = s => Theme.animMs(s) / 1000
        const r = Spring.step(root.reach, root.reachV, G.lagTarget(want, root.tOpen, ms(10), ms(80)), 170, 23, ds)
        root.reach = Math.max(0, r.x); root.reachV = r.x < 0 || Math.abs(r.v) < 0.0005 && Math.abs(r.x - Math.round(r.x)) < 0.0005 ? 0 : r.v
        const b = Spring.step(root.bar, root.barV, G.lagTarget(want, root.tOpen, ms(30), ms(45)), 200, 25, ds)
        root.bar = Math.max(0, b.x); root.barV = b.x < 0 || Math.abs(b.v) < 0.0005 && Math.abs(b.x - Math.round(b.x)) < 0.0005 ? 0 : b.v
        const p = Spring.step(root.press, root.pressV, 0, 520, 22, ds)
        root.press = Math.abs(p.x) < 0.0005 && Math.abs(p.v) < 0.005 ? 0 : p.x; root.pressV = root.press === 0 ? 0 : p.v
        const rate = want ? 15 : 28, slot0 = ms(90), slot = ms(40)
        root.c0 = G.approach(root.c0, G.contentTarget(want, root.bar, root.tOpen, 0, slot0, slot), rate, ds)
        root.c1 = G.approach(root.c1, G.contentTarget(want, root.bar, root.tOpen, 1, slot0, slot), rate, ds)
        root.c2 = G.approach(root.c2, G.contentTarget(want, root.bar, root.tOpen, 2, slot0, slot), rate, ds)
        root.c3 = G.approach(root.c3, G.contentTarget(want, root.bar, root.tOpen, 3, slot0, slot), rate, ds)
        root.c4 = G.approach(root.c4, G.contentTarget(want, root.bar, root.tOpen, 4, slot0, slot), rate, ds)
        const sh = Spring.step(root.shelf, root.shelfV, root.shelfKind && root.bar > 0.9 ? 1 : 0, 240, 24, ds)
        root.shelf = sh.x; root.shelfV = Math.abs(sh.v) < 0.0005 && Math.abs(sh.x - Math.round(sh.x)) < 0.0005 ? 0 : sh.v
        if (!root.shelfKind && root.shelf < 0.004) root.shelf = 0
        root.shelfH = Math.abs(root.shelfH - root.shelfHWant) < 0.5 ? root.shelfHWant : G.approach(root.shelfH, root.shelfHWant, 13, ds)
        if (root.ringArmed && !want && root.bar < 0.02 && root.tOpen > ms(300)) { root.ringK = 0; root.ringArmed = false }
        if (root.ringK >= 0) root.ringK = root.ringK + ds / 0.24 > 1 ? -1 : root.ringK + ds / 0.24
        // audio
        const playing = MprisService.playing
        root.bass = G.approach(root.bass, playing ? G.kick(root.spec) : 0, 20, dt)
        root.energy = G.approach(root.energy, playing ? G.energy(root.spec) : 0, 8, dt)
        if (root.barOpen) root.peaks = G.peaks(root.peaks, root.spec, dt)
        root.inkRate = G.approach(root.inkRate, root.spinRate * (1 + 2.2 * root.kick) + 1.2 * root.hoverK + Math.min(3, Math.abs(root.barV) * 0.5), 5, dt)
        root.inkClock = (root.inkClock + dt * root.inkRate) % 3600
        root.flowPhase = (root.flowPhase + (150 + 320 * root.bass + 900 * (1 - Math.max(0, Math.min(1, root.bar)))) * ds) % 100000
        root.swirlPhase = (root.swirlPhase + (60 + 200 * root.bass + (root.dialHover ? 80 : 0)) / (root.r0 * 1.45) * ds) % (Math.PI * 200)
        // pointer
        const nearBar = root.pointerIn && root.bar > 0.5 && Math.abs(root.mouseY - root.cy) < G.BAR_H / 2 + 36
            && (root.atLeft ? root.mouseX > root.bx && root.mouseX < root.bx + root.bw * root.bar : root.mouseX < root.bx + root.bw && root.mouseX > root.bx + root.bw * (1 - root.bar))
        if (nearBar) { root.plumeSide = root.mouseY < root.cy ? -1 : 1; root.plumeX = G.approach(root.plumeX, root.mouseX, 14, dt) }
        root.plumeT = nearBar ? Math.min(1, 0.4 + Math.hypot(root.mouseVX, root.mouseVY) / 600) : 0
        root.plumeA = G.approach(root.plumeA, root.plumeT, nearBar ? 10 : 4.5, dt)
        if (Math.abs(root.plumeA - root.plumeT) < 0.002) root.plumeA = root.plumeT
        root.leanTX = root.dialHover ? (root.mouseX - root.cx) * 0.03 : 0; root.leanTY = root.dialHover ? (root.mouseY - root.cy) * 0.03 : 0
        root.leanX = G.approach(root.leanX, root.leanTX, 12, dt); root.leanY = G.approach(root.leanY, root.leanTY, 12, dt)
        root.mouseVX *= 0.85; root.mouseVY *= 0.85
        if (root.pointerSettling && Math.hypot(root.mouseVX, root.mouseVY) < 2) root.pointerSettling = false
        // dial rings and the media clock
        const s = Spring.step(root.spin, root.spinV, want ? 1 : 0, 40, 11.4, ds)
        const still = Math.abs(s.x - (want ? 1 : 0)) < 0.001 && Math.abs(s.v) < 0.001
        root.spin = still ? (want ? 1 : 0) : s.x
        root.spinV = still ? 0 : s.v
        const sp = root.spin
        root.rotT = G.wrap360(root.rotT + dt * (-6 - sp * 90))
        root.rotS = G.wrap360(root.rotS + dt * (10 + sp * 160))
        root.rotX = G.wrap360(root.rotX + dt * (-4 - sp * 40))
        root.rotO = G.wrap360(root.rotO + dt * (playing ? 22 : 6))
        root.spinRate = G.approach(root.spinRate, playing ? 1 : 0, playing ? 2.4 : 1.1, dt)
        if (!playing && root.spinRate < 0.003) root.spinRate = 0
        root.angle = G.wrap360(root.angle + dt * 20 * (playing && !root.animate ? 1 : root.spinRate))
        media.advance()
    }
    FrameAnimation {
        id: frames
        running: root.animate && (root.pointerSettling || !root.sprung || root.bar > 0.001 && (MprisService.playing || root.spinRate > 0 || root.tOpen < 1.5))   // a resting pointer is not motion
        onTriggered: root.step(Math.min(0.05, frameTime))
    }
    // closed and only turning with the music: step with the spectrum (30 a second), so one frame carries both; the timer
    // covers a player without one
    readonly property bool ticking: frames.running || coast.running
    Timer {
        id: coast
        property real last: 0
        interval: 50; repeat: true
        function tick() { const now = Date.now(); root.step(Math.max(0, Math.min(0.1, (now - coast.last) / 1000))); coast.last = now }
        running: root.animate && !frames.running && (MprisService.playing || root.spinRate > 0)
        onRunningChanged: coast.last = Date.now()
        onTriggered: if (Date.now() - coast.last > 45) coast.tick()
    }
    Connections { target: AudioService; enabled: coast.running; function onSpectrumChanged() { coast.tick() } }

    // ── hover ── always on (it leans the dial, parts the C-ring and names the song); in hover+click it also peeks
    property bool hoverEnabled: true
    HoverHandler {
        id: hover
        enabled: root.hoverEnabled
        onHoveredChanged: { root.pointerSettling = true }
        onPointChanged: {
            const pt = hover.point.position, v = hover.point.velocity
            root.mouseX = pt.x; root.mouseY = pt.y
            root.mouseVX = v.x; root.mouseVY = v.y
            root.pointerSettling = true
        }
    }
    // resting on the dial opens the bar; it stays while the pointer is on the dial or the bar, or a scrub is held, and a
    // short grace period covers the way to the rim buttons
    readonly property bool inZone: hover.hovered && (root.dialHover || root.bar > 0.25)
    onInZoneChanged: if (!root.inZone) root.peekSpent = false
    readonly property bool peeking: root.hoverEnabled && root.triggerMode === "hover+click" && !root.peekSpent && (root.inZone || root.scrubbing)
    onPeekingChanged: peekTimer.restart()
    Timer { id: peekTimer; interval: root.peeking ? 200 : 420; onTriggered: root.hovered = root.peeking }
    Keys.onEscapePressed: if (root.scrubbing) root.scrubbing = false; else if (root.shelfKind) root.closeShelf(); else if (root.pinned) ReactorState.unpin()

    function togglePin() { ReactorState.toggle(root.screenName) }

    // input regions read by CornerReactor's mask: the dial, and the drawn part of the bar
    property alias dialHit: dialHit
    property alias barHit: barHit
    property alias shelfHit: shelfBox
    property alias switchHit: dialSwitch
    property alias gearHit: gear
    readonly property rect visRect: barContent.visRect
    readonly property rect tabsRect: barContent.tabsRect
    Item {
        id: barHit
        readonly property real shown: root.bar > 0.02 ? Math.min(1, root.bar) : 0
        x: root.atLeft ? root.bx : root.bx + root.bw * (1 - barHit.shown)
        y: root.by
        width: root.bw * barHit.shown
        height: barHit.shown > 0 ? root.bh : 0
    }

    ReactorFlow { host: root; visible: root.bar > 0.004 || root.reach > 0.004 || root.animate }
    Item {                                               // the blocks never show past the bar's moving end
        id: barClip
        readonly property real front: root.bar > 0.995 ? root.bw : Math.max(0, root.bw * root.bar - 18)
        clip: root.bar <= 0.995
        x: root.atLeft ? root.bx : root.bx + root.bw - barClip.front
        y: root.by
        width: barClip.front
        height: root.bh
        ReactorBar { id: barContent; host: root; x: root.bx - barClip.x; width: root.bw; height: root.bh }
    }
    // the shelf sits over the tabs (the artist page is wider); without tabs it hugs the bar's far end
    readonly property string _shelfFor: root.shelfKind || root._lastShelf
    readonly property real shelfW: Math.min(root.bw - 70 - root.r0 * 0.9, root._shelfFor === "customize" ? 760 : root._shelfFor === "artist" ? 700 : Math.max(400, root.tabsRect.width + 20))
    readonly property real shelfX: Math.min(Math.max(root.bx + (root.atLeft ? root.r0 * 0.9 : 30), root._shelfFor === "customize" ? (root.atLeft ? 0 : 1e5) : root.tabsRect.width > 0 ? root.tabsRect.x - 10 : (root.atLeft ? root.bx + root.bw : root.bx)),
                                            root.bx + root.bw - (root.atLeft ? 70 : root.r0 * 0.9) - root.shelfW)
    property string _lastShelf: ""
    onShelfKindChanged: if (root.shelfKind) root._lastShelf = root.shelfKind
    ReactorShelf {
        id: shelfBox
        host: root
        x: root.shelfX
        width: root.shelfW
        height: root.shelfH + 6
        y: root.atTop ? root.by + root.bh - 6 : root.by - root.shelfH
    }
    ReactorDialHit { id: dialHit; host: root }
    // only the chosen face is built (each holds springs, a shader or the spectrum); it fades in on a switch, and dims
    // with no player
    Item {
        opacity: MprisService.hasPlayer ? 1 : 0.72
        Behavior on opacity { NumberAnimation { duration: Theme.animMs(220) } }
        Loader {
            id: face
            sourceComponent: root.dialStyle === "vinyl" ? vinylFace : root.dialStyle === "hud" ? hudFace : monolithFace
            onLoaded: if (root.animate) faceIn.restart()
            NumberAnimation { id: faceIn; target: face; property: "opacity"; from: 0; to: 1; duration: Theme.animMs(260); easing.type: Easing.OutCubic }
        }
        Component { id: monolithFace; ReactorMonolithDial { host: root } }
        Component { id: hudFace; ReactorDial { host: root } }
        Component { id: vinylFace; ReactorVinyl { host: root } }
    }
    ReactorScrubCue { id: cue; host: root; hit: dialHit }
    ReactorPeek { host: root; hit: dialHit; suppressed: cue.flashOn }

    ReactorRimPill { host: root; a: dialSwitch; b: gear }
    ReactorDialSwitch { id: dialSwitch; host: root }
    ReactorDialSwitch { id: gear; host: root; settings: true }
}
