pragma Singleton
import QtQuick
import Quickshell

// LiveBackdrop — coordinates shared per-window/per-output ScreencopyView capture for Liquid Glass.
// Same-window islands share one bounded ScreencopyView + ShaderEffectSource instead of spawning
// one full-screen capture per surface (keeping textures in the consumer's own QQuickWindow scenegraph).
Singleton {
    id: root

    readonly property int maxCaptureDim: 1280
    readonly property bool allowed: !Theme.reducedMotion && !ShellState.safeMode

    // Array of { screenName, win, owners: [item...], host: item|null, texture: ShaderEffectSource|null, ready: bool }
    property var _entries: []
    property int revision: 0
    property int activeCount: 0
    property bool unsupported: false
    property string statusText: unsupported
        ? qsTr("Live refraction unavailable on this compositor — using compositor blur.")
        : ""

    function captureSizeFor(screen) {
        const w = Math.max(1, screen ? Number(screen.width) || 1920 : 1920)
        const h = Math.max(1, screen ? Number(screen.height) || 1080 : 1080)
        const longest = Math.max(w, h)
        if (longest <= root.maxCaptureDim) return Qt.size(w, h)
        const s = root.maxCaptureDim / longest
        return Qt.size(Math.max(1, Math.round(w * s)), Math.max(1, Math.round(h * s)))
    }

    function _find(screenName, win) {
        for (let i = 0; i < _entries.length; i++) {
            const e = _entries[i]
            if (e.screenName === screenName && e.win === win) return i
        }
        return -1
    }

    function _syncCounts() {
        let total = 0
        let anyReady = false
        for (let i = 0; i < _entries.length; i++) {
            total += _entries[i].owners.length
            if (_entries[i].ready) anyReady = true
        }
        activeCount = total
        if (total === 0 || !allowed) {
            fallbackTimer.stop()
            if (unsupported && total === 0) unsupported = false
        } else if (anyReady) {
            fallbackTimer.stop()
            unsupported = false
        } else if (!fallbackTimer.running && !unsupported) {
            fallbackTimer.restart()
        }
        revision++
    }

    function acquire(screenName, win, owner) {
        if (!screenName || !owner) return
        const idx = _find(screenName, win)
        const next = _entries.slice()
        if (idx < 0) {
            next.push({ screenName: screenName, win: win, owners: [owner], host: owner, texture: null, ready: false })
        } else {
            const e = next[idx]
            if (e.owners.indexOf(owner) < 0) e.owners = e.owners.concat([owner])
            if (!e.host) e.host = owner
        }
        _entries = next
        _syncCounts()
    }

    function release(screenName, win, owner) {
        const idx = _find(screenName, win)
        if (idx < 0) return
        const next = _entries.slice()
        const e = next[idx]
        e.owners = e.owners.filter(o => o !== owner)
        if (e.owners.length === 0) {
            next.splice(idx, 1)
        } else if (e.host === owner) {
            e.host = e.owners[0]
            e.texture = null
            e.ready = false
        }
        _entries = next
        _syncCounts()
    }

    function isHost(screenName, win, owner) {
        void revision
        const idx = _find(screenName, win)
        return idx >= 0 && _entries[idx].host === owner
    }

    function reportTexture(screenName, win, owner, tex, ready) {
        const idx = _find(screenName, win)
        if (idx < 0 || _entries[idx].host !== owner) return
        const e = _entries[idx]
        if (e.texture === tex && e.ready === ready) return
        e.texture = tex
        e.ready = Boolean(ready)
        _syncCounts()
    }

    function textureFor(screenName, win) {
        void revision
        if (!allowed) return null
        const idx = _find(screenName, win)
        if (idx < 0) return null
        const e = _entries[idx]
        return e.ready ? e.texture : null
    }

    Timer {
        id: fallbackTimer
        interval: 2500
        repeat: false
        onTriggered: {
            if (!root.allowed || root.activeCount === 0) return
            let anyReady = false
            for (let i = 0; i < root._entries.length; i++) {
                if (root._entries[i].ready) { anyReady = true; break }
            }
            if (!anyReady) root.unsupported = true
        }
    }
}
