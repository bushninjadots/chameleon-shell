pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "theme/WindowLook.js" as Look

// WindowMatch — the screen frame, the bar and the widgets in the frame take the look of a window that has a display to itself.
// FramePanels says which window that is (show); its colours are read once it stands still, again when its title changes, and
// kept while the shell runs. Theme.look shows them. When the window's rim is one colour the frame goes on where the window
// ends (joined): ScreenBezelLayer fills the gap with it and Hyprland leaves out that window's border, shadow and rounding.
// Nothing runs while no window is shown.
Singleton {
    id: root
    readonly property var cfg: ShellState.hud?.frameWidgets || ({})
    readonly property bool on: cfg.match !== false && !ShellState.safeMode
    readonly property bool overFull: cfg.overFull !== false && !ShellState.safeMode      // widgets come out over full screen
    property var shown: ({})                      // output → { address, title, x, y, w, h (global px), over }
    readonly property bool tuning: Ui.settingsOpen && /^(home|look|theme|style|pen)/.test(Ui.settingsTab)       // whoever picks colours or a look has to see their own
    property var looks: ({})                      // address → what was read off that window
    property var failed: ({})                     // address → it could not be read
    readonly property string lead: { const f = Hyprland.focusedMonitor?.name ?? ""; return shown[f] && !tuning ? f : "" }   // the shell has one set of colours: the display in use decides
    readonly property var read: lead !== "" ? looks[shown[lead].address] ?? null : null

    function show(output, win) {
        const was = shown[output] ?? null
        if (JSON.stringify(was) === JSON.stringify(win ?? null)) return
        const next = Object.assign({}, shown)
        if (win) next[output] = win; else delete next[output]
        shown = next
    }
    function hide(output) { if (shown[output]?.over) show(output, null) }      // FrameOver's: the desktop's own stays
    function ready(output) { const w = shown[output]; return !!w && (!!looks[w.address] || failed[w.address] === true) }
    function joined(output) { return output !== "" && output === lead && !!read && !read.busy && !shown[lead].over && Theme.look !== null }

    // a strip came, went or changed: the windows are told anew once they have moved
    function moved() { tell.restart() }
    Timer { id: tell; interval: 400; onTriggered: Hypr.refreshWindows() }

    // ── reading ──
    readonly property string wish: lead !== "" ? JSON.stringify(shown[lead]) : ""
    onWishChanged: { again.stop(); if (wish === "") settle.stop(); else { settle.interval = shown[lead].over ? 1 : 420; settle.restart() } }
    Timer { id: settle; onTriggered: { root._take(); if (root.lead !== "" && !root.shown[root.lead].over) again.restart() } }
    Timer { id: again; interval: 1500; onTriggered: root._take() }      // a page that was still loading
    function _take() {
        const w = lead !== "" ? shown[lead] : null
        if (!w || take.running) { if (w) settle.restart(); return }
        take.address = w.address
        take.command = [Quickshell.shellDir + "/tools/window-look.py", Math.round(w.x) + "," + Math.round(w.y) + " " + Math.round(w.w) + "x" + Math.round(w.h)]
        take.running = true
    }
    Process {
        id: take
        property string address: ""
        property string answer: ""
        stdout: StdioCollector { onStreamFinished: take.answer = text }
        onExited: code => {
            const got = code === 0 ? Look.parse(answer) : null, keep = Object.keys(root.looks).slice(-40)
            answer = ""
            if (!got) { root.failed = { [address]: true }; return }
            if (JSON.stringify(root.looks[address]) === JSON.stringify(got)) return
            const next = {}
            for (const k of keep) if (k !== address) next[k] = root.looks[k]
            next[address] = got
            root.looks = next
        }
    }

    // ── showing ── between two workspaces there is a moment without a window: the colours wait it out
    readonly property var palette: read ? Look.palette(read, { nominal: Theme._nominal, warning: Theme._warning }) : null
    onPaletteChanged: { if (palette) { leave.stop(); _wear() } else leave.restart() }
    Timer { id: leave; interval: 160; onTriggered: root._wear() }
    function _wear() { Theme.look = palette ? { light: palette.light, alpha: palette.alpha, colours: palette.colours.map(Theme.q) } : null }

    // ── the window's own edge ──
    readonly property string bare: Theme.look !== null && joined(lead) ? shown[lead].address : ""
    property string _bared: ""
    onBareChanged: _strip(bare)
    function _strip(address) {
        if (address === _bared) return
        const lines = []
        const set = (who, border, round, shadow) => { for (const [prop, value] of [["border_size", border], ["rounding", round], ["no_shadow", shadow]])
            lines.push("hl.dispatch(hl.dsp.window.set_prop({ window = \"address:" + who + "\", prop = \"" + prop + "\", value = \"" + value + "\" }))") }
        const known = a => /^0x[0-9a-f]+$/i.test(a)
        if (known(_bared)) set(_bared, "unset", "unset", "unset")
        if (known(address)) set(address, "0", "0", "1")
        _bared = address
        if (lines.length) Hypr.luaEval(lines)
    }
    Component.onDestruction: _strip("")
}
