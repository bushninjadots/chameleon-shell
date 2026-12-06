import QtQuick
import qs.services
import "Flip.js" as CM

// FlipDecoder — the letter-flip text engine (from the Neon Noir rail): set `target`, bind a Text to `shown`; a new value
// resolves left to right through block glyphs over L * 22 + 160 ms. 33 ms timer only while decoding; instant without
// motion. FlipText wraps it for the common case.
QtObject {
    id: dec
    property string target: ""
    property bool motion: true
    property bool autoPlay: true               // false: a new target lands as-is unless play() is called
    property string shown: ""
    property real _t0: 0
    property bool _ready: false

    function play() {
        const dur = Theme.animMs(CM.decodeMs(dec.target))
        if (!dec.motion || dur <= 0) { dec._tick.stop(); dec.shown = dec.target; return }
        dec._t0 = Date.now()
        dec.shown = CM.decodeFrame(dec.target, 0, Math.random)
        dec._tick.restart()
    }
    onTargetChanged: if (_ready && autoPlay) play(); else if (!_tick.running) shown = target
    onMotionChanged: if (!motion && _tick.running) { _tick.stop(); shown = target }
    Component.onCompleted: { shown = target; _ready = true }
    property Connections _rmConn: Connections {
        target: Theme
        function onReducedMotionChanged() { if (Theme.reducedMotion && dec._tick.running) { dec._tick.stop(); dec.shown = dec.target } }
    }

    property Timer _tick: Timer {
        interval: 33
        repeat: true
        onTriggered: {
            const raw = CM.decodeMs(dec.target)
            const dur = Theme.animMs(raw)
            const t = Date.now() - dec._t0
            if (dur <= 0 || t >= dur) { stop(); dec.shown = dec.target }
            else dec.shown = CM.decodeFrame(dec.target, (t / dur) * raw, Math.random)
        }
    }
}
