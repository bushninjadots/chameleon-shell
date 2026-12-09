import QtQuick
import "EditJournal.js" as EJ

// EditSession — records every change to the five state domains while a SYS.CFG session is open (whoever writes:
// cards, the bar editor, presets, the 10 s auto-revert), except writes the host marks external (IPC set/unset).
// revert() undoes the session's own values that nothing changed since. Owned by ShellState (host).
QtObject {
    id: session
    required property var host
    readonly property var domains: ["theme", "geometry", "layout", "hud", "hypr"]
    property bool active: false
    property bool external: false
    property bool _quiet: false
    property var journal: []
    property var _shadow: ({})
    readonly property int count: EJ.size(journal)

    function _snap() { const s = {}; for (const d of domains) s[d] = host.clone(host[d]); _shadow = s }
    function begin() { journal = []; _snap(); active = true }
    function end() { active = false; journal = []; _shadow = ({}) }
    function track(d) {
        if (!active) return
        const now = host.clone(host[d])
        if (!external && !_quiet) journal = EJ.record(journal, d, _shadow[d], now)
        const s = Object.assign({}, _shadow); s[d] = now; _shadow = s
    }
    // returns the files it changed
    function revert() {
        if (!active || !journal.length) return []
        const live = {}
        for (const d of domains) live[d] = host.clone(host[d])
        const files = EJ.revert(journal, live)
        _quiet = true
        for (const f of files) { host[f] = live[f]; host.scheduleSave(f) }
        _quiet = false
        journal = []
        _snap()
        return files
    }

    property Connections _watch: Connections {
        target: session.host
        function onThemeChanged() { session.track("theme") }
        function onGeometryChanged() { session.track("geometry") }
        function onLayoutChanged() { session.track("layout") }
        function onHudChanged() { session.track("hud") }
        function onHyprChanged() { session.track("hypr") }
    }
}
