pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "skins/SkinLook.js" as SkinLook

// SkinsService — skins: how the whole desktop looks, saved under a name (tools/skins.py keeps them, skins/SkinLook.js knows
// what is in one). wear() puts one on in one go: the settings of all five domains, then the wallpaper with its colours, and
// says settled() once nothing changes any more; modules/skins covers the screen until then. What was on before is always
// kept first, so going back works after every change, also one you never saved.
Singleton {
    id: root
    property var skins: []                   // newest first: { id, name, saved, picture, covered, gone, ink, wall, bars }
    property var before: null                // the same, what you had before the last change; was: the skin that was on
    property string worn: ""                 // the id that was put on or saved last
    property bool loaded: false
    property string error: ""                // the last thing that went wrong, for people
    property string phase: ""                // "" | storing | applying | settling
    readonly property bool busy: phase !== ""
    readonly property var wornSkin: root.skins.find(s => s.id === root.worn) || null
    property int watchers: 0                 // the view is open: `now` follows the settings
    readonly property var now: root.watchers > 0 ? root.ofNow() : null
    readonly property bool changed: Boolean(root.now && root.wornSkin && !root.alike(root.now, root.wornSkin))
    signal settled(bool ok)

    readonly property string script: Quickshell.shellDir + "/tools/skins.py"
    readonly property string runDir: Quickshell.env("XDG_RUNTIME_DIR") || ""

    function _domains() { return { theme: ShellState.theme, geometry: ShellState.geometry, layout: ShellState.layout, hud: ShellState.hud, hypr: ShellState.hypr } }
    function _defaults() { return { theme: ShellState.defaultTheme, geometry: ShellState.defaultGeometry, layout: ShellState.defaultLayout, hud: ShellState.defaultHud, hypr: ShellState.defaultHypr } }
    function ofNow() { return SkinLook.of(root._domains(), WallpaperService.current) }
    function alike(a, b, part) { return Boolean(a && b) && SkinLook.same(a, b, root._defaults(), part) }
    function describe(skin) { return SkinLook.describe(skin) }
    function panels(skin, screen) { return SkinLook.panels(skin, screen.name, screen.width, screen.height) }
    function suggest() { return SkinLook.suggest(WallpaperService.current, root.skins.map(s => s.name)) }
    function find(what) {
        const w = String(what || "").trim().toLowerCase()
        return root.skins.find(s => s.id === w) || root.skins.find(s => s.name.toLowerCase() === w) || null
    }
    // the shell's colours right now, so the view can wear a skin's while you look at it
    function ink() {
        const out = {}
        for (const k of ["base", "surface", "elevated", "text", "muted", "signal"]) out[k] = String(Theme[k])
        return out
    }

    // ── the tool, one call at a time ──
    property var _jobs: []
    function _ask(args, input, then) { root._jobs = root._jobs.concat([{ args: args, input: input || "", then: then || null }]); root._pump() }
    function _pump() {
        if (tool.job || !root._jobs.length) return
        const job = root._jobs[0]
        root._jobs = root._jobs.slice(1)
        tool.job = job
        tool.answer = ""
        tool.stdinEnabled = true
        tool.command = ["python3", "-I", root.script].concat(job.args)
        tool.running = true
        guard.restart()
    }
    function _done() {
        const job = tool.job
        if (!job) return
        guard.stop()
        let r = null
        try { r = JSON.parse(tool.answer) } catch (e) { r = null }
        if (!r) r = { ok: false, error: qsTr("the skins could not be read (tools/skins.py)") }
        root.error = r.ok ? "" : String(r.error || "")
        if (r.ok && Array.isArray(r.skins)) { root.skins = r.skins; root.before = r.before || null; root.worn = String(r.worn || ""); root.loaded = true }
        tool.job = null
        if (job.then) job.then(r)
        Qt.callLater(root._pump)
    }
    Process {
        id: tool
        property var job: null
        property string answer: ""
        stdout: StdioCollector { onStreamFinished: tool.answer = text }
        onStarted: { if (job && job.input) write(job.input); stdinEnabled = false }
        onExited: Qt.callLater(root._done)
    }
    // a program that never started, or hangs
    Timer { id: guard; interval: 12000; onTriggered: { tool.running = false; root._done() } }

    function refresh(then) { root._ask(["list"], "", then) }
    function look(output, file, then) { root._ask(["look", output, file], "", then) }
    function _doc(covered) { return JSON.stringify(Object.assign(root.ofNow(), { ink: root.ink(), covered: covered === true })) }
    function save(name, picture, covered, then) { root._ask(["save", String(name || "").trim() || root.suggest()].concat(picture ? [picture] : []), root._doc(covered), then) }
    function update(id, picture, covered, then) { root._ask(["update", id].concat(picture ? [picture] : []), root._doc(covered), then) }
    function setPicture(id, picture) { root._ask(["picture", id, picture]) }
    function rename(id, name) { if (String(name || "").trim()) root._ask(["rename", id, String(name).trim()]) }
    function remove(id, then) { root._ask(["remove", id], "", then) }
    function undoRemove(then) { root._ask(["undo"], "", then) }

    // ── putting one on ──
    property var _wearing: null              // { skin, parts, id }
    property int _tries: 0
    property string _wallJob: ""
    property int _seq: 0
    function wear(skin, parts, picture, covered) {
        if (root.busy || !skin) return
        root.phase = "storing"
        root._wearing = { skin: skin, parts: parts || { wall: true, bars: true } }
        root._tries = 0
        root._ask(["before"].concat(picture ? [picture] : [], ["--worn", root.worn || "-"]), root._doc(covered), r => {
            if (!r.ok) return root._finish(false)          // without a way back nothing is changed
            root.phase = "applying"
            root._apply()
        })
    }
    function _apply() {
        const w = root._wearing, was = root._domains(), next = SkinLook.wear(was, w.skin, w.parts)
        const hyprWas = JSON.stringify([was.hypr, was.geometry.hyprPersist])
        const err = ShellState.restoreDomains(next, ShellState.editGeneration, true)
        if (err && /pending/.test(err) && root._tries++ < 40) { retry.restart(); return }
        if (err) { root.error = err.replace(/^ERR: /, ""); console.warn("chameleon: skin not put on:", err); return root._finish(false) }
        if (hyprWas !== JSON.stringify([ShellState.hypr, ShellState.geometry.hyprPersist])) Hypr.refreshRuntime()
        root.phase = "settling"
        const path = w.parts.wall ? String((w.skin.wall || {}).path || "") : ""
        root._wallJob = ""
        if (path && w.skin.gone) root.error = qsTr("its wallpaper is not there any more: %1").arg(path.split("/").pop())
        else if (path && path !== WallpaperService.current) { root._wallJob = "skin-" + (++root._seq); WallpaperService.wear(path, root._wallJob) }
        const whole = w.parts.wall && w.parts.bars && !w.skin.gone
        const id = !whole ? root.worn : w.skin.id === "before" ? w.skin.was || "" : w.skin.id
        if (id !== root.worn) root._ask(["worn", id || "-"])
        quiet.restart(); failsafe.restart()
    }
    Timer { id: retry; interval: 100; onTriggered: root._apply() }
    Timer { id: quiet; interval: 650; onTriggered: if (root.phase === "settling" && !root._wallJob) root._finish(true) }
    Timer { id: failsafe; interval: 9000; onTriggered: if (root.phase === "settling") root._finish(true) }
    Connections {
        target: WallpaperService
        enabled: root.phase === "settling"
        function onStudioApplyFinished(path, scheme, output, requestId, wallpaperOk, matugenResult) {
            if (requestId !== root._wallJob) return
            root._wallJob = ""
            if (!wallpaperOk) root.error = qsTr("the wallpaper could not be changed: %1").arg(String(path).split("/").pop())
            quiet.restart()
        }
    }
    Connections {
        target: Theme
        enabled: root.phase === "settling"
        function onMatugenDataChanged() { quiet.restart() }
    }
    function _finish(ok) {
        quiet.stop(); failsafe.stop()
        root._wearing = null; root._wallJob = ""; root.phase = ""
        root.settled(ok)
    }
}
