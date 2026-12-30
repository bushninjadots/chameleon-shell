pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "./hypr"
import "./hypr/HyprColor.js" as HyprColor
import "./hypr/HyprOptions.js" as Options
import "./state/LayoutNames.js" as LayoutNames
import "./hypr/HyprGlassConfig.js" as GlassCfg
import "./hypr/HyprimateConfig.js" as HmCfg
Singleton {
    id: root
    readonly property string toolDir: Quickshell.shellDir + "/tools"
    readonly property var activeWorkspace: winQuery.workspace
    readonly property var activeWindow: winQuery.window
    readonly property bool windowSnapshotFresh: winQuery.fresh
    readonly property var clients: winQuery.clients
    signal windowsUpdated(); signal windowsRetitled()   // retitled: titles only, no new snapshot
    property bool lua: false
    property bool _backendReady: false
    property bool blurEnabled: true
    readonly property var cfg: ShellState.hypr || ShellState.defaultHypr
    readonly property string currentLayout: (cfg && cfg.layout) || "dwindle"
    readonly property bool placesFreely: lua && String(perimeterOverrides["general:layout"] ?? currentLayout) === "dwindle"      // a window can go to any side of another
    readonly property bool splitsFree: Boolean(perimeterOverrides["dwindle:preserve_split"] ?? (cfg.dwindle || {}).preserve_split !== false)
    readonly property real columnWidth: Number((cfg && cfg.scrolling && cfg.scrolling.column_width) || 0.65)
    readonly property real masterMfact: Number((cfg && cfg.master && cfg.master.mfact) || 0.55)
    readonly property bool calmWindows: Theme.reducedMotion && (cfg.animations || {}).followReducedMotion !== false   // saved animations.enabled untouched
    readonly property bool animOn: (cfg.animations || {}).enabled !== false && !calmWindows
    onAnimOnChanged: if (_backendReady) { setOptions({ "animations:enabled": animOn }); runtimeWriteTimer.restart() }
    FileView {
        path: Quickshell.env("HOME") + "/.config/hypr/hyprland.lua"
        printErrors: false
        onLoaded: { root.lua = true; root._backendReady = true; root.ensureLayerRules(); root._runHyprGlass(); root.readLiveState() }
        onLoadFailed: { root.lua = false; root._backendReady = true; root.ensureLayerRules(); root.readLiveState() }
    }
    function _toLua(v) { return Options.toLua(v) }
    // Perimeter gap writes use gapSync. Keep the normal IPC path for other options.
    function setOptions(opts) {
        if (ShellState.safeMode || !opts) return
        if (perimeterManaged && opts["general:gaps_out"] !== undefined) {
            opts = Object.assign({}, opts)
            delete opts["general:gaps_out"]
        }
        const commands = lua ? [optionsCommand(opts)] : Object.keys(opts).map(k => optionsCommand({ [k]: opts[k] }))
        for (const command of commands) if (command.length) Quickshell.execDetached(command)
    }
    function optionsCommand(opts, strict = false) { return Options.command(opts, lua, strict) }
    function reloadDesktopPalette() {
        if (lua && !ShellState.safeMode)
            Quickshell.execDetached(["hyprctl", "eval", 'pcall(dofile, os.getenv("HOME") .. "/.config/hypr/chameleon-colors.lua")'])
    }
    function ensureLayerRules() {
        if (ShellState.safeMode) return
        rules.command = lua ? ["hyprctl", "eval", GlassCfg.blurLayerLua(Shadows.frostFrom)]
            : ["hyprctl", "--batch", "keyword layerrule blur, " + GlassCfg.BLUR_NAMESPACE_REGEX + " ; keyword layerrule ignorealpha 0.05, " + GlassCfg.BLUR_NAMESPACE_REGEX + " ; keyword layerrule ignorealpha " + Shadows.frostFrom + ", " + GlassCfg.SHADOW_NAMESPACE_REGEX + " ; keyword layerrule blurpopups, ^(chameleon-bar)$ ; keyword layerrule noanim, ^(chameleon-(lock-pour|ink-flight))$"]
        rules.running = true
    }
    Process { id: rules }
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
                const h = ShellState.clone(ShellState.hypr || ShellState.defaultHypr)
                let changed = false
                if (l && l.str && h.layout !== l.str) { h.layout = l.str; changed = true }
                if (cw && typeof cw.float === "number" && cw.float > 0.1 && Math.abs((h.scrolling.column_width || 0.65) - cw.float) > 0.005) {
                    h.scrolling.column_width = Math.round(cw.float * 100) / 100; changed = true
                }
                if (dr && dr.str && h.scrolling.direction !== dr.str) { h.scrolling.direction = dr.str; changed = true }
                if (di && di.bool !== undefined && h.decoration.dim_inactive !== di.bool) { h.decoration.dim_inactive = di.bool; changed = true }
                if (an && !root.calmWindows && (an.int !== undefined || an.bool !== undefined)) {   // calm: live off is ours, not saved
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
    readonly property string focusedLayout: String(((cfg && cfg.workspaceLayouts) || {})[String(Hyprland.focusedWorkspace?.id ?? "")] || currentLayout || "")
    readonly property alias layoutApplying: layoutRequest.applying
    readonly property alias layoutFeedback: layoutRequest.feedback
    LayoutRequest {
        id: layoutRequest
        lua: root.lua
        onAccepted: layout => { ShellState.set("hypr", "layout", layout); if (root.perimeterOverrides["general:layout"] !== undefined) root.persist({ "general:layout": undefined }); else runtimeWriteTimer.restart() }
    }
    Timer { id: glassDebounce; interval: 50; onTriggered: { root._runHyprGlass(); root._runHyprimate() } }
    function _runHyprGlass() { if (lua && !ShellState.safeMode) Quickshell.execDetached([root.toolDir + "/hypr-glass-apply.sh", (cfg.hyprglass && cfg.hyprglass.enabled === true) ? "1" : "0", GlassCfg.luaLines(cfg.hyprglass, Theme.deskLight, false, Shadows.frostFrom).join("\n")]) }
    function _runHyprimate() { if (lua && !ShellState.safeMode) Quickshell.execDetached([root.toolDir + "/hyprimate-apply.sh", (cfg.hyprimate && cfg.hyprimate.enabled === true && !Theme.reducedMotion) ? "1" : "0", HmCfg.luaLines(cfg.hyprimate, Theme.reducedMotion).join("\n")]) }
    function applyHyprGlass() { if (lua && !ShellState.safeMode) glassDebounce.restart() }
    function setHyprOption(path, value) {
        if (ShellState.safeMode) return
        if (path === "layout") { layoutRequest.apply(String(value)); return }
        ShellState.set("hypr", path, value); const live = {}
        if (path.startsWith("hyprglass.") || path.startsWith("hyprimate.")) { applyHyprGlass(); runtimeWriteTimer.restart(); return }
        if (path === "scrolling.direction") live["scrolling:direction"] = value
        else if (path === "scrolling.column_width") live["scrolling:column_width"] = Number(value)
        else if (path === "scrolling.fullscreen_on_one_column") live["scrolling:fullscreen_on_one_column"] = !!value
        else if (path === "scrolling.focus_fit_method") live["scrolling:focus_fit_method"] = Number(value)
        else if (path === "scrolling.follow_focus") live["scrolling:follow_focus"] = !!value
        else if (path === "scrolling.wrap_focus") live["scrolling:wrap_focus"] = !!value
        else if (path === "scrolling.explicit_column_widths") live["scrolling:explicit_column_widths"] = String(value)
        else if (path === "dwindle.preserve_split") live["dwindle:preserve_split"] = !!value
        else if (path === "master.mfact") live["master:mfact"] = Number(value)
        else if (path === "master.orientation") live["master:orientation"] = String(value)
        else if (path === "decoration.gaps_in") live["general:gaps_in"] = Math.round(Number(value))
        else if (path === "decoration.gaps_out") syncBezelGaps()
        else if (path === "decoration.border_size") live["general:border_size"] = ShellState.windowLineless ? 0 : Math.round(Number(value))
        else if (path === "decoration.rounding") live["decoration:rounding"] = Math.round(Number(value))
        else if (path === "decoration.rounding_power") live["decoration:rounding_power"] = Number(value)
        else if (path === "decoration.active_opacity") live["decoration:active_opacity"] = Number(value)
        else if (path === "decoration.inactive_opacity") live["decoration:inactive_opacity"] = Number(value)
        else if (path === "decoration.dim_inactive") live["decoration:dim_inactive"] = !!value
        else if (path === "decoration.dim_strength") live["decoration:dim_strength"] = Number(value)
        else if (path === "decoration.blur_enabled") { blurEnabled = !!value; live["decoration:blur:enabled"] = !!value }
        else if (path === "decoration.blur_size") live["decoration:blur:size"] = Math.round(Number(value))
        else if (path === "decoration.blur_passes") live["decoration:blur:passes"] = Math.round(Number(value))
        else if (path === "decoration.blur_vibrancy") live["decoration:blur:vibrancy"] = Number(value)
        else if (path === "decoration.blur_noise") live["decoration:blur:noise"] = Number(value)
        else if (path === "decoration.blur_xray") live["decoration:blur:xray"] = !!value
        else if (path === "decoration.shadow_enabled") live["decoration:shadow:enabled"] = !!value
        else if (path === "animations.enabled") live["animations:enabled"] = !!value && !calmWindows
        else if (path === "vrr") live["misc:vrr"] = Math.round(Number(value))
        if (path === "decoration.gaps_out") live["general:gaps_out"] = undefined
        const cleared = {}
        for (const key of Object.keys(live)) if (Object.prototype.hasOwnProperty.call(perimeterOverrides, key)) cleared[key] = undefined
        if (Object.keys(cleared).length) persist(cleared)
        if (Object.keys(live).length > 0) setOptions(live)
        if (path === "animations.speed" && animOn) {
            const sp = Math.max(0.3, Math.min(2.0, Number(value) || 1.0))
            const dur = Math.max(1, Math.round(5 / sp))
            if (lua) Quickshell.execDetached(["hyprctl", "eval", "pcall(hl.animation, { leaf = \"global\", enabled = true, speed = " + dur + ", bezier = \"default\" })"])
            else Quickshell.execDetached(["hyprctl", "keyword", "animation", "global, 1, " + dur + ", default"])
        }
        runtimeWriteTimer.restart()
    }
    // mode "default" (or "") drops the workspace's own layout; returns "" or an "ERR: …" with nothing saved or applied
    function setWorkspaceLayout(wsNum, mode) {
        if (ShellState.safeMode) return ""
        const ws = String(wsNum), own = Boolean(mode) && mode !== "default"
        const err = LayoutNames.error(ws, own ? mode : LayoutNames.names[0])
        if (err) { console.warn("chameleon:", err); return err }
        const h = ShellState.clone(ShellState.hypr || ShellState.defaultHypr)
        const wl = Object.assign({}, h.workspaceLayouts || {})
        if (own) wl[ws] = mode
        else delete wl[ws]
        h.workspaceLayouts = wl
        ShellState.hypr = h
        ShellState.scheduleSave("hypr")
        if (own) {
            Quickshell.execDetached(lua ? ["hyprctl", "eval", "pcall(hl.workspace_rule, { workspace = " + JSON.stringify(ws) + ", layout = " + JSON.stringify(mode) + " })"]
                : ["hyprctl", "keyword", "workspace", ws + ", layout:" + mode])
            runtimeWriteTimer.restart()
        } else refreshRuntime()
        return ""
    }
    function cycleLayout() {
        const order = LayoutNames.names
        const idx = order.indexOf(currentLayout)
        const next = order[(idx + 1) % order.length]
        setHyprOption("layout", next)
    }
    function layoutMsg(msg) {
        if (!msg) return
        if (lua) luaEval(["hl.dispatch(hl.dsp.layout(" + JSON.stringify(String(msg)) + "))"]); else Quickshell.execDetached(["hyprctl", "dispatch", "layoutmsg", String(msg)])
    }
    function luaEval(lines) { if (lua) Quickshell.execDetached(["hyprctl", "eval", lines.join("; ")]) }
    readonly property var perimeterOverrides: (ShellState.geometry || {}).hyprPersist || {}
    onLuaChanged: if (lua && ShellState.bezelGapsReady) runtimeWriteTimer.restart()
    Connections { target: ShellState; function onGeometryChanged() { if (root.lua && ShellState.bezelGapsReady) runtimeWriteTimer.restart() } }
    readonly property bool overlayRing: (((ShellState.geometry || {}).frame || {}).activeFrameMode || "none") !== "none"; onOverlayRingChanged: { if (ShellState.bezelGapsReady) _reloadAfterSave = true; runtimeWriteTimer.restart() }   // one focus ring (frames audit RW-1): the overlay draws it, Hyprland's active border goes transparent
    readonly property var decoration: cfg.decoration || {}
    function decorationValue(name, fallback) {
        const path = (["gaps_in", "gaps_out", "border_size"].includes(name) ? "general:" : "decoration:") + name
        return perimeterOverrides[path] ?? decoration[name] ?? fallback
    }
    readonly property int borderSize: ShellState.windowLineless ? 0 : Math.max(0, Math.round(Number(decorationValue("border_size", 1)) || 0))   // no lines anywhere: the saved width stays saved (sent by WindowShadow)
    property bool _reloadAfterSave: false; property string runtimeSaveError: ""
    function saveRuntime() { runtimeWriteTimer.restart() }
    function refreshRuntime() {
        if (ShellState.safeMode) return
        if (lua) { _reloadAfterSave = true; runtimeWriteTimer.restart() }
        else Quickshell.execDetached(["hyprctl", "reload"])
    }
    readonly property bool perimeterManaged: ShellState.bezelWidth > 0
    property string _appliedGapsKey: ""
    // Earlier versions persisted the computed edge tuple. Scalar overrides are user baselines.
    readonly property int baselineGaps: Math.max(0, Math.round(Number(typeof perimeterOverrides["general:gaps_out"] === "object"
        ? decoration.gaps_out ?? 12 : perimeterOverrides["general:gaps_out"] ?? decoration.gaps_out ?? 12) || 0))
    readonly property var effectiveGaps: bezelGaps() || baselineGaps
    readonly property string gapKey: !ShellState.safeMode && ShellState.bezelGapsReady && _backendReady ? JSON.stringify([lua, effectiveGaps]) : ""
    onGapKeyChanged: syncBezelGaps()
    function cssValue(value) { return Options.cssValue(value) }
    function edgeValue(value, edge) {
        if (value && typeof value === "object") return Math.max(0, Number(value[edge]) || 0)
        const parts = String(value ?? 0).trim().split(/\s+/).map(Number)
        const index = { top: 0, right: 1, bottom: 2, left: 3 }[edge]
        return Math.max(0, parts[index] ?? parts[index % 2] ?? parts[0] ?? 0) || 0
    }
    // Global gaps_out must clear the least-protected screen and workspace.
    function bezelGaps() {
        const sw = ShellState
        if (sw.bezelWidth <= 0) return null
        const safe = sw.bezelFocusInsets(Infinity, Infinity)
        const pad = sw.focusOuterExtent(borderSize)   // WF-10: same as SYS.CFG's hint
        const gi = perimeterOverrides["general:gaps_in"] ?? decoration.gaps_in ?? 6
        const direction = perimeterOverrides["scrolling:direction"] ?? (cfg.scrolling || {}).direction ?? "right"
        const horizontal = (perimeterOverrides["general:layout"] ?? currentLayout) === "scrolling"
            && ["left", "right", "horizontal"].includes(direction)
            && Object.values(cfg.workspaceLayouts || {}).every(layout => !layout || layout === "scrolling")
        const reserve = id => Quickshell.screens.length ? Math.min(...Quickshell.screens.map(screen => sw.barExclusiveExtent(id, screen.name))) : 0
        const gap = (edge, cut, occupied) => Math.max(0, Math.ceil(Math.max(cut + (edge === "top" || edge === "bottom" ? sw.bezelEdges.gapY : sw.bezelEdges.gapX), safe[edge] + pad) - occupied))
        return { top: gap("top", sw.bezelCutTop, reserve("top")),
                 right: gap("right", sw.bezelCutRight, horizontal ? edgeValue(gi, "right") : 0),
                 bottom: gap("bottom", sw.bezelCutBottom, reserve("bottom")),
                 left: gap("left", sw.bezelCutLeft, horizontal ? edgeValue(gi, "left") : 0) }
    }
    function syncBezelGaps() { if (gapKey) gapSync.restart() }
    Timer {
        id: gapSync
        interval: ShellState.saveDebounceMs
        onTriggered: {
            if (!root.gapKey || root.gapKey === root._appliedGapsKey || gapApply.running) return
            gapApply.requestKey = root.gapKey
            gapApply.command = root.optionsCommand({ "general:gaps_out": root.effectiveGaps }, true)
            gapApply.running = true
        }
    }
    Process {
        id: gapApply; property string requestKey: ""
        onExited: (code, status) => {
            if (code === 0 && status === 0 && requestKey) { root._appliedGapsKey = requestKey; runtimeWriteTimer.restart() }
            if (root.gapKey !== requestKey && root.gapKey !== root._appliedGapsKey) root.syncBezelGaps()
        }
    }
    function colorRgba(c, alphaOverride) {
        const hex2 = v => Math.max(0, Math.min(255, Math.round(v * 255))).toString(16).padStart(2, "0")
        const a = alphaOverride !== undefined ? alphaOverride : c.a
        return "rgba(" + hex2(c.r) + hex2(c.g) + hex2(c.b) + hex2(a) + ")"
    }
    function borderGradient(colors, angle) { return HyprColor.borderGradient(colors, angle, lua) }
    function persist(opts) {
        if (ShellState.safeMode) return
        const cur = Object.assign({}, (ShellState.geometry || {}).hyprPersist || {})
        for (const k of Object.keys(opts || {})) {
            if (!Options.validPath(k)) continue
            if (opts[k] === undefined || opts[k] === null) delete cur[k]
            else cur[k] = opts[k]
        }
        ShellState.set("geometry", "hyprPersist", cur)
        runtimeWriteTimer.restart()
    }
    Timer {
        id: runtimeWriteTimer
        interval: ShellState.saveDebounceMs
        onTriggered: root.writeRuntimeLua()
    }
    function writeRuntimeLua() {
        if (ShellState.safeMode || !lua || !ShellState.bezelGapsReady) return
        const h = ShellState.hypr || ShellState.defaultHypr
        const sc = h.scrolling || {}
        const dw = h.dwindle || {}
        const ma = h.master || {}
        const de = h.decoration || {}
        const an = h.animations || {}
        const tree = {
            general: {
                layout: h.layout || "dwindle",
                gaps_in: de.gaps_in ?? 6,
                border_size: de.border_size !== undefined ? Math.round(Number(de.border_size)) : 1
            },
            scrolling: {
                direction: sc.direction || "right",
                column_width: Number(sc.column_width) || 0.65,
                fullscreen_on_one_column: sc.fullscreen_on_one_column !== false,
                focus_fit_method: sc.focus_fit_method !== undefined ? Number(sc.focus_fit_method) : 0,
                follow_focus: sc.follow_focus !== false,
                wrap_focus: sc.wrap_focus !== false,
                explicit_column_widths: sc.explicit_column_widths || "0.333, 0.5, 0.667, 1.0"
            },
            dwindle: { preserve_split: dw.preserve_split !== false },
            master: { mfact: Number(ma.mfact) || 0.55, orientation: ma.orientation || "left" },
            decoration: {
                rounding: de.rounding !== undefined ? Math.round(Number(de.rounding)) : 4,
                rounding_power: de.rounding_power ?? 2,
                active_opacity: de.active_opacity !== undefined ? Number(de.active_opacity) : 1.0,
                inactive_opacity: de.inactive_opacity !== undefined ? Number(de.inactive_opacity) : 0.94,
                dim_inactive: Boolean(de.dim_inactive),
                dim_strength: de.dim_strength !== undefined ? Number(de.dim_strength) : 0.12,
                blur: {
                    enabled: de.blur_enabled !== false,
                    size: de.blur_size !== undefined ? Math.round(Number(de.blur_size)) : 6,
                    passes: de.blur_passes !== undefined ? Math.round(Number(de.blur_passes)) : 2,
                    vibrancy: de.blur_vibrancy !== undefined ? Number(de.blur_vibrancy) : 0.17,
                    noise: de.blur_noise !== undefined ? Number(de.blur_noise) : 0.01,
                    xray: Boolean(de.blur_xray)
                },
                shadow: Object.assign({ enabled: de.shadow_enabled !== false }, Shadows.hyprOptions)
            },
            input: { mouse_refocus: false },
            animations: { enabled: root.animOn },
            misc: { vrr: h.vrr !== undefined ? Math.round(Number(h.vrr)) : 0, focus_on_activate: true }
        }
        const extra = (ShellState.geometry || {}).hyprPersist || {}; let migratedBorderGradient = false
        for (const k of Object.keys(extra)) {
            if (!Options.validPath(k)) continue
            let value = extra[k]
            if (lua && ["general:col:active_border", "general:col:inactive_border"].includes(Options.canonicalPath(k))) {
                value = HyprColor.luaGradient(value)
                if (value !== extra[k]) migratedBorderGradient = true
            }
            Options.setNested(tree, k, value)
        }
        if (migratedBorderGradient) _reloadAfterSave = true
        if (overlayRing && extra["general:col:active_border"] === undefined && extra["general:col.active_border"] === undefined) { tree.general.col = Object.assign((tree.general.col && typeof tree.general.col === "object") ? tree.general.col : {}, { active_border: "rgba(00000000)" }); tree.group = Object.assign(tree.group || {}, { col: Object.assign((tree.group || {}).col || {}, { border_active: "rgba(00000000)" }) }) }   // grouped windows: one ring too
        tree.general.gaps_out = effectiveGaps; if (ShellState.windowLineless) tree.general.border_size = 0
        const lines = [
            "-- Managed by Chameleon Shell (SYS.CFG -> HYPR). Rewritten atomically on every change.",
            "-- Loaded last by hyprland.lua; delete this file to drop all Chameleon overrides.",
            "pcall(hl.config, " + _toLua(tree) + ")"
        ]
        const sp = Number(an.speed) || 1.0
        if (Math.abs(sp - 1.0) > 0.04 && an.enabled !== false) {
            const dur = Math.max(1, Math.round(5 / Math.max(0.3, Math.min(2.0, sp))))
            lines.push('pcall(hl.animation, { leaf = "global", enabled = true, speed = ' + dur + ', bezier = "default" })')
        }
        const wl = h.workspaceLayouts || {}
        for (const ws in wl) {
            if (!LayoutNames.error(ws, wl[ws])) lines.push("pcall(hl.workspace_rule, { workspace = " + JSON.stringify(ws) + ", layout = " + JSON.stringify(wl[ws]) + " })")
        }
        lines.push(...PointerService.lua); lines.push(...Shadows.ruleLua); lines.push(GlassCfg.blurLayerLua(Shadows.frostFrom)); lines.push(...GlassCfg.luaLines(cfg.hyprglass, Theme.deskLight, false, Shadows.frostFrom))
        runtimeFile.setText(lines.join("\n") + "\n")
    }
    FileView { id: runtimeFile; path: Quickshell.env("HOME") + "/.config/hypr/chameleon-runtime.lua"; atomicWrites: true; printErrors: false
        onSaved: { root.runtimeSaveError = ""; if (root._reloadAfterSave) { root._reloadAfterSave = false; Quickshell.execDetached(["hyprctl", "reload"]) } }
        onSaveFailed: error => { root.runtimeSaveError = String(error); console.warn("chameleon: runtime configuration save failed", error) }
    }
    function focusWorkspace(w) {
        if (lua) Hyprland.dispatch("hl.dsp.focus({ workspace = " + (typeof w === "number" ? w : JSON.stringify(String(w))) + " })")
        else Hyprland.dispatch("workspace " + w)
    }
    // Move one window to a workspace without changing focus; used by the workspace overview drag-and-drop.
    function moveWindowToWorkspace(address, wsId, follow) {
        if (!/^0x[0-9a-f]+$/i.test(String(address || "")) || wsId === undefined || wsId === null) return
        const sel = "address:" + address
        const ws = Number(wsId)
        if (lua) {
            Hyprland.dispatch("hl.dsp.window.move({ workspace = " + (isFinite(ws) ? ws : JSON.stringify(String(wsId)))
                + ", window = " + JSON.stringify(sel) + ", follow = " + (follow ? "true" : "false") + " })")
        } else {
            Hyprland.dispatch("movetoworkspacesilent " + ws + "," + sel)
        }
    }
    WindowPlacement {
        id: windowPlacement
        script: root.toolDir + "/overview-place.py"
        onFinished: error => { root.refreshWindows(); if (error) Quickshell.execDetached(["notify-send", "--app-name=Chameleon", qsTr("Window placement"), error]) }
    }
    function moveWindowWithLayout(address, wsId, mode) {   // overview drop: move + SPLIT (side by side) / STACK (top-bottom) / FLOAT (centred), or left|right|up|down|tab@0xADDRESS: that side of a window, or its tabs
        if (!/^0x[0-9a-f]+$/i.test(String(address || "")) || !(Number(wsId) > 0)) return
        if (lua) windowPlacement.submit(String(address), String(Number(wsId)), /^(split|stack|float|(left|right|up|down|tab)@0x[0-9a-f]+)$/i.test(String(mode)) ? String(mode) : "split")
        else moveWindowToWorkspace(address, wsId, false)
    }
    function focusWindow(address) {
        if (!/^0x[0-9a-f]+$/i.test(String(address || ""))) return
        const sel = "address:" + address
        Hyprland.dispatch(lua ? "hl.dsp.focus({ window = " + JSON.stringify(sel) + " })" : "focuswindow " + sel)
    }
    function closeWindow(address) {
        if (!/^0x[0-9a-f]+$/i.test(String(address || ""))) return
        const sel = "address:" + address
        Hyprland.dispatch(lua ? "hl.dsp.window.close({ window = " + JSON.stringify(sel) + " })" : "closewindow " + sel)
    }
    readonly property var glassPosition: lensProbe.position
    readonly property bool glassMoving: lensProbe.moving
    GlassProbe {
        id: lensProbe
        client: root.activeWindow
        active: Light.lenses > 0 && root.windowSnapshotFresh && !Theme.reducedMotion
    }
    property int windowUsers: 0; readonly property bool windowsWanted: windowUsers > 0
    function refreshWindows() { winQuery.request() } onWindowsWantedChanged: if (windowsWanted) refreshWindows()
    WindowShadow { hypr: root }  // the shadow under app windows, sent live when its look or the wallpaper changes
    BorderLight { hypr: root }   // the active border's gradient follows the desktop light (hyprBorder.followLight)
    WindowQuery { id: winQuery; wanted: root.windowsWanted; command: [root.toolDir + "/hypr-query.sh", "windows"]; onSnapshotReady: root.windowsUpdated(); onRetitled: root.windowsRetitled() }
    Timer { id: winDebounce; interval: 40; onTriggered: root.refreshWindows() }
    Connections {
        target: Hyprland
        function onRawEvent(e) {
            if (e.name === "configreloaded") { root._appliedGapsKey = ""; gapApply.requestKey = ""; root.syncBezelGaps(); root.ensureLayerRules(); root.applyHyprGlass() }
            if (e.name === "windowtitlev2") winQuery.retitle(e.data)
            if (["activewindowv2", "movewindowv2", "closewindow", "openwindow", "fullscreen",
                 "workspacev2", "focusedmonv2", "activespecial", "changefloatingmode", "resizewindow", "configreloaded"].indexOf(e.name) !== -1
                && root.windowsWanted) {
                winDebounce.restart()
            }
        }
    }
}
