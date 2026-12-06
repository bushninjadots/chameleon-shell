pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components
import qs.modules.reactor
import "../../components/Spring.js" as Spring
import "ReactorGeom.js" as G

// ReactorContent — the Corner Reactor (sandbox src/components/reactor.js) as a plain Item, so CornerReactor hosts it
// and tools/reactor-check.mjs mounts it offscreen. Collapsed: the dial (ReactorDial: art disc with the visualiser in it,
// progress ring, counter-rotating rings, orbiting caption and satellite, play-time hub). Hover (160 ms in / 420 ms out)
// or a click on the dial (pins it): the rings spin up and unwind, the dial grows 18 % and the panel (ReactorPanel) unrolls toward the
// screen centre on the shared spring (SpringTravel). Frames run only while visible, motion is on and something moves:
// playing, open, or settling. Per-skin look from layout.skin: none (Chameleon), cyber (Neon Noir), relay (Overcast).
Item {
    id: root
    property bool active: true
    property string screenName: ""
    property real screenWidth: 1920

    readonly property var cfg: ShellState.layout.reactor || {}
    readonly property var side: G.corner(root.cfg.corner)
    readonly property bool atLeft: root.side.left
    readonly property bool atTop: root.side.top
    readonly property real r0: Math.max(50, Math.min(150, (Number(root.cfg.size) || 150) / 2))

    // ── skin ── (themed presets: signal = accent, nominal = accent2)
    readonly property string skin: ShellState.layout.skin || "none"
    readonly property bool cyber: root.skin === "cyber"
    readonly property bool relay: root.skin === "relay"
    readonly property bool neon: root.cyber || (root.skin === "none" && ShellState.theme.lockPalette === true
        && (ShellState.geometry.global?.border === "glow" || ShellState.geometry.global?.border === "accent"))
    readonly property color ink: (root.skin === "none" && !root.neon) ? Theme.decor : Theme.signal
    readonly property color ink2: (root.skin === "none" && !root.neon) ? Theme.muted : Theme.nominal
    readonly property color progInk: root.neon ? Theme.nominal : Theme.signal
    readonly property color dim: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.18)
    readonly property color edge: ShellState.geometry.global?.border === "none" ? "transparent"
        : root.relay ? Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.3)
        : root.neon ? Qt.rgba(root.ink.r, root.ink.g, root.ink.b, 0.6) : Theme.hairline
    readonly property bool glow: root.neon
    readonly property real segW: root.relay ? 2 : root.neon ? 7 : 4
    readonly property real segWOpen: root.relay ? 1 : root.neon ? 3 : 2

    // ── expansion ── (progress/velocity are driven by SpringTravel)
    property real progress: 0
    property real velocity: 0
    readonly property real e: Math.max(0, Math.min(1.1, root.progress))
    property bool hovered: false
    readonly property bool pinned: ReactorState.pinned && (!ReactorState.screenName || ReactorState.screenName === root.screenName)
    readonly property bool want: root.pinned || root.hovered
    readonly property bool panelOpen: root.active && root.e >= 0.02
    onWantChanged: travel.go(root.want ? 1 : 0)
    onPinnedChanged: if (root.pinned) root.forceActiveFocus()

    SpringTravel { id: travel; target: root }

    // ── placement ── (the dial grows and stays clear of the corner edges; the panel unrolls beside it)
    readonly property real rr: root.r0 * (1 + root.e * 0.18)
    readonly property real rMax: root.r0 * 1.18
    readonly property real margin: 22
    readonly property real cx: root.atLeft ? root.margin + root.rr * 1.08 : root.width - root.margin - root.rr * 1.08
    readonly property real cy: root.atTop ? root.margin + root.rr * 1.08 : root.height - root.margin - root.rr * 1.08
    readonly property real pw: Math.max(360, Math.min(600, root.screenWidth - (root.rMax * 2.3 + 80)))
    readonly property real ph: 290
    readonly property real px: root.atLeft ? root.cx + root.rr * 1.02 : root.cx - root.rr * 1.02 - root.pw
    readonly property real py: Math.max(12, Math.min(root.height - root.ph - 12, root.atTop ? root.cy - 40 : root.cy - root.ph + 50))
    implicitWidth: Math.ceil(root.margin + root.rMax * 2.1 + root.pw + 16)
    implicitHeight: Math.ceil(Math.max(root.margin + root.rMax * 2.32 + 52, root.margin + root.rMax * 1.08 + root.ph - 28))

    // ── media clock ── (MPRIS reports the position once a second; extrapolate between reports for the rings and lyrics)
    property bool _mprisHeld: false
    function holdMpris(on) {
        if (on === root._mprisHeld) return
        root._mprisHeld = on
        MprisService.users = Math.max(0, MprisService.users + (on ? 1 : -1))
    }
    onActiveChanged: root.holdMpris(root.active)
    Component.onCompleted: { root.holdMpris(root.active); root.resync() }
    Component.onDestruction: root.holdMpris(false)

    property real pos: 0
    property real _basePos: 0
    property real _baseAt: 0
    readonly property real len: MprisService.length
    readonly property real prog: root.len > 0 ? Math.max(0, Math.min(1, root.pos / root.len)) : 0
    function resync() {
        root._basePos = MprisService.position
        root._baseAt = Date.now()
        if (!frames.running) root.pos = root._basePos
    }
    Connections {
        target: MprisService
        function onPositionChanged() { root.resync() }
        function onPlayingChanged() { root.resync() }
        function onTitleChanged() { root.resync() }
    }
    readonly property real kick: MprisService.playing ? G.kick(AudioService.spectrum) : 0

    // ── frame loop ── rings drift, spin up while unwinding; the disc turns while playing
    property real rotT: 0
    property real rotS: 0
    property real rotX: 0
    property real rotO: 0
    property real angle: 0
    property real spin: 0
    property real spinV: 0
    readonly property bool animate: root.active && root.visible && !Theme.reducedMotion
    onAnimateChanged: if (!root.animate) { root.spin = root.want ? 1 : 0; root.spinV = 0; root.resync() }
    function step(dt) {
        const goal = root.want ? 1 : 0
        const s = Spring.step(root.spin, root.spinV, goal, 40, 11.4, dt)
        const still = Math.abs(s.x - goal) < 0.001 && Math.abs(s.v) < 0.001
        root.spin = still ? goal : s.x
        root.spinV = still ? 0 : s.v
        const sp = root.spin, playing = MprisService.playing
        root.rotT = G.wrap360(root.rotT + dt * (-6 - sp * 90))
        root.rotS = G.wrap360(root.rotS + dt * (10 + sp * 160))
        root.rotX = G.wrap360(root.rotX + dt * (-4 - sp * 40))
        root.rotO = G.wrap360(root.rotO + dt * (playing ? 22 : 6))
        if (playing) root.angle = G.wrap360(root.angle + dt * 20)
        const p = playing ? root._basePos + (Date.now() - root._baseAt) / 1000 : root._basePos
        root.pos = root.len > 0 ? Math.min(root.len, p) : p
    }
    FrameAnimation {
        id: frames
        running: root.animate && (MprisService.playing || root.want || root.spin !== 0 || root.e > 0)
        onTriggered: root.step(Math.min(0.05, frameTime))
    }

    // ── hover intent ── the window takes pointer input only over the dial and the open panel (its mask)
    property bool hoverEnabled: true
    HoverHandler { id: hover; enabled: root.hoverEnabled; onHoveredChanged: hoverTimer.restart() }
    Timer { id: hoverTimer; interval: hover.hovered ? 160 : 420; onTriggered: root.hovered = root.hoverEnabled && hover.hovered }
    Keys.onEscapePressed: if (root.pinned) ReactorState.unpin()

    function togglePin() { ReactorState.toggle(root.screenName) }

    // input regions read by CornerReactor's mask
    property alias dialHit: dialHit
    property alias panelHit: panelHit
    Item {
        id: panelHit
        x: root.px
        y: root.py
        width: panel.visible ? root.pw : 0
        height: panel.visible ? root.ph : 0
    }
    ReactorDialHit { id: dialHit; host: root }
    ReactorDial { host: root }

    ReactorPanel {
        id: panel
        host: root
        x: root.px
        y: root.py
        width: root.pw
        height: root.ph
        u: Math.max(0, Math.min(1, (root.e - 0.08) / 0.92))
        visible: root.e >= 0.02
    }
}
