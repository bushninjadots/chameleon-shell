import QtQuick
import qs.services
import "MotionText.js" as MT

// Decoder (inspiration round 2, R1) — scrambles a label into place, left to right, when its meaning changes.
// Bind a Text's text to `shown`; set `target`. Runs a 33 ms timer only while decoding (nothing at rest);
// instant under reduced motion. `play()` replays the current target (e.g. when a chip appears).
QtObject {
    id: root
    property string target: ""
    property bool enabled: true
    property string shown: ""
    property real _t0: 0
    property bool _ready: false

    function play() {
        const dur = Theme.animMs(MT.decodeDurationMs(target))
        if (!enabled || dur <= 0) { shown = target; _tick.stop(); return }
        _t0 = Date.now()
        shown = MT.decodeFrame(target, 0, Math.random)
        _tick.restart()
    }
    onTargetChanged: if (_ready) play(); else shown = target
    onEnabledChanged: if (!enabled && _tick.running) { _tick.stop(); shown = target }
    Component.onCompleted: { shown = target; _ready = true }   // the first value appears as-is, no decode at startup
    property Connections _rmConn: Connections { target: Theme; function onReducedMotionChanged() { if (Theme.reducedMotion && root._tick.running) { root._tick.stop(); root.shown = root.target } } }

    property Timer _tick: Timer {
        interval: 33
        repeat: true
        onTriggered: {
            const dur = Theme.animMs(MT.decodeDurationMs(root.target))
            const t = Date.now() - root._t0
            if (dur <= 0 || t >= dur) { stop(); root.shown = root.target }
            else root.shown = MT.decodeFrame(root.target, (t / dur) * MT.decodeDurationMs(root.target), Math.random)
        }
    }
}
