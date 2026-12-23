import QtQuick
import qs.services
import "../../components/Spring.js" as Spring
import "Inkwell.js" as I

// InkwellInk — what the ink is doing. The player's state picks a resting shape (the cover, a pool under a play sign, a
// swirl while loading, a thin pool when nothing plays); show() puts a sign or a number up for a moment; pourTo() lets a song's ink
// out by the mouth and the next one's in. Everything is a spring or a clock that step() moves, so any of it can be turned
// round half-way. `busy` is false once it all lies still. Reduced motion lands at once.
QtObject {
    id: ink
    required property var host
    readonly property bool animate: ink.host.animate

    // ── cover ──
    property string coverMode: "sharp"         // sharp: settle into the real cover | ink: stay grains | theme: the theme's own ink
    readonly property bool themed: ink.coverMode === "theme"
    property url shownArt: ""
    property bool hasCover: false
    property int artRev: 0
    property bool artReady: true                // the next cover is loaded (or there is none)
    property url nextArt: ""
    onNextArtChanged: if (ink.pourTarget === 0) ink.swapArt()
    onArtReadyChanged: if (ink.artReady && ink.pourTarget === 0) ink.swapArt()
    function swapArt() {
        if (!ink.artReady || ink.shownArt === ink.nextArt) return
        ink.shownArt = ink.nextArt; ink.hasCover = String(ink.nextArt) !== ""
        ink.artRev++; ink.calm = 0; ink.settle = 0; ink.beat(0.8)
    }

    // ── shape ──
    property string rest: "cover"               // cover | paused | empty | fault | loading
    property string held: ""                    // the shape a sign brings: pool | wall ("" = rest's own)
    property string sign: ""
    property int signRev: 0
    property color signColor: Theme.text
    property bool signOn: false
    onSignChanged: ink.signRev++
    // a sign that stays up (paused) follows the theme from dark to light
    property Connections themeWatch: Connections { target: Theme; function onTextChanged() { if (ink.held === "" && ink.signOn) ink.signColor = ink.rest === "fault" ? Theme.warning : Theme.text } }
    // asked for afresh where a change has just come in: a binding may not have caught up inside a change handler
    function formNow() { return ink.held || ({ cover: "cover", paused: "pool", empty: "pool", fault: "pool", loading: "swirl" })[ink.rest] || "cover" }
    readonly property string form: ink.formNow()
    property real wCover: 1; property real _vC: 0
    property real wPool: 0; property real _vP: 0
    property real wWall: 0; property real _vW: 0
    property real wSwirl: 0; property real _vS: 0
    property real signK: 0; property real _vG: 0
    property real level: 0.34; property real _vL: 0
    property real levelTo: 0.34
    property real wave: 0
    property real pour: 0
    property int pourTarget: 0
    property real pourWait: 0
    property real side: 1
    property real drain: 0
    property real settle: 0
    property real calm: 0
    // ── life ──
    property real time: 0
    property real spin: 0
    property real sway: 0
    property real front: 9
    property real kick: 0
    property real kickAmp: 0
    property real ptrK: 0
    property bool ptrIn: false
    property vector2d ptr: Qt.vector2d(9, 9)
    property vector2d ptrV: Qt.vector2d(0, 0)
    property real bassAvg: 0

    onCoverModeChanged: if (!ink.animate) ink.snap()
    onRestChanged: if (!ink.held) ink.toRest()
    function toRest() {
        ink.held = ""
        ink.calm = 0
        const s = ({ paused: "#play", fault: "#fault" })[ink.rest] || ""
        if (s) { ink.sign = s; ink.signColor = ink.rest === "fault" ? Theme.warning : Theme.text }
        ink.signOn = s !== ""
        if (ink.formNow() === "pool") { ink.levelTo = ({ paused: 0.30, empty: 0.10, fault: 0.20 })[ink.rest]; ink.wave = 1 }
        if (!ink.animate) ink.snap()
    }
    // a sign for `ms` (0: until release()). shape: "wall" clears the well for it, "pool" floats it over ink `lv` high
    function show(name, shape, ms, color, lv) {
        ink.held = shape; ink.sign = name; ink.signColor = color || Theme.text; ink.signOn = true
        ink.calm = 0
        if (shape === "pool") { ink.levelTo = lv; ink.wave = Math.max(ink.wave, 0.6) }
        back.stop()
        if (ms > 0) { back.interval = ms; back.restart() }
        if (!ink.animate) ink.snap()
    }
    function release(ms) { if (ms > 0) { back.interval = ms; back.restart() } else { back.stop(); ink.toRest() } }
    property Timer back: Timer { onTriggered: ink.toRest() }

    function pourTo(dir) {
        if (!ink.animate) { ink.swapArt(); return }
        ink.side = dir < 0 ? -1 : 1
        ink.pourTarget = 1; ink.pourWait = 0; ink.calm = 0
        if (ink.held) ink.release(0)
    }
    function beat(a) { if (!ink.animate) return; ink.front = 0; ink.kickAmp = 0.075 * a }

    // the sound: a jump in the bass starts a ripple
    function hear(b) {
        if (b > ink.bassAvg * 1.22 + 0.06 && ink.front > 0.55) ink.beat(Math.min(1, 0.35 + b * 0.75))
        ink.bassAvg += (b - ink.bassAvg) * 0.12
    }

    readonly property bool pinned: ink.wCover > 0.998 && ink.signK < 0.002 && ink.pour === 0 && ink.drain === 0
    readonly property bool mayset: ink.coverMode === "sharp" && ink.pinned && ink.form === "cover" && ink.pourTarget === 0
    property bool busy: false

    function snap() {
        const f = ink.formNow()
        ink.wCover = f === "cover" ? 1 : 0; ink.wPool = f === "pool" ? 1 : 0; ink.wWall = f === "wall" ? 1 : 0; ink.wSwirl = f === "swirl" ? 1 : 0
        ink._vC = ink._vP = ink._vW = ink._vS = ink._vG = ink._vL = 0
        ink.signK = ink.signOn ? 1 : 0; ink.level = ink.levelTo; ink.wave = 0; ink.kick = 0; ink.front = 9; ink.ptrK = 0
        if (ink.pourTarget || ink.pour > 0) { ink.pour = 0; ink.pourTarget = 0; ink.swapArt() }
        ink.settle = ink.coverMode === "sharp" && f === "cover" && ink.signK === 0 && ink.drain === 0 ? 1 : 0
        ink.busy = false
    }
    function step(dt) {
        let moving = false
        const run = (x, v, to, w) => {
            const n = Spring.step(x, v, to, w * w, 2 * w, dt)
            if (Math.abs(n.x - to) < 0.0008 && Math.abs(n.v) < 0.006) return [to, 0]
            moving = true
            return [n.x, n.v]
        }
        const f = ink.form, w = ink.held ? 15 : f === "swirl" ? 8 : 10
        let r = run(ink.wCover, ink._vC, f === "cover" ? 1 : 0, w); ink.wCover = Math.max(0, r[0]); ink._vC = r[1]
        r = run(ink.wPool, ink._vP, f === "pool" ? 1 : 0, w); ink.wPool = Math.max(0, r[0]); ink._vP = r[1]
        r = run(ink.wWall, ink._vW, f === "wall" ? 1 : 0, w); ink.wWall = Math.max(0, r[0]); ink._vW = r[1]
        r = run(ink.wSwirl, ink._vS, f === "swirl" ? 1 : 0, w); ink.wSwirl = Math.max(0, r[0]); ink._vS = r[1]
        r = run(ink.signK, ink._vG, ink.signOn ? 1 : 0, 14); ink.signK = Math.max(0, r[0]); ink._vG = r[1]
        r = run(ink.level, ink._vL, ink.levelTo, 14); ink.level = r[0]; ink._vL = r[1]
        ink.time = (ink.time + dt) % 3600
        ink.sway = I.approach(ink.sway, ink.rest === "cover" ? 1 : 0, 4, dt)
        if (ink.rest !== "cover" && ink.sway < 0.004) ink.sway = 0; else if (ink.rest !== "cover") moving = true
        if (ink.wave > 0) { ink.wave *= Math.exp(-dt * 1.6); if (ink.wave < 0.02) ink.wave = 0; else moving = true }
        if (ink.wSwirl > 0.001) { ink.spin = (ink.spin + dt * 1.5) % (Math.PI * 2); moving = true }
        // the pour: out in half a second, wait for the next cover, in a little slower
        if (ink.pourTarget === 1) {
            moving = true
            ink.pour = Math.min(1, ink.pour + dt / 0.52)
            if (ink.pour === 1) {
                ink.pourWait += dt
                if (ink.artReady || ink.pourWait > 1.2) {
                    ink.pourTarget = 0
                    if (ink.artReady) ink.swapArt()
                    else { ink.shownArt = ""; ink.hasCover = false; ink.artRev++ }
                    ink.beat(0.7)
                }
            }
        } else if (ink.pour > 0) { ink.pour = Math.max(0, ink.pour - dt / 0.78); moving = true }
        // the beat
        if (ink.front < 1.6) { ink.front += dt * 2.1; ink.kick = ink.kickAmp * Math.exp(-ink.front * 0.8); moving = true; if (ink.front >= 1.6) ink.kick = 0 }
        // the pointer
        const pk = ink.ptrIn && ink.rest === "cover" ? 1 : 0
        if (ink.ptrK !== pk) {
            ink.ptrK = I.approach(ink.ptrK, pk, 7, dt)
            if (Math.abs(ink.ptrK - pk) < 0.004) ink.ptrK = pk
            moving = true
        }
        if (Math.abs(ink.ptrV.x) + Math.abs(ink.ptrV.y) > 0.01) { ink.ptrV = Qt.vector2d(ink.ptrV.x * 0.86, ink.ptrV.y * 0.86); moving = true }
        // the sharp cover comes up once the ink has lain still for a moment
        const to = ink.mayset && (ink.calm += dt) > 0.35 ? 1 : 0
        if (ink.settle !== to) {
            ink.settle = I.clamp(ink.settle + (to ? dt / 0.7 : -dt / 0.16), 0, 1)
            moving = true
        } else if (ink.mayset && to === 0) moving = true
        ink.busy = moving
    }
}
