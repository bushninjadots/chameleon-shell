pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import "./state"
import "./state/StateHelpers.js" as H
import "./state/StateValidator.js" as V
import "../modules/bar/BarGeometry.js" as BarGeometry
import "../components/Geometry.js" as Geometry
import "./settings/Touched.js" as Touched
import "./state/StateDiff.js" as SD

// ShellState — the single source of truth for every setting.
// Composes focused state slices (ThemeState, GeometryState, LayoutState, HudState)
// while preserving the exact public singleton API and 200ms debounced persistence.
Singleton {
    id: root

    readonly property string dir: Quickshell.shellDir + "/state"
    readonly property int saveDebounceMs: 200
    readonly property int schemaVersion: 1

    ThemeState    { id: themeSlice }
    GeometryState { id: geometrySlice }
    LayoutState   { id: layoutSlice }
    HudState      { id: hudSlice }

    // ── defaults & live state aliases (100% backwards-compatible) ──────────────────────────────────
    readonly property var defaultTheme:    themeSlice.defaults
    readonly property var defaultGeometry: geometrySlice.defaults
    readonly property var defaultLayout:   layoutSlice.defaults
    readonly property var defaultHud:      hudSlice.defaultHud
    readonly property var defaultHypr:     hudSlice.defaultHypr

    property alias theme:    themeSlice.data
    property alias geometry: geometrySlice.data
    property alias layout:   layoutSlice.data
    property alias hud:      hudSlice.hud
    property alias hypr:     hudSlice.hypr

    property bool loaded: false
    property bool themeLoaded: false   // set after theme.json is applied (Theme.animMs waits for it: WS3 V6)
    property bool _geometryReady: false
    property bool _hyprReady: false
    readonly property bool barGeometryReady: loaded && _geometryReady
    readonly property bool bezelGapsReady: barGeometryReady && _hyprReady

    // ── unified bezel geometry (CHAM-23): one perimeter chassis shared by bezel, bars, arc and gaps ──
    readonly property var bezelCfg: (geometry && geometry.bezel) || ({})
    readonly property real bezelWidth: {
        const b = bezelCfg
        if (b.enabled !== true || !b.mode || b.mode === "off") return 0
        if (b.width !== undefined && Number(b.width) > 0) return Math.max(2, Math.min(24, Number(b.width)))
        return b.mode === "hairline" ? 6 : b.mode === "cockpit" ? 18 : 12
    }
    // frame modes (CHAM-27): fused | tabs | floating per bar — see BarGeometry.frameMode
    function frameModeOf(id) { return bezelWidth > 0 && (id === "top" && bar(id).shape === "frameless" || id === "bottom" && bar(id).mode === "frameless") ? "floating" : BarGeometry.frameMode(bezelCfg, bezelWidth, id) }
    function barInFrame(id) { const m = frameModeOf(id); return m === "fused" || m === "tabs" }
    function floatRim(id) { return BarGeometry.floatOffset(frameModeOf(id), bezelWidth, bezelRim(id)).y }   // CH-A12/FR-02: vertical gap from this edge's own rim
    readonly property bool bezelMerged: barInFrame("top") || barInFrame("bottom")
    function frameTabRestDepth(id) { return bezelWidth > 0 ? BarGeometry.tabRestDepth(bar(id), id, frameModeOf(id), bezelCfg, layout.moduleOverrides || {}) : 0 }
    readonly property real bezelBarX: bezelWidth > 0 ? bezelWidth + 2 : 0
    readonly property var bezelEdges: BarGeometry.frameEdges(bezelCfg, bezelWidth)   // top/bottom height, window spacing x (sides) / y
    readonly property real bezelInnerGap: bezelEdges.gapX
    readonly property real bezelInnerChamfer: innerCorner("innerChamfer", "chamferSize", 0)
    readonly property real bezelInnerRadius: innerCorner("innerRadius", "cornerRadius", 6)
    readonly property var bezelFinish: resolveBezelFinish(bezelMerged)
    function resolveBezelFinish(attached) { return Geometry.bezelFinish(bezelCfg, !attached ? {} : {
        fill: barValue("top", "fill"), opacity: barValue("top", "opacity"),
        border: barValue("top", "border"), borderSize: barValue("top", "borderSize"), borderColor: barValue("top", "borderColor"),
        accent: barValue("top", "accent")
    }, geometry.global || {}) }
    readonly property real bezelHairlineClearance: bezelFinish.border === "none" || bezelFinish.borderWidth === 1
        ? 1 : Math.ceil((bezelFinish.border === "glow" ? 1 : 0.5) + bezelFinish.borderWidth / 2)
    readonly property real windowFocusPadding: Math.max(0, BarGeometry.numberOr((geometry.windowFocus || {}).padding, 6))
    function focusOuterExtent(borderSize) { return Math.max(windowFocusPadding, Math.max(0, Number(borderSize) || 0)) }   // WF-10: the focus frame's outer edge past the window (stroke draws inward); Hypr gaps and SYS.CFG's hint both use it
    readonly property real windowFocusStroke: {
        const wf = geometry.windowFocus || {}, fc = geometry.frame || {}
        const mode = fc.activeFrameMode || (wf.mode === "clamps" ? "brackets" : wf.mode)
        const inherited = fc.linkFrameGeometry === false ? BarGeometry.numberOr(fc.frameStrokeWidth, NaN) : NaN
        const fallback = Number.isFinite(inherited) ? inherited : mode === "brackets" ? 2 : barValue("top", "borderSize") || 1
        return Math.max(mode === "double-bevel" ? 1.5 : 1, BarGeometry.numberOr(wf.thickness, fallback))
    }
    function innerCorner(key, inheritedKey, fallback) {
        const value = bezelCfg[key], inherited = BarGeometry.numberOr(barValue("top", inheritedKey), fallback)
        // inherited bar values cap too: a pill bar (cornerRadius 999) must not round the bezel opening into a capsule
        return Math.max(0, Math.min(28, value === undefined ? inherited : BarGeometry.numberOr(value, inherited)))
    }
    function bezelEffectiveChamfer(iw, ih) { return Math.min(28, bezelInnerChamfer, Math.max(0, Math.min(iw, ih)) * 0.2) }
    function bezelEffectiveRadius(iw, ih) { return bezelEffectiveChamfer(iw, ih) > 0 ? 0 : Math.min(28, bezelInnerRadius, Math.max(0, Math.min(iw, ih)) * 0.2) }
    function bezelCornerInset(iw, ih) { return Math.max(bezelEffectiveChamfer(iw, ih) / 2, bezelEffectiveRadius(iw, ih) * (1 - Math.SQRT1_2)) }
    function bezelFocusInsets(iw, ih) {
        if (bezelWidth <= 0) return { top: 2, right: 2, bottom: 2, left: 2 }
        const c = bezelCornerInset(iw, ih), s = bezelHairlineClearance, side = bezelWidth + c + s
        return { top: Math.max(bezelCutTop, bezelRimTop + c) + s, right: side,
                 bottom: Math.max(bezelCutBottom, bezelRimBottom + c) + s, left: side }
    }
    // notches the merged bars draw (DynamicBar.baseNotches); the bezel extrudes them out of its cutout rim
    readonly property var bezelTopNotches: frameModeOf("top") === "fused" ? barNotches("top").filter(n => n.edge === "bottom") : []
    readonly property var bezelBottomNotches: frameModeOf("bottom") === "fused" ? barNotches("bottom") : []
    readonly property real bezelTopNotchDepth: bezelTopNotches.reduce((m, n) => n.width > 0 ? Math.max(m, n.depth) : m, 0)
    readonly property real bezelBottomNotchDepth: bezelBottomNotches.reduce((m, n) => n.width > 0 ? Math.max(m, n.depth) : m, 0)
    // The merged rim follows the painted body. Its cut additionally clears the base bays.
    readonly property real bezelRimTop: bezelRim("top")
    readonly property real bezelRimBottom: bezelRim("bottom")
    readonly property real bezelCutTop: bezelRimTop + Math.max(bezelTopNotchDepth, frameTabRestDepth("top"))
    readonly property real bezelCutBottom: bezelRimBottom + Math.max(bezelBottomNotchDepth, frameTabRestDepth("bottom"))
    function bezelRim(id) {
        const mode = frameModeOf(id), metrics = BarGeometry.metrics(bar(id), id === "bottom", {}, barInFrame(id))
        return BarGeometry.rimFor(mode, metrics.active, metrics.height, bezelEdges.height)
    }
    function barNotches(id) {
        const cfg = bar(id), bottom = id === "bottom"
        return BarGeometry.notches(cfg, bottom, BarGeometry.metrics(cfg, bottom, {}, barInFrame(id)))
    }
    function barExclusiveExtent(id, outputName) {
        const cfg = bar(id)
        if (barInFrame(id) || cfg.exclusiveZone === false) return 0
        return BarGeometry.extent(cfg, id, BarGeometry.metrics(cfg, id === "bottom", screenProfile(outputName), false), layout.moduleOverrides || {}) + floatRim(id)
    }

    // ── computed reserved bar heights ───────────────────────────────────────────────────────────────
    readonly property real topBarReservedHeight: {
        const b = bar("top")
        if (b.enabled === false) return 0
        const sh = b.shape || "islands"
        const att = barInFrame("top") ? "flush" : (b.attach || (sh === "full" ? "flush" : "floating"))
        const gap = (sh === "full" && att === "flush") ? 0 : (b.gapsOut !== undefined ? Number(b.gapsOut) : 6)
        const topG = att === "flush" ? 0 : gap
        const h = Number(b.height) || 30
        const nd = (att !== "center-flush" && sh === "notch" && b.notches)
                 ? b.notches.reduce((m, n) => Math.max(m, Number(n.depth) || 0), 0) : 0
        return Math.round(topG + h + nd + floatRim("top"))
    }
    readonly property real bottomBarReservedHeight: {
        const b = bar("bottom")
        const metrics = BarGeometry.metrics(b, true, {}, barInFrame("bottom"))
        if (!metrics.active) return 0
        if (metrics.ruler) return frameModeOf("bottom") === "fused" ? bezelRimBottom : metrics.height
        const inset = metrics.attach === "flush" ? 0 : metrics.inset
        const depth = barNotches("bottom").reduce((max, notch) => Math.max(max, notch.depth), 0)
        return Math.round(inset + metrics.height + depth + floatRim("bottom"))
    }
    // ── public API ──────────────────────────────────────────────────────────────────────────────────
    function resolve(barId, moduleKey, key) {
        const mo = (layout.moduleOverrides || {})[moduleKey]
        if (mo && mo[key] !== undefined) return mo[key]
        return barValue(barId, key)
    }
    function barValue(barId, key) { return geometrySlice.barValue(barId, key) }
    function sourceOf(barId, moduleKey, key) {
        const mo = (layout.moduleOverrides || {})[moduleKey]
        if (mo && mo[key] !== undefined) return "module"
        const bp = ((geometry.bars || {})[barId]) || {}
        return bp[key] !== undefined ? "bar" : "global"
    }
    function bar(barId) { return layoutSlice.bar(barId) }
    function screenProfile(outputName) { return layoutSlice.screenProfile(outputName) }

    // returns "" on success or an "ERR: …" string; a rejected write leaves state and state/*.json untouched
    function set(file, path, value) {
        const err = V.checkPath(file, path) || V.checkValue(file, path, value); if (err) return err
        Touched.note(file, path)
        const obj = clone(root[file])
        const parts = path.split(".")
        let o = obj
        for (let i = 0; i < parts.length - 1; i++) {
            if (typeof o[parts[i]] !== "object" || o[parts[i]] === null) o[parts[i]] = {}
            o = o[parts[i]]
        }
        if (value === undefined) { delete o[parts[parts.length - 1]]; H.pruneEmpty(obj, parts) }
        else o[parts[parts.length - 1]] = value
        if (file === "layout") H.normalizeLayout(obj)
        root[file] = obj
        scheduleSave(file); return ""
    }
    function get(file, path) {
        let o = root[file]
        for (const p of path.split(".")) { if (o === undefined || o === null) return undefined; o = o[p] }
        return o
    }
    function setModule(moduleKey, key, value) { return setModuleMany(moduleKey, { [key]: value }) }
    function resetModule(moduleKey, key) { setModule(moduleKey, key, undefined) }
    function setModuleMany(moduleKey, patch) {
        const err = V.checkPatch(patch, String(moduleKey)); if (err) return err
        const L = clone(layout)
        const mo = L.moduleOverrides || (L.moduleOverrides = {})
        const o = mo[moduleKey] || (mo[moduleKey] = {})
        for (const k in patch) {
            if (patch[k] === undefined || patch[k] === null) delete o[k]
            else o[k] = patch[k]
        }
        if (Object.keys(o).length === 0) delete mo[moduleKey]
        layout = L; scheduleSave("layout"); return ""
    }
    function clearModule(moduleKey) {
        const L = clone(layout)
        if (L.moduleOverrides && L.moduleOverrides[moduleKey]) {
            delete L.moduleOverrides[moduleKey]
            layout = L
            scheduleSave("layout")
        }
    }
    function splitAllModules(barId, split) {
        const L = clone(layout)
        const b = (L.bars || {})[barId]
        if (!b) return
        const mo = L.moduleOverrides || (L.moduleOverrides = {})
        if (split && (b.shape === "pill" || b.shape === "notch" || b.shape === "full")) b.shape = "islands"
        for (const sec of ["left", "center", "right"]) {
            for (const k of (b[sec] || [])) {
                const mk = barId + "." + sec + "." + k
                if (split) mo[mk] = Object.assign({}, mo[mk] || {}, { split: true })
                else if (mo[mk]) {
                    delete mo[mk].split; delete mo[mk].attach
                    if (Object.keys(mo[mk]).length === 0) delete mo[mk]
                }
            }
        }
        layout = L
        scheduleSave("layout")
    }

    function isExpanderKey(key) { return key === "expander" || (typeof key === "string" && key.indexOf("expander_") === 0) }
    function addExpander(barId, section) {
        const bid = barId || "top", sec = section || "right"
        const L = clone(layout), b = (L.bars || {})[bid]
        if (!b) return null
        const used = {}
        for (const s of ["left", "center", "right", "top", "bottom"]) for (const k of (b[s] || [])) used[k] = true
        let key = "expander", n = 2
        while (used[key]) { key = "expander_" + n; n++ }
        const dst = (b[sec] || []).slice(); dst.push(key); b[sec] = dst
        const mk = bid + "." + sec + "." + key
        const mo = L.moduleOverrides || (L.moduleOverrides = {})
        mo[mk] = { modules: ["tray"], trigger: "hover+click", direction: sec === "left" ? "right" : "left",
                   openDelayMs: 80, closeDelayMs: 550, glyph: "chevrons", customLabel: "AUX", showCount: true,
                   panelStyle: "inherit", peekOnEvents: [], peekHoldMs: 2600 }
        layout = L; scheduleSave("layout")
        return { key: key, section: sec, moduleKey: mk }
    }
    function toggleExpanderModule(barId, expanderMk, childKey, moveFromBar) {
        if (!expanderMk || !childKey || isExpanderKey(childKey)) return
        const bid = barId || "top", L = clone(layout)
        const mo = L.moduleOverrides || (L.moduleOverrides = {}), ov = mo[expanderMk] || (mo[expanderMk] = {})
        const cur = Array.isArray(ov.modules) ? ov.modules.slice() : []
        const idx = cur.indexOf(childKey)
        if (idx >= 0) cur.splice(idx, 1)
        else {
            cur.push(childKey)
            if (moveFromBar !== false && L.bars && L.bars[bid]) {
                const b = L.bars[bid]
                for (const s of ["left", "center", "right", "top", "bottom"]) if (Array.isArray(b[s])) b[s] = b[s].filter(k => k !== childKey)
                for (const bay of (b.notches || [])) if (Array.isArray(bay.modules)) bay.modules = bay.modules.filter(k => k !== childKey)
                if (b.notchMotion && Array.isArray(b.notchMotion.modules)) b.notchMotion.modules = b.notchMotion.modules.filter(k => k !== childKey)
            }
        }
        ov.modules = cur; layout = L; scheduleSave("layout")
    }
    function toggleNotchModule(barId, childKey, moveFromBar) {
        if (!childKey || isExpanderKey(childKey)) return
        const bid = barId || "top", L = clone(layout), b = (L.bars || {})[bid]
        if (!b) return
        const nm = b.notchMotion || (b.notchMotion = {})
        const cur = Array.isArray(nm.modules) ? nm.modules.slice() : []
        const idx = cur.indexOf(childKey)
        if (idx >= 0) cur.splice(idx, 1)
        else {
            cur.push(childKey)
            if (moveFromBar !== false)
                for (const s of ["left", "center", "right"]) if (Array.isArray(b[s])) b[s] = b[s].filter(k => k !== childKey)
        }
        nm.modules = cur; layout = L; scheduleSave("layout")
    }

    function applyPreset(name) {
        if (!V.isPresetId(name)) return "ERR: invalid preset ID"
        const result = presetFile.load(name)
        if (result.error) return result.error
        applyPresetData(result.preset)
        return "OK"
    }
    function applyPresetData(p) {
        if (p.geometry) {
            const keep = (root.geometry.bezel || {}).lockAcrossPresets === true ? root.clone(root.geometry.bezel) : null
            const prefs = {}
            if (root.geometry.hyprPersist !== undefined) prefs.hyprPersist = root.clone(root.geometry.hyprPersist)
            if (root.geometry.hyprBorder !== undefined) prefs.hyprBorder = root.clone(root.geometry.hyprBorder)
            const g = root.merge(root.defaultGeometry, Object.assign(prefs, { dotVisualizer: root.geometry.dotVisualizer }, p.geometry))
            if (keep) g.bezel = keep
            H.stripRetiredGeometry(g)
            root.geometry = g; root.scheduleSave("geometry")
        }
        if (p.layout) {
            const next = root.merge(root.defaultLayout, p.layout)
            // Layout preferences live outside presets: keep the clock, wallpaper transition and output profiles.
            for (const key of ["clockFormat", "clockTimezone", "wallTransition", "wallTransitionMs", "screenProfiles"])
                if (p.layout[key] === undefined && root.layout[key] !== undefined) next[key] = root.clone(root.layout[key])
            H.normalizeLayout(next); root.layout = next; root.scheduleSave("layout")
        }
        if (p.theme) { root.theme = H.mergePresetTheme(root.defaultTheme, p.theme, root.theme); root.scheduleSave("theme") }
        if (p.hud) { root.hud = root.merge(root.defaultHud, p.hud); root.scheduleSave("hud") }
    }
    // ── factory-default comparison (helpers live in state/StateDiff.js) ───────────────────────────
    function diffCount(file) { const d = SD.defaultsFor(root)[file]; return d === undefined ? 0 : SD.count(root[file], d) }
    function defaultOf(file, path) { return SD.defaultOf(root, file, path) }
    function isDefault(file, path) { return SD.isDefault(root, file, path) }
    function resetValue(file, path) { if (file && path) return set(file, path, defaultOf(file, path)) }
    function resetDomain(file) {
        const def = SD.defaultsFor(root)[file]
        if (def === undefined) return
        root[file] = clone(def)
        scheduleSave(file)
    }

    function resetSafe() {
        theme = defaultTheme; geometry = defaultGeometry; layout = defaultLayout; hud = defaultHud; hypr = defaultHypr
        for (const k of ["hud", "hypr", "theme", "geometry", "layout"]) scheduleSave(k)
    }

    // ── internals ───────────────────────────────────────────────────────────────────────────────────
    function clone(o) { return H.clone(o) }
    function merge(base, over) { return H.merge(base, over) }
    StateParser { id: stateParser }
    function parse(fv, def) { return stateParser.parse(fv, def, root) }

    property var dirty: ({})
    property bool writing: false
    function scheduleSave(file) { const d = Object.assign({}, dirty); d[file] = true; dirty = d; saveTimer.restart() }
    Timer {
        id: saveTimer
        interval: root.saveDebounceMs
        onTriggered: {
            const files = { theme: themeFile, geometry: geometryFile, layout: layoutFile, hud: hudFile, hypr: hyprFile }
            root.writing = true
            for (const f in root.dirty) if (files[f]) files[f].setText(JSON.stringify(Object.assign({ version: root.schemaVersion }, root[f]), null, 2) + "\n")
            root.dirty = ({})
            writeGuard.restart()
        }
    }
    Timer { id: writeGuard; interval: 300; onTriggered: root.writing = false }

    component StateFile: FileView {
        required property string name
        path: root.dir + "/" + name + ".json"
        watchChanges: true; printErrors: false; atomicWrites: true
        onFileChanged: if (!root.writing) reload()
        onSaveFailed: (error) => console.warn("chameleon: failed to save", path, "error", error)
    }
    StateFile { id: themeFile;    name: "theme";    onLoaded: { root.theme = root.parse(this, root.defaultTheme); root.themeLoaded = true } onLoadFailed: { root.theme = root.defaultTheme; root.themeLoaded = true } }
    StateFile { id: geometryFile; name: "geometry"; onLoaded: { const g = root.parse(this, root.defaultGeometry); if (H.stripRetiredGeometry(g)) root.scheduleSave("geometry"); root.geometry = g; root._geometryReady = true } onLoadFailed: { root.geometry = root.defaultGeometry; root._geometryReady = true } }
    StateFile { id: hudFile;      name: "hud";      onLoaded: root.hud = root.parse(this, root.defaultHud);           onLoadFailed: root.hud = root.defaultHud }
    StateFile { id: hyprFile;     name: "hypr";     onLoaded: { root.hypr = root.parse(this, root.defaultHypr); root._hyprReady = true } onLoadFailed: { root.hypr = root.defaultHypr; root._hyprReady = true } }
    StateFile { id: layoutFile;   name: "layout";   onLoaded: { const next = root.parse(this, root.defaultLayout); const migrated = H.normalizeLayout(next); root.layout = next; root.loaded = true; if (migrated) root.scheduleSave("layout") } onLoadFailed: { root.layout = root.defaultLayout; root.loaded = true } }

    PresetLoader { id: presetFile }

}
