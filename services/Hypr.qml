pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// Hypr — full Hyprland .lua (0.55+/0.57+) & classic hyprlang configuration engine.
// Manages layout (scrolling / dwindle / master), scrolling options, decoration/blur/animations,
// per-workspace layout rules, and atomic persistence to ~/.config/hypr/chameleon-runtime.lua.
Singleton {
    id: root
    readonly property string toolDir: Quickshell.shellDir + "/tools"
    property var activeWorkspace: ({ id: 1, name: "1" })
    property var activeWindow: null
    property var clients: []
    signal windowsUpdated()
    property bool lua: false
    property bool blurEnabled: true

    readonly property var cfg: ShellState.hypr || ShellState.defaultHypr
    readonly property string currentLayout: (cfg && cfg.layout) || "dwindle"
    readonly property real columnWidth: Number((cfg && cfg.scrolling && cfg.scrolling.column_width) || 0.65)
    readonly property real masterMfact: Number((cfg && cfg.master && cfg.master.mfact) || 0.55)

    FileView {
        path: Quickshell.env("HOME") + "/.config/hypr/hyprland.lua"
        printErrors: false
        onLoaded: { root.lua = true; root.ensureLayerRules(); root.readLiveState() }
        onLoadFailed: { root.lua = false; root.ensureLayerRules(); root.readLiveState() }
    }

    function _toLua(v) {
        if (v === null || v === undefined) return "nil"
        if (typeof v === "boolean") return v ? "true" : "false"
        if (typeof v === "number") return isFinite(v) ? String(Math.round(v * 1000) / 1000) : "0"
        if (typeof v === "string") return JSON.stringify(v)
        if (Array.isArray(v)) return "{ " + v.map(x => _toLua(x)).join(", ") + " }"
        if (typeof v === "object") {
            const parts = []
            for (const k in v) {
                if (v[k] === undefined || v[k] === null) continue
                // keys go into Lua source unquoted: only plain identifiers, so a bad key can't break or extend the file
                if (!/^[A-Za-z_][A-Za-z0-9_]*$/.test(k)) { console.warn("chameleon: skipped Hyprland option key", k); continue }
                parts.push(k + " = " + _toLua(v[k]))
            }
            return "{ " + parts.join(", ") + " }"
        }
        return "nil"
    }

    // Set config options live. opts = { "general:gaps_out": 12, "scrolling:column_width": 0.65 }.
    function setOptions(opts) {
        if (!opts || Object.keys(opts).length === 0) return
        if (lua) {
            const tree = {}
            for (const k in opts) {
                if (opts[k] === undefined || opts[k] === null) continue
                const parts = k.split(":"); let o = tree
                for (let i = 0; i < parts.length - 1; i++) o = o[parts[i]] = o[parts[i]] || {}
                o[parts[parts.length - 1]] = opts[k]
            }
            if (Object.keys(tree).length === 0) return
            Quickshell.execDetached(["hyprctl", "eval", "pcall(hl.config, " + _toLua(tree) + ")"])
        } else {
            const batch = Object.keys(opts)
                .filter(k => opts[k] !== undefined && opts[k] !== null)
                .map(k => "keyword " + k + " " + opts[k]).join(" ; ")
            if (batch) Quickshell.execDetached(["hyprctl", "--batch", batch])
        }
    }

    // Blur behind Chameleon's own surfaces (bar, panels, drawers, radial).
    function ensureLayerRules() {
        if (lua) {
            rules.command = ["hyprctl", "eval", "pcall(hl.layer_rule, { name = \"chameleon-blur\", match = { namespace = \"^chameleon-(bar|bottom-bar|cfg|edit|inspector|toast|radial)$\" }, blur = true, blur_popups = true, ignore_alpha = 0.05 })"]
        } else {
            rules.command = ["hyprctl", "--batch", "keyword layerrule blur, ^(chameleon-(bar|bottom-bar|cfg|edit|inspector|toast|radial))$ ; keyword layerrule ignorealpha 0.05, ^(chameleon-(bar|bottom-bar|cfg|edit|inspector|toast|radial))$ ; keyword layerrule blurpopups, ^(chameleon-bar)$"]
        }
        rules.running = true
    }
    Process { id: rules }

    function readBlur() { readLiveState() }
    function readLiveState() { liveQuery.running = true }

    Process {
        id: liveQuery
        command: [root.toolDir + "/hypr-query.sh", "state"]
        stdout: StdioCollector {
            onStreamFinished: {
                const segs = text.split(/^---$/m)
                const parse = s => { try { return JSON.parse(s.trim()) } catch (e) { return null } }
                const b = parse(segs[0] || "")
                if (b) root.blurEnabled = (b.int !== undefined ? b.int : b.bool) ? true : false
                const l = parse(segs[1] || "")
                const cw = parse(segs[2] || "")
                const dr = parse(segs[3] || "")
                const di = parse(segs[4] || "")
                const an = parse(segs[5] || "")
                // Sync observed live compositor state into ShellState.hypr if state/hypr.json hasn't overridden yet
                const h = ShellState.clone(ShellState.hypr || ShellState.defaultHypr)
                let changed = false
                if (l && l.str && h.layout !== l.str) { h.layout = l.str; changed = true }
                if (cw && typeof cw.float === "number" && cw.float > 0.1 && Math.abs((h.scrolling.column_width || 0.65) - cw.float) > 0.005) {
                    h.scrolling.column_width = Math.round(cw.float * 100) / 100; changed = true
                }
                if (dr && dr.str && h.scrolling.direction !== dr.str) { h.scrolling.direction = dr.str; changed = true }
                if (di && di.bool !== undefined && h.decoration.dim_inactive !== di.bool) { h.decoration.dim_inactive = di.bool; changed = true }
                if (an && (an.int !== undefined || an.bool !== undefined)) {
                    const av = (an.int !== undefined ? an.int : an.bool) ? true : false
                    if (h.animations.enabled !== av) { h.animations.enabled = av; changed = true }
                }
                if (h.decoration.blur_enabled !== root.blurEnabled) { h.decoration.blur_enabled = root.blurEnabled; changed = true }
                if (changed) ShellState.hypr = h
            }
        }
    }

    function setBlur(on) {
        blurEnabled = !!on
        setHyprOption("decoration.blur_enabled", blurEnabled)
    }

    // Map ShellState.hypr dotted paths → live Hyprland option pairs and persist atomically to chameleon-runtime.lua.
    function setHyprOption(path, value) {
        ShellState.set("hypr", path, value)
        const live = {}
        if (path === "layout") live["general:layout"] = value
        else if (path === "scrolling.direction") live["scrolling:direction"] = value
        else if (path === "scrolling.column_width") live["scrolling:column_width"] = Number(value)
        else if (path === "scrolling.fullscreen_on_one_column") live["scrolling:fullscreen_on_one_column"] = !!value
        else if (path === "scrolling.focus_fit_method") live["scrolling:focus_fit_method"] = Number(value)
        else if (path === "scrolling.follow_focus") live["scrolling:follow_focus"] = value ? 1 : 0
        else if (path === "scrolling.wrap_focus") live["scrolling:wrap_focus"] = !!value
        else if (path === "scrolling.explicit_column_widths") live["scrolling:explicit_column_widths"] = String(value)
        else if (path === "dwindle.preserve_split") live["dwindle:preserve_split"] = !!value
        else if (path === "master.mfact") live["master:mfact"] = Number(value)
        else if (path === "master.orientation") live["master:orientation"] = String(value)
        else if (path === "decoration.gaps_in") live["general:gaps_in"] = Math.round(Number(value))
        else if (path === "decoration.gaps_out") live["general:gaps_out"] = Math.round(Number(value))
        else if (path === "decoration.border_size") live["general:border_size"] = Math.round(Number(value))
        else if (path === "decoration.rounding") live["decoration:rounding"] = Math.round(Number(value))
        else if (path === "decoration.active_opacity") live["decoration:active_opacity"] = Number(value)
        else if (path === "decoration.inactive_opacity") live["decoration:inactive_opacity"] = Number(value)
        else if (path === "decoration.dim_inactive") live["decoration:dim_inactive"] = !!value
        else if (path === "decoration.dim_strength") live["decoration:dim_strength"] = Number(value)
        else if (path === "decoration.blur_enabled") { blurEnabled = !!value; live["decoration:blur:enabled"] = !!value }
        else if (path === "decoration.blur_size") live["decoration:blur:size"] = Math.round(Number(value))
        else if (path === "decoration.blur_passes") live["decoration:blur:passes"] = Math.round(Number(value))
        else if (path === "decoration.shadow_enabled") live["decoration:shadow:enabled"] = !!value
        else if (path === "animations.enabled") live["animations:enabled"] = !!value
        else if (path === "vrr") live["misc:vrr"] = Math.round(Number(value))

        if (Object.keys(live).length > 0) setOptions(live)
        if (path === "animations.speed") {
            const sp = Math.max(0.3, Math.min(2.0, Number(value) || 1.0))
            const dur = Math.max(1, Math.round(5 / sp))
            if (lua) Quickshell.execDetached(["hyprctl", "eval", "pcall(hl.animation, \"global\", true, " + dur + ", \"default\")"])
            else Quickshell.execDetached(["hyprctl", "keyword", "animation", "global, 1, " + dur + ", default"])
        }
        runtimeWriteTimer.restart()
    }

    function setWorkspaceLayout(wsNum, mode) {
        const ws = String(wsNum)
        const h = ShellState.clone(ShellState.hypr || ShellState.defaultHypr)
        const wl = Object.assign({}, h.workspaceLayouts || {})
        if (!mode || mode === "default") delete wl[ws]
        else wl[ws] = mode
        h.workspaceLayouts = wl
        ShellState.hypr = h
        ShellState.scheduleSave("hypr")

        if (mode && mode !== "default") {
            if (lua) {
                Quickshell.execDetached(["hyprctl", "eval", "pcall(hl.workspace_rule, { workspace = " + JSON.stringify(ws) + ", layout = " + JSON.stringify(mode) + " })"])
            } else {
                Quickshell.execDetached(["hyprctl", "keyword", "workspace", ws + ", layout:" + mode])
            }
        }
        runtimeWriteTimer.restart()
    }

    function cycleLayout() {
        const order = ["scrolling", "dwindle", "master"]
        const idx = order.indexOf(currentLayout)
        const next = order[(idx + 1) % order.length]
        setHyprOption("layout", next)
    }

    // Dispatch a Hyprland layoutmsg ("colresize +conf", "colresize -conf", "promote", "fit active", "fit visible", "center", "swapcol l", "swapcol r", "togglesplit")
    function layoutMsg(msg) {
        if (!msg) return
        Quickshell.execDetached(["hyprctl", "dispatch", "layoutmsg", String(msg)])
    }

    // CHAM-23: per-edge gaps_out matching the bezel's inner cutout (top right bottom left). Merged bars reserve no
    // exclusive zone, so the cutout alone sets the gap; unmerged bars keep theirs and only the rails are added.
    function bezelGaps() {
        const bw = ShellState.bezelWidth
        if (bw <= 0) return null
        const ig = ShellState.bezelInnerGap, m = ShellState.bezelMerged
        const t = m ? ShellState.bezelCutTop : (ShellState.topBarReservedHeight > 0 ? 0 : ShellState.bezelCutTop)
        const b = m ? ShellState.bezelCutBottom : (ShellState.bottomBarReservedHeight > 0 ? 0 : ShellState.bezelCutBottom)
        return { top: Math.round(t + ig), right: Math.round(bw + ig), bottom: Math.round(b + ig), left: Math.round(bw + ig) }
    }
    function syncBezelGaps() {
        const g = bezelGaps()
        setOptions({ "general:gaps_out": g || Number((cfg && cfg.decoration && cfg.decoration.gaps_out) || 12) })
        persist({ "general:gaps_out": g || undefined })
    }

    // MAX HUD / docked-perimeter: windows stop short of the side rails / bottom strip.
    property var savedGaps: null
    function hudGaps(on) {
        if (on) { gapsQuery.running = true }
        else if (savedGaps) {
            setOptions({ "general:gaps_out": savedGaps })
            persist({ "general:gaps_out": savedGaps })
            savedGaps = null
        }
    }
    Process {
        id: gapsQuery
        command: ["hyprctl", "getoption", "general:gaps_out", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                let g = [12, 12, 12, 12]
                try { const j = JSON.parse(text); g = String(j.css || j.custom || j.int).trim().split(/\s+/).map(Number) } catch (e) {}
                if (g.length === 1) g = [g[0], g[0], g[0], g[0]]
                if (!root.savedGaps) root.savedGaps = { top: g[0], right: g[1], bottom: g[2], left: g[3] }
                const s = root.savedGaps   // re-runs start from the pre-HUD gaps, so repeated syncs never ratchet up
                const botMin = ShellState.bottomBarReservedHeight > 0 ? Math.max(s.bottom, 14) : Math.max(s.bottom, 22)
                const reserved = { top: s.top, right: Math.max(s.right, 28), bottom: botMin, left: Math.max(s.left, 28) }
                const bz = root.bezelGaps()   // CHAM-24: a bezel with merged bars still needs its cutout cleared
                if (bz) for (const k in reserved) reserved[k] = Math.max(reserved[k], bz[k])
                root.setOptions({ "general:gaps_out": reserved })
                root.persist({ "general:gaps_out": reserved })
            }
        }
    }

    // Convert a Qt.color to Hyprland "rgba(rrggbbaa)" string.
    function colorRgba(c, alphaOverride) {
        const hex2 = v => Math.max(0, Math.min(255, Math.round(v * 255))).toString(16).padStart(2, "0")
        const a = alphaOverride !== undefined ? alphaOverride : c.a
        return "rgba(" + hex2(c.r) + hex2(c.g) + hex2(c.b) + hex2(a) + ")"
    }

    // Legacy persist() hook (used by GeometryTab / RuntimeCustomizer border & gap controls).
    // Merges into geometry.hyprPersist and rewrites chameleon-runtime.lua atomically.
    function persist(opts) {
        const cur = Object.assign({}, (ShellState.geometry || {}).hyprPersist || {})
        for (const k in opts) {
            if (opts[k] === undefined || opts[k] === null) delete cur[k]
            else cur[k] = opts[k]
        }
        ShellState.set("geometry", "hyprPersist", cur)
        runtimeWriteTimer.restart()
    }

    Timer {
        id: runtimeWriteTimer
        interval: 180
        onTriggered: root.writeRuntimeLua()
    }

    function writeRuntimeLua() {
        if (!lua) return
        const h = ShellState.hypr || ShellState.defaultHypr
        const sc = h.scrolling || {}
        const dw = h.dwindle || {}
        const ma = h.master || {}
        const de = h.decoration || {}
        const an = h.animations || {}

        const tree = {
            general: {
                layout: h.layout || "dwindle",
                gaps_in: de.gaps_in !== undefined ? Math.round(Number(de.gaps_in)) : 6,
                gaps_out: de.gaps_out !== undefined ? Math.round(Number(de.gaps_out)) : 12,
                border_size: de.border_size !== undefined ? Math.round(Number(de.border_size)) : 1
            },
            scrolling: {
                direction: sc.direction || "right",
                column_width: Number(sc.column_width) || 0.65,
                fullscreen_on_one_column: sc.fullscreen_on_one_column !== false,
                focus_fit_method: sc.focus_fit_method !== undefined ? Number(sc.focus_fit_method) : 0,
                follow_focus: sc.follow_focus !== false ? 1 : 0,
                wrap_focus: sc.wrap_focus !== false,
                explicit_column_widths: sc.explicit_column_widths || "0.333, 0.5, 0.667, 1.0"
            },
            dwindle: {
                preserve_split: dw.preserve_split !== false
            },
            master: {
                mfact: Number(ma.mfact) || 0.55,
                orientation: ma.orientation || "left"
            },
            decoration: {
                rounding: de.rounding !== undefined ? Math.round(Number(de.rounding)) : 4,
                active_opacity: de.active_opacity !== undefined ? Number(de.active_opacity) : 1.0,
                inactive_opacity: de.inactive_opacity !== undefined ? Number(de.inactive_opacity) : 0.94,
                dim_inactive: Boolean(de.dim_inactive),
                dim_strength: de.dim_strength !== undefined ? Number(de.dim_strength) : 0.12,
                blur: {
                    enabled: de.blur_enabled !== false,
                    size: de.blur_size !== undefined ? Math.round(Number(de.blur_size)) : 6,
                    passes: de.blur_passes !== undefined ? Math.round(Number(de.blur_passes)) : 2
                },
                shadow: {
                    enabled: de.shadow_enabled !== false
                }
            },
            animations: {
                enabled: an.enabled !== false
            },
            misc: {
                vrr: h.vrr !== undefined ? Math.round(Number(h.vrr)) : 0
            }
        }

        // Overlay explicit geometry.hyprPersist overrides (e.g. HUD perimeter gaps_out, border colors, rounding_power)
        const extra = (ShellState.geometry || {}).hyprPersist || {}
        for (const k in extra) {
            const parts = k.split(":"); let o = tree
            for (let i = 0; i < parts.length - 1; i++) o = o[parts[i]] = (typeof o[parts[i]] === "object" && o[parts[i]] !== null) ? o[parts[i]] : {}
            o[parts[parts.length - 1]] = extra[k]
        }

        const lines = [
            "-- Managed by Chameleon Shell (SYS.CFG -> HYPR). Rewritten atomically on every change.",
            "-- Loaded last by hyprland.lua; delete this file to drop all Chameleon overrides.",
            "pcall(hl.config, " + _toLua(tree) + ")"
        ]

        const sp = Number(an.speed) || 1.0
        if (Math.abs(sp - 1.0) > 0.04) {
            const dur = Math.max(1, Math.round(5 / Math.max(0.3, Math.min(2.0, sp))))
            lines.push('pcall(hl.animation, "global", true, ' + dur + ', "default")')
        }

        const wl = h.workspaceLayouts || {}
        for (const ws in wl) {
            if (wl[ws] && wl[ws] !== "default") {
                lines.push("pcall(hl.workspace_rule, { workspace = " + JSON.stringify(String(ws)) + ", layout = " + JSON.stringify(String(wl[ws])) + " })")
            }
        }

        runtimeFile.setText(lines.join("\n") + "\n")
    }

    FileView { id: runtimeFile; path: Quickshell.env("HOME") + "/.config/hypr/chameleon-runtime.lua"; atomicWrites: true; printErrors: false }

    // w: number, or a relative string like "e+1" / "e-1"
    function focusWorkspace(w) {
        if (lua) Hyprland.dispatch("hl.dsp.focus({ workspace = " + (typeof w === "number" ? w : JSON.stringify(String(w))) + " })")
        else Hyprland.dispatch("workspace " + w)
    }

    // ── Centralized Hyprland window & workspace snapshot (shared by WindowFocusOverlay & WorkspaceMatrixWidget) ──
    // refcounted like SystemStats.users: overlays/widgets hold a ref while they render window data
    property int windowUsers: 0
    readonly property bool windowsWanted: windowUsers > 0
    onWindowsWantedChanged: if (windowsWanted) refreshWindows()
    function refreshWindows() {
        if (windowsWanted && !winQueryProc.running) winQueryProc.running = true
    }

    Process {
        id: winQueryProc
        command: [root.toolDir + "/hypr-query.sh", "windows"]
        stdout: StdioCollector {
            onStreamFinished: {
                const parts = text.split(/^---$/m)
                try {
                    const ws = JSON.parse(parts[0] || "{}")
                    if (ws && ws.id !== undefined) root.activeWorkspace = ws
                } catch (e) {}
                try {
                    const aw = JSON.parse(parts[1] || "null")
                    root.activeWindow = (aw && aw.address) ? aw : null
                } catch (e) {}
                try {
                    const all = JSON.parse(parts[2] || "[]")
                    root.clients = Array.isArray(all) ? all : []
                } catch (e) {}
                root.windowsUpdated()
            }
        }
    }

    Timer {
        id: winDebounce
        interval: 40
        onTriggered: root.refreshWindows()
    }

    Connections {
        target: Hyprland
        function onRawEvent(e) {
            if (["activewindowv2", "movewindowv2", "windowtitlev2", "closewindow", "openwindow", "fullscreen",
                 "workspacev2", "focusedmonv2", "changefloatingmode", "resizewindow", "configreloaded"].indexOf(e.name) !== -1
                && root.windowsWanted) {
                winDebounce.restart()
            }
        }
    }

}
