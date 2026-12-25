pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import "games/GameRules.js" as Rules

// GameService — what is a game, and whether one fills a screen right now. ContextProfile pauses the wallpaper and the
// effects while `paused`; other parts of the shell read `installed`, `mine` and isGame(). No polling: Hyprland's events only.
Singleton {
    id: root
    readonly property var cfg: (ShellState.layout || {}).games || ({})
    readonly property bool live: !!Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE")   // no Hyprland, nothing to ask
    readonly property bool pauses: cfg.pause !== false
    readonly property var mine: Rules.clean(cfg.apps)              // window classes the person added

    // installed games, without the launchers: [{ id, name, entry }], by name
    readonly property var installed: Object.values(AppCatalog.entries)
        .filter(e => !e.noDisplay && !Rules.isLauncher(e.id) && (Rules.hasCategory(e) || root.mine.includes(Rules.key(e.startupClass || e.id))))
        .map(e => ({ id: e.id, name: e.name || e.id, entry: e })).sort((a, b) => a.name.localeCompare(b.name))

    function isGame(cls) { return Rules.isGame(cls, root.mine, cls ? AppCatalog.entryForClass(cls) : null) }
    function add(cls) { const k = Rules.key(cls); if (k && !mine.includes(k)) write(mine.concat([k])) }
    function remove(cls) { write(mine.filter(k => k !== Rules.key(cls))) }
    function write(list) { const err = ShellState.set("layout", "games.apps", list); if (err) console.warn("chameleon:", err) }

    // the game that fills a screen on a workspace you can see, or null: { class, title }
    readonly property var full: {
        for (const m of live ? Hyprland.monitors.values : []) {
            const ws = m.activeWorkspace
            if (!ws || !ws.hasFullscreen) continue
            for (const t of ws.toplevels.values) {
                const w = t.lastIpcObject
                if (w && Rules.isFullGame(w, root.mine, w.class ? AppCatalog.entryForClass(w.class) : null)) return { class: String(w.class || ""), title: String(w.title || "") }
            }
        }
        return null
    }
    readonly property bool playing: full !== null

    // a quick look at another workspace neither stops nor starts anything
    property bool paused: false
    readonly property bool wantPause: pauses && playing
    onWantPauseChanged: settle.restart()
    Timer { id: settle; interval: root.wantPause ? 600 : 1200; onTriggered: root.paused = root.wantPause }

    // Quickshell learns a window's full screen state only when asked
    Timer { id: ask; interval: 80; onTriggered: Hyprland.refreshToplevels() }
    Connections {
        target: root.live ? Hyprland : null
        function onRawEvent(e) { if (e.name === "fullscreen" || (e.name === "openwindow" && Hyprland.focusedWorkspace?.hasFullscreen)) ask.restart() }
    }
    Component.onCompleted: if (live) ask.start()
}
