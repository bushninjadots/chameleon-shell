pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import "./state"
import "./state/StateHelpers.js" as H

// ShellState — the single source of truth for every setting.
// Composes focused state slices (ThemeState, GeometryState, LayoutState, HudState)
// while preserving the exact public singleton API and 200ms debounced persistence.
Singleton {
    id: root

    readonly property string dir: Quickshell.shellDir + "/state"
    readonly property int saveDebounceMs: 200

    ThemeState    { id: themeSlice }
    GeometryState { id: geometrySlice }
    LayoutState   { id: layoutSlice }
    HudState      { id: hudSlice }

    // ── defaults & live state aliases (100% backwards-compatible) ──────────────────────────────────
    readonly property var defaultTheme:    themeSlice.defaults
    readonly property var defaultGeometry: geometrySlice.defaults
    readonly property var defaultLayout:   layoutSlice.defaults
    readonly property var defaultHud:      hudSlice.defaultHud
    readonly property var defaultDecals:   hudSlice.defaultDecals
    readonly property var defaultRadial:   hudSlice.defaultRadial
    readonly property var defaultHypr:     hudSlice.defaultHypr

    property alias theme:    themeSlice.data
    property alias geometry: geometrySlice.data
    property alias layout:   layoutSlice.data
    property alias hud:      hudSlice.hud
    property alias decals:   hudSlice.decals
    property alias radial:   hudSlice.radial
    property alias hypr:     hudSlice.hypr

    property bool loaded: false

    // ── unified bezel geometry (CHAM-23): one perimeter chassis shared by bezel, bars, arc and gaps ──
    readonly property var bezelCfg: (geometry && geometry.bezel) || ({})
    readonly property real bezelWidth: {
        const b = bezelCfg
        if (b.enabled !== true || !b.mode || b.mode === "off") return 0
        if (b.width !== undefined && Number(b.width) > 0) return Math.max(2, Math.min(24, Number(b.width)))
        return b.mode === "hairline" ? 6 : b.mode === "cockpit" ? 18 : 12
    }
    readonly property bool bezelMerged: bezelWidth > 0 && bezelCfg.mergeBarsWithBezel !== false
    readonly property real bezelInnerGap: bezelCfg.innerGap !== undefined ? Math.max(0, Math.min(32, Number(bezelCfg.innerGap))) : 6
    // notches the merged bars draw (DynamicBar.baseNotches); the bezel extrudes them out of its cutout rim
    readonly property var bezelTopNotches: bezelMerged ? barNotches("top") : []
    readonly property var bezelBottomNotches: bezelMerged ? barNotches("bottom") : []
    readonly property real bezelTopNotchDepth: bezelTopNotches.reduce((m, n) => Math.max(m, Number(n.depth) || 0), 0)
    readonly property real bezelBottomNotchDepth: bezelBottomNotches.reduce((m, n) => Math.max(m, Number(n.depth) || 0), 0)
    // rim = straight inner edge of the top/bottom span; cut = rim + deepest notch (what windows must clear)
    readonly property real bezelRimTop: bezelWidth <= 0 ? 0
        : topBarReservedHeight > 0 ? (bezelMerged ? Math.max(bezelWidth, topBarReservedHeight - reservedNotchDepth("top")) : Math.min(bezelWidth, 4)) : bezelWidth
    readonly property real bezelRimBottom: bezelWidth <= 0 ? 0
        : bottomBarReservedHeight > 0 ? (bezelMerged ? Math.max(bezelWidth, bottomBarReservedHeight - reservedNotchDepth("bottom")) : Math.min(bezelWidth, 4)) : bezelWidth
    readonly property real bezelCutTop: bezelRimTop + bezelTopNotchDepth
    readonly property real bezelCutBottom: bezelRimBottom + bezelBottomNotchDepth
    function barNotches(id) {
        const b = bar(id), isB = id === "bottom"
        const notched = isB ? (b.mode === "notched" || (b.mode === "normal" && b.shape === "notch")) : (b.shape === "notch")
        if (b.enabled === false || !notched) return []
        const l = b.notches || []
        return l.length > 0 ? l : [{ edge: isB ? "top" : "bottom", pos: 0.5, width: 260, depth: 24, slope: 24, radius: 0 }]
    }
    // the notch depth already counted inside *BarReservedHeight (from the configured list only)
    function reservedNotchDepth(id) {
        const b = bar(id)
        const notched = id === "bottom" ? (b.mode === "notched" ? "notch" : (b.shape || "islands")) : (b.shape || "islands")
        return (notched === "notch" && b.notches) ? b.notches.reduce((m, n) => Math.max(m, Number(n.depth) || 0), 0) : 0
    }

    // ── computed reserved bar heights ───────────────────────────────────────────────────────────────
    readonly property real topBarReservedHeight: {
        const b = bar("top")
        if (b.enabled === false) return 0
        const sh = b.shape || "islands"
        const att = bezelMerged ? "flush" : (b.attach || (sh === "full" ? "flush" : "floating"))
        const gap = (sh === "full" && att === "flush") ? 0 : (b.gapsOut !== undefined ? Number(b.gapsOut) : 6)
        const topG = att === "flush" ? 0 : gap
        const h = Number(b.height) || 30
        const nd = (att !== "center-flush" && sh === "notch" && b.notches)
                 ? b.notches.reduce((m, n) => Math.max(m, Number(n.depth) || 0), 0) : 0
        return Math.round(topG + h + nd)
    }
    readonly property real bottomBarReservedHeight: {
        const b = bar("bottom")
        const mode = b.mode || "off"
        if (b.enabled === false || mode === "off") return 0
        if (mode === "ruler") return Math.round(Number(b.height) > 0 ? Math.min(28, Number(b.height)) : 22)
        const sh = mode === "dock" ? "full" : mode === "notched" ? "notch" : (b.shape || "islands")
        const att = bezelMerged ? "flush" : (b.attach || (sh === "full" ? "flush" : "floating"))
        const gap = (sh === "full" && att === "flush") ? 0 : (b.gapsOut !== undefined ? Number(b.gapsOut) : 6)
        const botG = att === "flush" ? 0 : gap
        const defH = mode === "dock" ? 36 : 32
        const h = Number(b.height) >= 24 ? Number(b.height) : defH
        const nd = (att !== "center-flush" && sh === "notch" && b.notches)
                 ? b.notches.reduce((m, n) => Math.max(m, Number(n.depth) || 0), 0) : 0
        return Math.round(botG + h + nd)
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

    function set(file, path, value) {
        const obj = clone(root[file])
        const parts = path.split(".")
        let o = obj
        for (let i = 0; i < parts.length - 1; i++) {
            if (typeof o[parts[i]] !== "object" || o[parts[i]] === null) o[parts[i]] = {}
            o = o[parts[i]]
        }
        if (value === undefined) delete o[parts[parts.length - 1]]
        else o[parts[parts.length - 1]] = value
        root[file] = obj
        scheduleSave(file)
    }
    function get(file, path) {
        let o = root[file]
        for (const p of path.split(".")) { if (o === undefined || o === null) return undefined; o = o[p] }
        return o
    }

    function setModule(moduleKey, key, value) { setModuleMany(moduleKey, { [key]: value }) }
    function resetModule(moduleKey, key) { setModule(moduleKey, key, undefined) }
    function setModuleMany(moduleKey, patch) {
        const L = clone(layout)
        const mo = L.moduleOverrides || (L.moduleOverrides = {})
        const o = mo[moduleKey] || (mo[moduleKey] = {})
        for (const k in patch) {
            if (patch[k] === undefined || patch[k] === null) delete o[k]
            else o[k] = patch[k]
        }
        if (Object.keys(o).length === 0) delete mo[moduleKey]
        layout = L
        scheduleSave("layout")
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
        for (const s of ["left", "center", "right"]) for (const k of (b[s] || [])) used[k] = true
        let key = "expander", n = 2
        while (used[key]) { key = "expander_" + n; n++ }
        const dst = (b[sec] || []).slice(); dst.push(key); b[sec] = dst
        const mk = bid + "." + sec + "." + key
        const mo = L.moduleOverrides || (L.moduleOverrides = {})
        mo[mk] = { modules: ["tray", "cpumeter", "memmeter"], trigger: "hover+click", direction: sec === "left" ? "right" : "left",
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
            if (moveFromBar !== false && L.bars && L.bars[bid])
                for (const s of ["left", "center", "right"]) if (Array.isArray(L.bars[bid][s])) L.bars[bid][s] = L.bars[bid][s].filter(k => k !== childKey)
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

    function applyPreset(name) { presetFile.pending = name; presetFile.path = Quickshell.shellDir + "/presets/" + name + ".json"; presetFile.reload() }
    function resetSafe() {
        theme = defaultTheme; geometry = defaultGeometry; layout = defaultLayout; hud = defaultHud; decals = defaultDecals; radial = defaultRadial; hypr = defaultHypr
        for (const k of ["hud", "decals", "radial", "hypr", "theme", "geometry", "layout"]) scheduleSave(k)
    }

    // ── internals ───────────────────────────────────────────────────────────────────────────────────
    function clone(o) { return H.clone(o) }
    function merge(base, over) { return H.merge(base, over) }
    function parse(fv, def) {
        const t = fv.text()
        if (!t || !t.trim()) return def
        try { return merge(def, JSON.parse(t)) } catch (e) {
            console.warn("chameleon: bad JSON in", fv.path, e)
            const backupPath = fv.path + ".bad." + Math.floor(Date.now() / 1000)
            const baseName = fv.path.split("/").pop()
            Quickshell.execDetached(["cp", "-f", fv.path, backupPath])
            Quickshell.execDetached(["notify-send", "-a", "Chameleon", "-u", "critical",
                "Settings file was unreadable",
                "Started " + baseName + " from defaults. The broken copy is " + backupPath])
            return def
        }
    }

    property var dirty: ({})
    property bool writing: false
    function scheduleSave(file) { const d = Object.assign({}, dirty); d[file] = true; dirty = d; saveTimer.restart() }
    Timer {
        id: saveTimer
        interval: root.saveDebounceMs
        onTriggered: {
            const files = { theme: themeFile, geometry: geometryFile, layout: layoutFile, hud: hudFile, decals: decalsFile, radial: radialFile, hypr: hyprFile }
            root.writing = true
            for (const f in root.dirty) if (files[f]) files[f].setText(JSON.stringify(root[f], null, 2) + "\n")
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
    }
    StateFile { id: themeFile;    name: "theme";    onLoaded: root.theme = root.parse(this, root.defaultTheme);       onLoadFailed: root.theme = root.defaultTheme }
    StateFile { id: geometryFile; name: "geometry"; onLoaded: root.geometry = root.parse(this, root.defaultGeometry); onLoadFailed: root.geometry = root.defaultGeometry }
    StateFile { id: hudFile;      name: "hud";      onLoaded: root.hud = root.parse(this, root.defaultHud);           onLoadFailed: root.hud = root.defaultHud }
    StateFile { id: decalsFile;   name: "decals";   onLoaded: root.decals = root.parse(this, root.defaultDecals);     onLoadFailed: root.decals = root.defaultDecals }
    StateFile { id: radialFile;   name: "radial";   onLoaded: root.radial = root.parse(this, root.defaultRadial);     onLoadFailed: root.radial = root.defaultRadial }
    StateFile { id: hyprFile;     name: "hypr";     onLoaded: root.hypr = root.parse(this, root.defaultHypr);         onLoadFailed: root.hypr = root.defaultHypr }
    StateFile { id: layoutFile;   name: "layout";   onLoaded: { root.layout = root.parse(this, root.defaultLayout); root.loaded = true } onLoadFailed: { root.layout = root.defaultLayout; root.loaded = true } }

    FileView {
        id: presetFile
        property string pending: ""
        printErrors: false
        onLoaded: {
            if (!pending) return
            try {
                const p = JSON.parse(text())
                if (p.geometry) {
                    const keep = (root.geometry.bezel || {}).lockAcrossPresets === true ? root.clone(root.geometry.bezel) : null
                    const g = root.merge(root.defaultGeometry, p.geometry)
                    if (keep) g.bezel = keep   // KEEP BEZEL ON PRESET LOAD
                    root.geometry = g; root.scheduleSave("geometry")
                }
                if (p.layout)   { root.layout = root.merge(root.defaultLayout, p.layout);       root.scheduleSave("layout") }
                if (p.theme)    { root.theme = root.merge(root.defaultTheme, p.theme);          root.scheduleSave("theme") }
                if (p.hud)      { root.hud = root.merge(root.defaultHud, p.hud);                root.scheduleSave("hud") }
                if (p.decals)   { root.decals = root.merge(root.defaultDecals, p.decals);       root.scheduleSave("decals") }
            } catch (e) { console.warn("chameleon: bad preset", pending, e) }
            pending = ""
        }
        onLoadFailed: { console.warn("chameleon: preset not found:", pending); pending = "" }
    }
}
