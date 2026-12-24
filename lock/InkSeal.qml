// InkSeal — one per lock: steps lock/Seal.js and publishes what the ink is doing to every screen's SealFace. The clock runs
// only while something moves, so a lock left alone draws nothing until the minute changes.
// No qs.* imports: the lock runs as its own Quickshell config.
import QtQuick
import "Seal.js" as S
import "Sleeper.js" as Z

Item {
    id: seal
    visible: false
    property bool reducedMotion: false
    property string phase: "idle"        // idle | bad | ok, from the lock
    property bool busy: false
    property int passLen: 0
    property string timeText: ""
    property bool finger: false          // the reader wants a finger: its picture takes the clock's place
    property bool gpu: true              // a face that finds no graphics card says so
    property string inkLevel: "full"     // layout.inkLevel: full | light | off
    readonly property bool inked: gpu && inkLevel !== "off"
    readonly property bool still: reducedMotion || !inked
    readonly property bool resting: _s.resting && _rev >= 0

    // published once a frame
    property real level: 0
    property real lean: 0
    property real wet: -1
    property real check: 0
    property real spin: 0
    property real ok: 0
    property real bad: 0
    property real rest: 0
    property real burst: -1
    property real burstLevel: 0
    property real form: 1e5
    property real swap: 1
    property real scatter: 0
    property real sharp: 1
    property real face: 1
    property real q: 0
    property real ph: 1
    property real kind: 0
    property real fingerShow: 0
    // the Sleeper (Sleeper.js), one for all screens: he gathers behind the time while you type. Locking he draws the frozen
    // desktop in, unlocking he lets the background out
    property bool sleeper: false
    property var sleep: Z.make(Math.random() * 20)
    property int beat: 0
    property string breath: ""           // "" | in | out
    property real bq: 0                  // how far that is, 0..1
    property bool veiled: false          // the time waits until the desktop is gone
    property var evA: Qt.matrix4x4()
    property var evB: Qt.matrix4x4()
    property var evC: Qt.matrix4x4()
    property string shownText: ""        // the time on screen, and the one it is turning from
    property string wasText: ""
    property point shift: Qt.point(0, 0) // while resting the time sits somewhere else each minute

    property var _s: S.make(1 + Math.floor(Math.random() * 1e6))
    property int _rev: 0
    property bool _moving: false
    property bool hold: false            // the change-over: both windows must show the very same picture, so it stands still

    function wake() { if (hold) return; if (!_moving || still) tick(0); _moving = !still }      // the first frame already shows it; still never gets another
    function tick(dt) {
        const s = _s
        _moving = S.step(s, dt, still)
        if (sleeper) {
            if (still) { breath = ""; unveil() }
            if (breath !== "") bq = Math.min(1, bq + dt * 1000 / (breath === "in" ? Z.INHALE : Z.EXHALE))
            if (veiled && bq >= 0.6) unveil()
            const goal = breath !== "" ? Z.breathGoal(breath, bq) : s.level > 0 ? 0.42 + 0.38 * s.level : 0
            if (still) sleep.form = 0; else if (Z.step(sleep, dt, goal, breath !== "", false)) _moving = true
            if (bq >= 1) breath = ""
            if (breath !== "") _moving = true
            beat++
        }
        level = s.level; lean = s.lean; check = s.check; spin = s.spin; ok = s.ok; bad = s.bad; rest = s.rest
        wet = s.now - s.landed < 700 ? s.now - s.landed : -1
        burst = s.now - s.burstAt < 900 ? s.now - s.burstAt : -1; burstLevel = s.burstLevel
        form = Math.min(1e5, s.now - s.formAt); swap = Math.min(1, (s.now - s.swapAt) / S.SWAP)
        scatter = S.scatter(s); sharp = s.sharp; face = s.face
        kind = s.pour === "cover" ? 1 : s.pour === "drain" ? 2 : 0; q = S.pourAmount(s); ph = s.phase
        evA = Qt.matrix4x4(...S.matrix(s, 0)); evB = Qt.matrix4x4(...S.matrix(s, 1)); evC = Qt.matrix4x4(...S.matrix(s, 2))
    }
    // the lock changes several things in one go (busy, phase, the letters): look once, when it is done
    function sync() {
        const mode = phase === "ok" ? "ok" : phase === "bad" ? "bad" : busy ? "check" : "idle"
        if (mode === "bad" && _s.mode !== "bad" && sleeper && !still) Z.startle(sleep)
        S.setMode(_s, mode)
        if (passLen > 0 || busy) unveil()
        if (mode === "idle") S.setLen(_s, passLen)
        poke(); wake()
    }
    onPhaseChanged: Qt.callLater(sync)
    onBusyChanged: Qt.callLater(sync)
    onPassLenChanged: Qt.callLater(sync)
    onStillChanged: Qt.callLater(wake)

    function begin(covering, inhale) {
        shownText = timeText; S.begin(_s, covering && !still)
        if (inhale && sleeper && !still) { veiled = _s.veiled = true; _s.face = 0; breath = "in"; bq = 0 }
        poke(); wake()
    }
    function unveil() { if (!veiled) return; veiled = _s.veiled = false; _s.formAt = _s.now; _s.sharp = 0 }
    function covered() { if (_s.pour === "cover") _s.pour = ""; wake() }
    function drain() { if (sleeper) { bq = 0; breath = "out" } else S.pour(_s, "drain"); wake() }
    onTimeTextChanged: {
        if (shownText === "" || timeText === shownText) return
        wasText = shownText; shownText = timeText; _s.swapAt = _s.now
        if (_s.resting) shift = Qt.point(Math.random() * 2 - 1, Math.random() * 2 - 1)
        wake()
    }
    onFingerChanged: { poke(); if (still) fingerShow = finger ? 1 : 0; else { toFinger.to = finger ? 1 : 0; toFinger.restart() } }
    NumberAnimation { id: toFinger; target: seal; property: "fingerShow"; duration: S.SWAP }

    // left alone it dims to the time. Any key or the pointer brings it back, and that key counts
    function poke() {
        if (_s.resting) { _s.resting = false; _rev++; wake() }
        if (phase !== "ok" && !busy) idle.restart(); else idle.stop()
    }
    Timer {
        id: idle; interval: 25000
        onTriggered: {
            if (seal.passLen > 0 || seal.finger) return
            seal.shift = Qt.point(Math.random() * 2 - 1, Math.random() * 2 - 1)
            seal._s.resting = true; seal._rev++; seal.wake()
        }
    }
    property real _due: 0                // with the Sleeper: 60 pictures a second at most (Sleeper.js FRAME)
    FrameAnimation {
        running: seal._moving && !seal.hold
        onTriggered: { seal._due += Math.min(0.05, frameTime); if (!seal.sleeper || seal._due >= Z.FRAME * 0.6) { const dt = seal._due; seal._due = 0; seal.tick(dt) } }
    }
}
