pragma ComponentBehavior: Bound
import QtQuick
import qs.services

// SilkAudio — the music drive for the Silk wallpaper. While active and any MPRIS player is playing it holds one
// AudioService.spectrumUsers ref (so cava runs only then) and boils the 32 bins down to smoothed bass / mids / highs
// plus a beat flare. Fast attack, slow release, so the silk breathes with the music instead of jittering; when the
// music stops everything eases back to zero in about a second. The host calls step(dt) once per frame.
QtObject {
    id: root

    property bool active: false             // host: wallpaper live (visible, uncovered, motion allowed)
    property real strength: 1               // 0 = off … 1.5 = strong (layout.wallProceduralParams.music)
    property bool assumePlaying: false      // checks / previews only: skip the MPRIS "is anything playing" test
    readonly property bool listening: root.active && root.strength > 0 && (root.assumePlaying || root._playing)
    readonly property bool _playing: (MprisService.players || []).some(p => p && p.isPlaying)
    property bool _counted: false

    property real bass: 0
    property real mids: 0
    property real highs: 0
    property real flare: 0                  // beat flash, 1 -> 0 in ~0.4 s
    property real _bassAvg: 0
    property real _sinceBeat: 1
    readonly property bool moving: root.bass + root.mids + root.highs + root.flare > 0.004

    signal beat()

    onListeningChanged: root._sync()
    Component.onCompleted: root._sync()
    Component.onDestruction: if (root._counted) { AudioService.spectrumUsers -= 1; root._counted = false }

    function _sync() {
        if (root.listening === root._counted) return
        AudioService.spectrumUsers += root.listening ? 1 : -1
        root._counted = root.listening
    }

    function _band(s, a, b) {
        let t = 0, n = 0
        for (let i = a; i < b && i < s.length; i++) { t += s[i]; n++ }
        return n ? t / n : 0
    }

    function step(dt) {
        const s = root.listening ? (AudioService.spectrum || []) : []
        const k = root.strength
        const raw = root._band(s, 0, 4)
        const att = 1 - Math.exp(-dt * 16), rel = 1 - Math.exp(-dt * 3.5)
        const f = (cur, want) => cur + (want - cur) * (want > cur ? att : rel)
        root.bass = f(root.bass, raw * k)
        root.mids = f(root.mids, root._band(s, 4, 14) * k)
        root.highs = f(root.highs, root._band(s, 14, 32) * 1.4 * k)
        // beat: the raw bass jumps clearly above its own running level (at most ~3 per second)
        root._sinceBeat += dt
        if (root.listening && raw > root._bassAvg * 1.35 + 0.12 && root._sinceBeat > 0.3) {
            root._sinceBeat = 0
            root.flare = Math.min(1, 0.25 + 0.55 * k)
            root.beat()
        }
        root._bassAvg += (raw - root._bassAvg) * (1 - Math.exp(-dt * 2))
        root.flare = root.flare * Math.exp(-dt * 5.5)
        if (root.flare < 0.003) root.flare = 0
        if (!root.listening && root.bass + root.mids + root.highs < 0.004) { root.bass = 0; root.mids = 0; root.highs = 0 }
    }
}
