pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "FrameMusicMath.js" as FM

// FrameMusicSwell — the screen frame moving with music. Twelve eased spectrum sectors push the frame's own edge inward
// (FrameSwellField draws it: the frame's fill, light, and the frame's line at the moved edge). `presence` is how far the frame
// has let go of its resting shape: at 0 it is exactly the plain frame, nothing is drawn here and nothing ticks.
Item {
    id: root

    property var levels: []
    property bool active: true
    property bool demo: false
    property bool swells: true                // false: the music does not push the edge, only the effects below change the frame
    property alias fx: fx                     // the frame's own effects (drops, reach, lightning, spark, alerts, battery)
    property var points: null                 // the dark room's numbers the lower edge rises to (Ui.framePoints)
    readonly property bool drawn: root.presence > 0.002 || fx.shown || points !== null
    // the edge's height at a place on the loop (0..1), close to what the shader draws, and whether that edge may move
    function heightAt(place) {
        const at = ((place - root.phase * (root.flow === "counterclockwise" ? -1 : 1)) % 1 + 1) % 1 * FM.BANDS, i = Math.floor(at) % FM.BANDS
        const level = Math.pow(Math.max(0, root.bands[i] + (root.bands[(i + 1) % FM.BANDS] - root.bands[i]) * (at - Math.floor(at))), 0.8)
        return root.depth * root.presence * Math.min(0.74, 0.04 + root.thickness * 0.2 + level * 0.44 * (0.4 + 0.7 * root.audioRange))
    }
    function raises(place) {
        const w = opening[2] - opening[0], h = opening[3] - opening[1], d = place * 2 * (w + h)
        return (root.edges || []).indexOf(d < w ? "top" : d < w + h ? "right" : d < 2 * w + h ? "bottom" : "left") >= 0
    }

    // Edge composition
    property var edges: ["top", "right", "bottom", "left"]
    property real depth: 142
    property real span: 1.0
    property real position: 0.5
    property real taper: 0.0
    // the frame it is: opening, corners, bays (Geometry.cutoutBays, along each edge from the opening's corner), line and fill
    property var opening: [0, 0, width, height]
    property real cornerRadius: 0             // px on screen, from the layer
    property real cornerChamfer: 0            // > 0: cut corners (wins over the radius)
    property var topBays: []
    property var bottomBays: []
    property var leftBays: []
    property var rightBays: []
    property var panels: []                   // widgets hanging from the frame: bays with their "side", 0..3 clockwise from the top
    property real panelRound: 0
    property var barTop: null                 // a floating bar { x0, x1, depth, slope } the frame flows round while it plays
    property var barBottom: null
    property real barBeside: 0                // how deep the room beside a floating bar's notch is: the light fills it up to the bar
    // an open panel's mouth: the frame meets the panel's shoulders at one height, which PanelSwell lowers them to
    property real mouthDepth: 0
    readonly property real mouth: mouthDepth * presence
    property real holdTopReach: 0             // how far the panel reaches: the frame does not shine through it
    property real holdBottomReach: 0
    property real holdTopFrom: 0              // and where it starts
    property real holdBottomFrom: 0
    property var holdTop: [0, 0]
    property var holdBottom: [0, 0]
    property real holdTopAmount: 0
    property real holdBottomAmount: 0
    property color lineColor: Theme.windowLine
    property real lineWidth: 1
    property bool lineGlow: false
    property real lineDepth: 0                // px of the plate beside the opening that are filled here (BezelPaint.lineDepth)
    property var keyline: ({ width: 0, alpha: 0 })
    property color plateTop: "transparent"
    property color plateBottom: "transparent"
    property string join: "auto"
    property real cornerBlend: 0.62
    property string flow: "clockwise"

    // Look
    property string material: "silk"
    property string shape: "flow"
    property string effect: "clean"
    property string colorMode: "flow"
    property string profile: "flat"
    property real accentStrength: 0.7

    // Material & response tuning
    property real bodyOpacity: 0.32
    property real crestStrength: 0.9
    property real glow: 0.52
    property real glowSpread: 0.48
    property real audioRange: 0.78
    property real thickness: 0.22
    property real detail: 0.42
    property real effectStrength: 0.38
    property real bassDrive: 0.88
    property real trebleDrive: 0.68
    property real transientStrength: 0.9
    property real beatGlow: 0.64
    property real compression: 0.12
    property real sensitivity: 1.0
    property real colorSpeed: 0.35
    property real motionSpeed: 1.0
    property real idleMotion: 0.14
    property string idleMode: "ambient"
    property real restPresence: 0.58
    property real attack: 1.05
    property real release: 0.82
    property int smoothing: 2
    property real strength: 0.92

    // what the field draws from, all 0..1 (phase wraps)
    property var bands: root._zero
    property var peaks: root._zero           // the same bands, falling back slowly
    property real energy: 0                   // loudness
    property real pulse: 0                    // the low end
    property real onset: 0                    // a sudden rise in loudness
    property real phase: 0
    property real presence: 0

    readonly property var _zero: new Array(FM.BANDS).fill(0)
    property var _eased: root._zero
    property var _heard: null                 // FM.hear of the last spectrum; null: listen again
    readonly property var _hearing: [root.sensitivity, root.compression, root.profile, root.accentStrength, root.smoothing, root._playing, root.demo]
    onLevelsChanged: root._heard = null
    on_HearingChanged: root._heard = null
    property real _usual: 0                   // loudness over the last second or so, what a sudden rise is measured against
    property real _motion: 0                  // 1 while sound plays, then runs down, and the travel round the frame with it
    property real _demoTime: 0
    readonly property bool _playing: root.active && (root.demo || (root.levels || []).some(v => v > 0.008))
    readonly property bool playing: _playing
    readonly property real _presenceGoal: !root.swells ? 0 : root._playing ? 1 : root.active && root.idleMode === "ambient" ? root.restPresence : 0
    readonly property bool _still: root._motion === 0 && root.presence === root._presenceGoal && root.energy === 0

    // Every frame costs a full-screen repaint. A machine that cannot keep 60 a second gets 30, evenly, until the
    // music starts again: one busy moment does not slow it for good.
    property bool _half: false
    Timer {
        id: ticker
        property real last: 0
        property int beat: 0
        property real late: 0                 // smoothed share of ticks that came more than half a tick late
        interval: root._half ? 33 : root._playing && root.swells || fx.lively ? 16 : root._playing || !root._still ? 33 : 50
        running: root.active && root.visible && !Theme.reducedMotion && (root._playing && (root.swells || fx.hears) || !root._still || fx.busy)
        repeat: true
        onRunningChanged: { last = 0; late = 0; if (running) root._half = false; if (!running && Theme.reducedMotion) root.reset() }
        onTriggered: {
            // a repaint can get lost while a panel opens over a message; Qt then asks for no other, and the frame would stand
            // still. Asking costs as much as the sums of a step, so every fourth time
            if (++beat % 4 === 0 && root.Window.window) root.Window.window.requestUpdate()
            const now = Date.now(), dt = last > 0 ? (now - last) / 1000 : interval / 1000
            last = now
            if (root._playing && !root._half) {
                late += ((dt * 1000 > interval * 1.5 ? 1 : 0) - late) * 0.02
                if (late > 0.6) root._half = true
            }
            root.step(Math.min(0.1, dt))
        }
    }

    function reset() {
        bands = _zero; peaks = _zero; _eased = _zero
        energy = 0; pulse = 0; onset = 0; presence = 0; _usual = 0; _motion = 0; _half = false; fx.reset(); field.take(_zero, _zero)
    }
    onActiveChanged: if (!active) reset()

    // toward a target, and exactly onto it once the rest cannot be seen
    function glide(value, target, dt, rise, fall) {
        const next = FM.ease(value, target, dt, rise, fall)
        return Math.abs(next - target) < 0.002 ? target : next
    }

    // 60 of these a second, so: a spectrum is worked out once (30 come a second), and every property is written once
    function step(dt) {
        if (root.demo) { root._demoTime += dt; root._heard = null }
        const smoothing = root.smoothing
        if (!root._heard) root._heard = FM.hear(!root._playing ? [] : root.demo ? FM.demoLevels(root._demoTime) : root.levels,
                                                root.sensitivity, root.compression, root.profile, root.accentStrength, smoothing)
        const now = root._heard.bands, loud = root._heard.loud

        // smoothing also slows the movement; attack and release are speeds
        const soft = 1 + smoothing * 0.2
        const rise = 0.04 * soft / Math.max(0.2, root.attack), fall = 0.13 * soft / Math.max(0.2, root.release)
        const eased = FM.follow(root._eased, now, dt, rise, fall, 0.002), bands = FM.relief(eased, 0.6)
        const peaks = FM.follow(root.peaks, bands, dt, 0, fall * 4, 0.002)
        root._eased = eased
        root.peaks = peaks
        root.bands = bands

        root.energy = root.glide(root.energy, loud, dt, rise * 2, fall * 2)
        root._usual = root.glide(root._usual, loud, dt, 0.9, 0.9)
        root.onset = root.glide(root.onset, Math.min(1, Math.max(0, loud - root._usual - 0.04) * 5), dt, 0.03, 0.2)
        root.pulse = root.glide(root.pulse, Math.max(now[0], now[1]), dt, 0.05, 0.22)

        root.presence = root.glide(root.presence, root._presenceGoal, dt, 0.28, 0.6)
        root._motion = root.glide(root._motion, root._playing ? 1 : 0, dt, 0.2, 0.9)
        // one trip round the frame takes about 15 s in quiet music and about 6 s in loud
        root.phase = (root.phase + dt * root.motionSpeed * root._motion * (0.065 + root.energy * 0.1)) % 1
        fx.step(dt)
        field.take(bands, peaks)
    }

    FrameFx { id: fx; anchors.fill: parent; swell: root; awake: root.active }

    FrameSwellField {
        id: field
        swell: root
        anchors.fill: parent
        visible: root.active && root.drawn && root.width > 1 && root.height > 1
    }
}
