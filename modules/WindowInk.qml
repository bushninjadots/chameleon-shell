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
// Drawn on the GPU (inkfx/InkGrains, shaders/ink-grains.vert): the CPU only advances a clock per frame.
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
    readonly property bool enabled: (ShellState.theme || {}).windowInk !== false && !Theme.reducedMotion && !ContextProfile.lowMotion && !ContextProfile.suspendOverlays
    readonly property bool originalColors: (ShellState.theme || {}).windowInkOriginal === true
    readonly property bool movePulseOn: (ShellState.theme || {}).windowInkMove !== false
    readonly property bool wsSweepOn: (ShellState.theme || {}).windowInkWorkspace !== false
    readonly property int openMs: 450
    readonly property int closeMs: 350
    readonly property int pulseMs: 280

    // address → { x, y, w, h, mon, ws, wsName, floating, fullscreen, cls } from Hyprland's clients (kept for closes:
    // when closewindow arrives, the window is already gone from the list)
    property var known: ({})
    property var pendingOpen: ({})          // addresses from openwindow, played once the feed has their geometry
    property var pendingPulse: ({})         // addresses from movewindowv2 / changefloatingmode (re-outline pulse)
    property var lastPulseAt: ({})          // per-address debounce so drags/rapid moves never spam grains
    property int lastWsId: -1
    signal play(var e, int mon)
    signal sweepWorkspace(int mon, int dir) // dir: +1 left->right, -1 right->left
    signal wantIcon(string cls)             // sample this class's icon ahead of its first effect

    function norm(a) { a = String(a || ""); return a.indexOf("0x") === 0 ? a : "0x" + a }
    function eligible(c, clients) {
        if (!c || !c.class || c.hidden || c.mapped === false || !c.workspace || !Array.isArray(c.size) || c.size.length < 2 || !Array.isArray(c.at) || c.at.length < 2 || !c.size.every(Number.isFinite) || !c.at.every(Number.isFinite)) return false
        if ((c.fullscreen || 0) > 0) return false
        if (c.floating && (c.size[0] < 480 || c.size[1] < 320)) return false
        if (c.size[0] < 160 || c.size[1] < 100) return false
        for (const o of clients) if ((o.fullscreen || 0) > 0 && o.workspace && c.workspace && o.workspace.id === c.workspace.id) return false
        // on its monitor's visible workspace (or the open special workspace)
        const m = Hyprland.monitors.values.find(mm => mm.id === c.monitor)
        const sp = m && m.lastIpcObject && m.lastIpcObject.specialWorkspace ? m.lastIpcObject.specialWorkspace.name : ""
        return !!m && (c.workspace.name === sp || (m.activeWorkspace && m.activeWorkspace.id === c.workspace.id))
    }
    function launch(c, open, pulse) {
        const m = Hyprland.monitors.values.find(mm => mm.id === c.monitor); if (!m) return
        const r = Qt.rect(c.at[0] - m.x, c.at[1] - m.y, c.size[0], c.size[1])
        const pad = pulse ? 96 : 180
        const dur = Theme.animMs(pulse ? root.pulseMs : (open ? root.openMs : root.closeMs))
        const e = FX.make(r, open, dur, {
            orbR: pulse ? 12 : Math.max(14, Math.min(22, r.width / 24)),
            orbInset: Math.min(30, r.height / 4),
            maxGrains: pulse ? 420 : 640,
            dust: pulse ? 80 : 140,
            dustArea: Qt.rect(r.x - pad, r.y - pad, r.width + 2 * pad, r.height + 2 * pad), born: Date.now() })
        e.cls = c.class
        e.isPulse = pulse === true
        root.play(e, c.monitor)
    }

    property bool _held: false
    onEnabledChanged: hold(enabled)
    Component.onCompleted: {
        lastWsId = Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : -1
        hold(enabled)
    }
    Component.onDestruction: hold(false)
    function hold(on) {
        if (on && !_held) { Hypr.windowUsers++; _held = true; Hypr.refreshWindows() }
        else if (!on && _held) { Hypr.windowUsers = Math.max(0, Hypr.windowUsers - 1); _held = false; known = ({}); pendingOpen = ({}); pendingPulse = ({}); lastPulseAt = ({}) }
    }

    Connections {
        target: Hypr
        enabled: root.enabled
        function onWindowsUpdated() {
            const clients = Hypr.clients || [], next = Object.create(null)
            const now = Date.now()
            for (const c of clients) {
                next[c.address] = c
                if (c.class && (!root.known[c.address] || root.known[c.address].class !== c.class)) root.wantIcon(c.class)
                if (root.pendingOpen[c.address]) {
                    delete root.pendingOpen[c.address]
                    delete root.pendingPulse[c.address]
                    if (root.eligible(c, clients)) root.launch(c, true, false)
                } else if (root.pendingPulse[c.address]) {
                    delete root.pendingPulse[c.address]
                    const prev = root.lastPulseAt[c.address] || 0
                    if (now - prev >= 450 && root.eligible(c, clients)) {
                        root.lastPulseAt[c.address] = now
                        root.launch(c, true, true)
                    }
                }
            }
            // forget stale pending events the feed never showed
            for (const a in root.pendingOpen) if (now - root.pendingOpen[a] > 2000) delete root.pendingOpen[a]
            for (const a in root.pendingPulse) if (now - root.pendingPulse[a] > 1200) delete root.pendingPulse[a]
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
                if (c && root.eligible(c, Object.values(root.known).filter(o => o.address !== a))) root.launch(c, false, false)
            } else if (root.movePulseOn && (ev.name === "changefloatingmode" || ev.name === "movewindowv2")) {
                const a = root.norm(String(ev.data).split(",")[0])
                if (a && a !== "0x" && !root.pendingOpen[a]) root.pendingPulse[a] = Date.now()
            } else if (root.wsSweepOn && ev.name === "workspacev2") {
                const id = Number(String(ev.data).split(",")[0])
                if (isFinite(id) && id > 0 && id !== root.lastWsId) {
                    const dir = root.lastWsId > 0 && id < root.lastWsId ? -1 : 1
                    root.lastWsId = id
                    const m = Hyprland.focusedMonitor
                    if (m) root.sweepWorkspace(m.id, dir)
                }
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
            property real now: 0
            property real time: 0

            Connections {
                target: root
                function onWantIcon(cls) { sampler.request(cls) }
                function onPlay(e, mon) {
                    if (!win.mon || win.mon.id !== mon) return
                    const pts = sampler.cache[e.cls]
                    if (!e.isPulse && pts && pts.length) { FX.placeIcon(e); e.iconUrl = sampler.urlFor(e.cls); e.iconBounds = sampler.boxes[e.cls] || null }
                    win.effects = win.effects.concat([e]); win.now = Date.now()
                }
                function onSweepWorkspace(mon, dir) {
                    if (!win.mon || win.mon.id !== mon) return
                    wsSweep.trigger(dir)
                }
            }
            WorkspaceInkSweep { id: wsSweep }
            FrameAnimation {                       // every frame: the GPU draws, the CPU only moves the clock
                running: win.effects.length > 0
                onTriggered: {
                    win.now = Date.now(); win.time += Math.min(0.05, frameTime)
                    if (win.effects.some(e => win.now - e.born >= e.dur))
                        win.effects = win.effects.filter(e => win.now - e.born < e.dur)
                }
            }

            IconSampler { id: sampler }
            WallpaperTex { id: wallTex }
            Repeater {
                model: win.effects
                InkOrb {
                    required property var modelData
                    cx: modelData.cx; cy: modelData.cy; orbR: modelData.orbR
                    orbScale: modelData.hasIcon ? 0 : FX.orbScale(modelData, win.now - modelData.born)
                    time: win.time
                    wallTex: wallTex
                }
            }
            Repeater {
                model: win.effects
                // Brief Arrival ink-condense veil inside the window rect so open/close reads as materializing
                // from / dissolving into the orb, not just drawing a rim over a flat box.
                Rectangle {
                    required property var modelData
                    readonly property real u: Math.max(0, Math.min(1, (win.now - modelData.born) / Math.max(1, modelData.dur)))
                    readonly property real env: modelData.isPulse ? 0 : (modelData.open ? Math.pow(1 - u, 2.2) : Math.pow(u, 1.5))
                    visible: !modelData.isPulse && env > 0.01
                    x: modelData.rect.x; y: modelData.rect.y
                    width: modelData.rect.width; height: modelData.rect.height
                    radius: Math.min(12, Math.max(0, Number(ShellState.barValue("top", "cornerRadius")) || 8))
                    color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, env * (modelData.open ? 0.52 : 0.44))
                    border.width: 1
                    border.color: Qt.rgba(Theme.prismPrimary.r, Theme.prismPrimary.g, Theme.prismPrimary.b, env * 0.42)
                }
            }
            Repeater {
                model: win.effects
                InkGrains {
                    required property var modelData
                    anchors.fill: parent
                    fx: modelData
                    now: win.now; livingTime: win.time
                    iconUrl: modelData.iconUrl || ""
                    iconBounds: modelData.iconBounds || null
                    originalColors: root.originalColors
                }
            }
        }
    }
}
