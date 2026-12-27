pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "theme/WindowLook.js" as Look
import "frame/AppSuit.js" as Suit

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
    readonly property bool suits: cfg.suit !== false                                    // the widgets change with the app
    readonly property var apps: Suit.clean(cfg.apps)                                     // what was chosen for one app (AppSuit)
    function roomFor(cls) { return Suit.choice(cls, apps).room }
    // where the widgets are while a window of this class fills the display: over | beside | none
    function seatFor(cls) { const own = roomFor(cls); return own !== "auto" ? own : ["beside", "none"].includes(cfg.seat) ? cfg.seat : "over" }
    function choose(cls, part, value) { ShellState.set("hud", "frameWidgets.apps", Suit.chosen(cls, apps, part, value)) }
    property var shown: ({})                      // output → { address, title, x, y, w, h (global px), over }
    readonly property bool tuning: Ui.settingsOpen && !/^(desktop|widgets)/.test(Ui.settingsTab)       // whoever picks a colour or a look sees, and saves, their own
    property var looks: ({})                      // address → what was read off that window
    property var failed: ({})                     // address → it could not be read
    readonly property string lead: { const f = Hyprland.focusedMonitor?.name ?? ""; return shown[f] && !tuning && !SystemActivityService.locked ? f : "" }   // the shell has one set of colours: the display in use decides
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

    property var covers: ({})                     // output → [[x, y, w, h]], global px: our own widgets over that window (FrameOver)
    function cover(output, rects) { if (JSON.stringify(covers[output] ?? []) !== JSON.stringify(rects)) covers = Object.assign({}, covers, { [output]: rects }) }
    function refresh() { if (wish !== "") _later(1) }

    // a strip came, went or changed: the windows are told anew once they have moved
    function moved() { tell.restart() }
    Timer { id: tell; interval: 400; onTriggered: Hypr.refreshWindows() }

    // ── reading ──
    // when the window moved or is another one, a second time for a page that was still loading, and after a change of title: at
    // once when the last read is a while ago, else ever seldomer while nothing comes of it (a terminal can turn its title all day)
    readonly property string wish: lead !== "" ? JSON.stringify(shown[lead]) : ""
    property string _spot: ""
    property int _gap: 1000
    property real _last: 0
    onWishChanged: {
        const w = wish !== "" ? shown[lead] : null, spot = w ? [w.address, w.x, w.y, w.w, w.h, w.over].join() : ""
        if (spot === _spot) { if (w && !w.over) _later(2000); return }
        _spot = spot; _gap = 1000
        again.stop(); settle.stop()
        if (w) { settle.interval = w.over ? 1 : 420; settle.restart() }
    }
    function _later(ms) { if (settle.running || again.running) return; again.interval = Math.max(ms, _gap - (Date.now() - _last)); again.start() }
    Timer { id: settle; onTriggered: { root._take(); if (root.lead !== "" && !root.shown[root.lead].over) root._later(1500) } }
    Timer { id: again; onTriggered: root._take() }
    // new desktop colours: programs that follow them (a terminal) change a moment later
    Connections { target: Theme; function on_BaseChanged() { if (root.wish !== "") root._later(2500) } function on_SignalChanged() { if (root.wish !== "") root._later(2500) } }
    function _take() {
        const w = lead !== "" ? shown[lead] : null
        if (!w || take.running) { if (w) settle.restart(); return }
        const mine = covers[lead] ?? []
        take.address = w.address; _last = Date.now()
        take.command = [Quickshell.shellDir + "/tools/window-look.py", Math.round(w.x) + "," + Math.round(w.y) + " " + Math.round(w.w) + "x" + Math.round(w.h)].concat(mine.map(r => r[0] + "," + r[1] + " " + r[2] + "x" + r[3]))
        take.running = true
    }
    Process {
        id: take
        property string address: ""
        property string answer: ""
        stdout: StdioCollector { onStreamFinished: take.answer = text }
        onExited: code => {
            const got = code === 0 ? Look.parse(answer) : null
            answer = ""
            if (!got) {
                const f = {}
                for (const k of Object.keys(root.failed).slice(-39)) if (k !== address) f[k] = true
                f[address] = true
                root.failed = f
                return
            }
            if (JSON.stringify(root.looks[address]) === JSON.stringify(got)) { root._gap = Math.min(15000, root._gap * 2); return }
            root._gap = 1000
            const next = {}
            for (const k of Object.keys(root.looks).slice(-39)) if (k !== address) next[k] = root.looks[k]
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
