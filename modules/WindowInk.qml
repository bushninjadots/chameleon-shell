pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import qs.components
import qs.modules.inkfx
import "inkfx/InkFx.js" as FX

// WindowInk — Inkform on app windows: when a window opens, the search's ink orb blooms in its top and ink grains
// assemble its outline; when it closes, the outline flies back into the orb. The short version of the dropdown's
// effect (modules/inkfx, shared with DropInk): ~450ms in, ~350ms out, on top of Hyprland's own window animation.
// The orb takes the app's icon as its shape, small, just above the window or tucked inside its top (inkfx/IconSampler, cached
// per class; the plain orb until an icon is
// sampled or when the app has none), in theme colours or, with theme.windowInkOriginal, the icon's own.
// Settings → Motion → "Ink on window open / close" (theme.windowInk). Off under reduced motion.
// Skipped: fullscreen windows, anything on a workspace with a fullscreen window, small floating windows (dialogs,
// pop-ups), windows with no class, and windows not on the monitor's visible workspace.
// One click-through layer per screen stays mapped while the setting is on: a layer that maps and unmaps per effect
// makes Hyprland refocus, which with focus-follows-mouse would take focus from the window that just opened.
Scope {
    id: root
    readonly property bool enabled: (ShellState.theme || {}).windowInk !== false && !Theme.reducedMotion
    readonly property bool originalColors: (ShellState.theme || {}).windowInkOriginal === true
    readonly property int openMs: 450
    readonly property int closeMs: 350

    // address → { x, y, w, h, mon, ws, wsName, floating, fullscreen, cls } from Hyprland's clients (kept for closes:
    // when closewindow arrives, the window is already gone from the list)
    property var known: ({})
    property var pendingOpen: ({})          // addresses from openwindow, played once the feed has their geometry
    signal play(var e, int mon)
    signal wantIcon(string cls)             // sample this class's icon ahead of its first effect

    function norm(a) { a = String(a || ""); return a.indexOf("0x") === 0 ? a : "0x" + a }
    function eligible(c, clients) {
        if (!c || !c.class || c.hidden || c.mapped === false) return false
        if ((c.fullscreen || 0) > 0) return false
        if (c.floating && (c.size[0] < 480 || c.size[1] < 320)) return false
        if (c.size[0] < 160 || c.size[1] < 100) return false
        for (const o of clients) if ((o.fullscreen || 0) > 0 && o.workspace && c.workspace && o.workspace.id === c.workspace.id) return false
        // on its monitor's visible workspace (or the open special workspace)
        const m = Hyprland.monitors.values.find(mm => mm.id === c.monitor)
        const sp = m && m.lastIpcObject && m.lastIpcObject.specialWorkspace ? m.lastIpcObject.specialWorkspace.name : ""
        return !!m && (c.workspace.name === sp || (m.activeWorkspace && m.activeWorkspace.id === c.workspace.id))
    }
    function launch(c, open) {
        const m = Hyprland.monitors.values.find(mm => mm.id === c.monitor); if (!m) return
        const r = Qt.rect(c.at[0] - m.x, c.at[1] - m.y, c.size[0], c.size[1])
        const pad = 180
        const e = FX.make(r, open, Theme.animMs(open ? root.openMs : root.closeMs), {
            orbR: Math.max(14, Math.min(22, r.width / 24)), orbInset: Math.min(30, r.height / 4), maxGrains: 640, dust: 140,
            dustArea: Qt.rect(r.x - pad, r.y - pad, r.width + 2 * pad, r.height + 2 * pad), born: Date.now() })
        e.cls = c.class
        root.play(e, c.monitor)
    }

    property bool _held: false
    onEnabledChanged: hold(enabled)
    Component.onCompleted: hold(enabled)
    Component.onDestruction: hold(false)
    function hold(on) {
        if (on && !_held) { Hypr.windowUsers++; _held = true; Hypr.refreshWindows() }
        else if (!on && _held) { Hypr.windowUsers = Math.max(0, Hypr.windowUsers - 1); _held = false; known = ({}); pendingOpen = ({}) }
    }

    Connections {
        target: Hypr
        enabled: root.enabled
        function onWindowsUpdated() {
            const clients = Hypr.clients || [], next = {}
            for (const c of clients) {
                next[c.address] = c
                if (c.class) root.wantIcon(c.class)
                if (root.pendingOpen[c.address]) {
                    delete root.pendingOpen[c.address]
                    if (root.eligible(c, clients)) root.launch(c, true)
                }
            }
            // forget opens the feed never showed (a window gone again within ~2s)
            const now = Date.now()
            for (const a in root.pendingOpen) if (now - root.pendingOpen[a] > 2000) delete root.pendingOpen[a]
            root.known = next
        }
    }
    Connections {
        target: Hyprland
        enabled: root.enabled
        function onRawEvent(ev) {
            if (ev.name === "openwindow") {
                const f = String(ev.data).split(",")   // address,workspace,class,title
                root.pendingOpen[root.norm(f[0])] = Date.now()
                if (f[2]) root.wantIcon(f[2])
            } else if (ev.name === "closewindow") {
                const a = root.norm(ev.data), c = root.known[a]
                if (c && root.eligible(c, Object.values(root.known).filter(o => o.address !== a))) root.launch(c, false)
            }
        }
    }

    Variants {
        model: root.enabled ? Quickshell.screens : []
        PanelWindow {
            id: win
            required property var modelData
            screen: modelData
            readonly property var mon: Hyprland.monitorFor(modelData)
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            mask: Region {}                                  // click-through
            WlrLayershell.namespace: "chameleon-windowink"
            WlrLayershell.layer: WlrLayer.Top                // above windows, under fullscreen ones and the overlay layer
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            property var effects: []
            // the canvas covers only the live effects (their dust areas), not the screen: a full-screen canvas
            // re-rasterised and re-uploaded ~8 MB per frame, which was most of the effect's cost
            property rect box: Qt.rect(0, 0, 0, 0)
            onEffectsChanged: {
                let x0 = 1e9, y0 = 1e9, x1 = -1e9, y1 = -1e9
                for (const e of win.effects) { const a = e.area; x0 = Math.min(x0, a.x); y0 = Math.min(y0, a.y); x1 = Math.max(x1, a.x + a.width); y1 = Math.max(y1, a.y + a.height) }
                x0 = Math.max(0, Math.floor(x0)); y0 = Math.max(0, Math.floor(y0))
                x1 = Math.min(win.width, Math.ceil(x1)); y1 = Math.min(win.height, Math.ceil(y1))
                win.box = win.effects.length && x1 > x0 && y1 > y0 ? Qt.rect(x0, y0, x1 - x0, y1 - y0) : Qt.rect(0, 0, 0, 0)
            }
            property real now: 0
            property real time: 0

            Connections {
                target: root
                function onWantIcon(cls) { sampler.request(cls) }
                function onPlay(e, mon) {
                    if (!win.mon || win.mon.id !== mon) return
                    const pts = sampler.cache[e.cls]
                    if (pts && pts.length) FX.attachIcon(e, pts, root.originalColors, Theme.prismPrimary, Theme.prismSecondary, Theme.text)
                    win.effects = win.effects.concat([e]); win.now = Date.now()
                }
            }
            property real paintAcc: 0
            FrameAnimation {                       // <= 60 JS paints/s whatever the panel refresh (as InkformCanvas)
                running: win.effects.length > 0
                onTriggered: {
                    win.paintAcc += frameTime
                    if (win.paintAcc < 1 / 62) return
                    win.now = Date.now(); win.time += Math.min(0.05, win.paintAcc); win.paintAcc = 0
                    const live = win.effects.filter(e => win.now - e.born < e.dur)
                    if (live.length !== win.effects.length) win.effects = live
                    ink.requestPaint()
                }
            }

            IconSampler { id: sampler }
            WallpaperTex { id: wallTex }
            Repeater {
                model: win.effects
                InkOrb {
                    required property var modelData
                    cx: modelData.cx; cy: modelData.cy; orbR: modelData.orbR
                    orbScale: modelData.icon ? 0 : FX.orbScale(modelData, win.now - modelData.born)
                    time: win.time
                    wallTex: wallTex
                }
            }
            Canvas {
                id: ink
                x: win.box.x; y: win.box.y; width: Math.max(1, win.box.width); height: Math.max(1, win.box.height)
                visible: win.effects.length > 0
                renderTarget: Canvas.FramebufferObject
                onPaint: {
                    const c = getContext("2d"); if (!c) return
                    c.clearRect(0, 0, width, height)
                    c.save(); c.translate(-x, -y)
                    for (const e of win.effects) FX.paint(c, e, win.now - e.born, win.time, Theme.prismPrimary, Theme.text)
                    c.restore()
                }
            }
        }
    }
}
