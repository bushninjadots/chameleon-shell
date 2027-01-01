pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import "state/Invariants.js" as Inv
import Quickshell
import Quickshell.Io
import "./state"
import "./state/StateHelpers.js" as H
import "./state/StateValidator.js" as V
import "./state/StateRepair.js" as R
import "../modules/bar/BarGeometry.js" as BarGeometry
import "../modules/PenBar.js" as PenBar
import "../components/Geometry.js" as Geometry
import "../components/BezelFinish.js" as BezelFinish
import "./settings/Touched.js" as Touched
import "./state/StateDiff.js" as SD
import "./state/PresetApply.js" as PA
import "./state/LayoutEdits.js" as LE
import "./state/ModuleStyle.js" as MS
import "./shadow/DeskStyle.js" as DS; import "./hypr/HyprOwned.js" as HO

// ShellState — the single source of truth for every setting.
// Composes focused state slices (ThemeState, GeometryState, LayoutState, HudState)
// while preserving the exact public singleton API and 200ms debounced persistence.
Singleton {
    id: root
    readonly property bool safeMode: Quickshell.env("CHAMELEON_SAFE_MODE") === "1"
    readonly property string dir: Quickshell.shellDir + "/state"
    readonly property int saveDebounceMs: store.saveDebounceMs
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
    function barInFrame(id) { const m = frameModeOf(id); return m === "fused" || m === "tabs" }     function frameModeOf(id) { return BarGeometry.barFrameMode(bar(id), id, bezelCfg, bezelWidth) }
    function floatRim(id) { return BarGeometry.floatOffset(frameModeOf(id), bezelWidth, bezelRim(id)).y }   // CH-A12/FR-02: vertical gap from this edge's own rim
    readonly property bool bezelMerged: barInFrame("top") || barInFrame("bottom")
    function wingDepth(id) { return Math.max(8, BarGeometry.metrics(bar(id), false, {}, true).height - bezelEdges.height) }     // how far a prism wing reaches past the frame
    function frameTabRestDepth(id) { return bezelWidth > 0 && barInFrame(id) && BarGeometry.isWings(bar(id), id) ? wingDepth(id) : bezelWidth > 0 ? BarGeometry.tabRestDepth(bar(id), id, frameModeOf(id), bezelCfg, layout.moduleOverrides || {}) : 0 }
    // the frame's left and right sides: a side bar that is part of the frame makes its side as wide as the bar
    readonly property real bezelLeft: bezelSide("left"); readonly property real bezelRight: bezelSide("right"); readonly property real bezelCutLeft: bezelLeft + bezelSideBay("left"); readonly property real bezelCutRight: bezelRight + bezelSideBay("right")
    function bezelSide(id) { return bezelWidth <= 0 ? 0 : Math.max(bezelWidth, frameModeOf(id) === "fused" ? BarGeometry.railWidth(bar(id)) : 0) } function bezelSideBay(id) { return frameModeOf(id) === "fused" ? BarGeometry.railBay(bar(id)) : 0 }
    readonly property real bezelBarX: bezelWidth > 0 ? bezelWidth + 2 : 0
    readonly property var bezelEdges: BarGeometry.frameEdges(bezelCfg, bezelWidth)   // top/bottom height, window spacing x (sides) / y
    readonly property real bezelInnerGap: bezelEdges.gapX
    readonly property real bezelInnerChamfer: innerCorner("innerChamfer", "chamferSize", 0)
    readonly property real bezelInnerRadius: innerCorner("innerRadius", "cornerRadius", 6)
    readonly property var bezelFinish: resolveBezelFinish(bezelMerged)
    // no border around that part of the desktop, the shadow holds it (shadow/DeskStyle.js). lineless: panels and everything in them
    readonly property bool lineless: !DS.lined(layout.shadows, "panels")
    readonly property bool barLineless: !DS.lined(layout.shadows, "bar"); readonly property bool frameLineless: !DS.lined(layout.shadows, "frame")
    readonly property bool windowLineless: !DS.lined(layout.shadows, "windows")
    readonly property bool widgetLineless: !DS.lined(layout.shadows, "widgets")
    function resolveBezelFinish(attached) { return BezelFinish.bezelFinish(frameLineless ? Object.assign({}, bezelCfg, { border: "none" }) : bezelCfg, !attached ? {} : {
        fill: barValue("top", "fill"), opacity: barValue("top", "opacity"),
        border: barValue("top", "border"), borderSize: barValue("top", "borderSize"), borderColor: barValue("top", "borderColor"),
        accent: barValue("top", "accent")
    }, geometry.global || {}, { width: windowLineWidth }) }
    // the focused window's line: the overlay's stroke, or Hyprland's border when the overlay is off
    readonly property real windowLineWidth: ((geometry.frame || {}).activeFrameMode || (geometry.windowFocus || {}).mode) === "none"
        ? Math.max(1, Number((hypr.decoration || {}).border_size) || 1) : windowFocusStroke
    readonly property real bezelHairlineClearance: bezelFinish.border === "none" || bezelFinish.borderWidth === 1
        ? 1 : Math.ceil((bezelFinish.border === "glow" ? 1 : 0.5) + bezelFinish.borderWidth / 2)
    readonly property real windowFocusPadding: Math.max(0, BarGeometry.numberOr((geometry.windowFocus || {}).padding, 6))
    function focusOuterExtent(borderSize) { return Math.max(windowFocusPadding, Math.max(0, Number(borderSize) || 0)) }   // WF-10: the focus frame's outer edge past the window (stroke draws inward); Hypr gaps and SYS.CFG's hint both use it
    readonly property string windowFrameMode: { const m = (geometry.frame || {}).activeFrameMode || (geometry.windowFocus || {}).mode; return !m || m === "brackets" || m === "clamps" ? "hairline" : m }   // what Settings shows for the focused window's frame
    readonly property real windowFocusStroke: {
        const wf = geometry.windowFocus || {}, fc = geometry.frame || {}
        const mode = fc.activeFrameMode || wf.mode
        const inherited = fc.linkFrameGeometry === false ? BarGeometry.numberOr(fc.frameStrokeWidth, NaN) : NaN
        const fallback = Number.isFinite(inherited) ? inherited : barValue("top", "borderSize") || 1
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
        const c = bezelCornerInset(iw, ih), s = bezelHairlineClearance
        return { top: Math.max(bezelCutTop, bezelRimTop + c) + s, right: Math.max(bezelCutRight, bezelRight + c) + s,
                 bottom: Math.max(bezelCutBottom, bezelRimBottom + c) + s, left: Math.max(bezelCutLeft, bezelLeft + c) + s }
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
        if (barInFrame(id) || cfg.exclusiveZone === false || BarGeometry.hidesAway(cfg)) return 0
        return BarGeometry.extent(cfg, id, BarGeometry.metrics(cfg, id === "bottom", screenProfile(outputName), false), layout.moduleOverrides || {}) + floatRim(id)
    }

    // ── computed reserved bar heights ───────────────────────────────────────────────────────────────
    readonly property real topBarReservedHeight: {
        if (layout.barStyle === "relay") {
            const pb = PenBar.resolve(layout, layout.barStyle)
            return pb.edge === "top" ? Math.round(pb.height + pb.inset) : 0
        }
        const b = bar("top")
        if (b.enabled === false || BarGeometry.hidesAway(b)) return 0
        const sh = b.shape || "islands"
        if (sh === "pill-only") return 0
        const att = barInFrame("top") ? "flush" : (b.attach || (sh === "full" ? "flush" : "floating"))
        const defGap = sh === "cutout" ? 10 : 6
        const gap = (sh === "full" && att === "flush") ? 0 : (b.gapsOut !== undefined ? Number(b.gapsOut) : defGap)
        const topG = att === "flush" ? 0 : gap
        const h = Number(b.height) || (sh === "cutout" ? 36 : 30)
        const nd = (att !== "center-flush" && sh === "notch" && b.notches)
                 ? b.notches.reduce((m, n) => Math.max(m, Number(n.depth) || 0), 0) : 0
        return Math.round(topG + h + nd + floatRim("top"))
    }
    readonly property real bottomBarReservedHeight: {
        const penH = (layout.barStyle === "relay")
            ? (() => { const pb = PenBar.resolve(layout, layout.barStyle); return pb.edge === "bottom" ? Math.round(pb.height + pb.inset) : 0 })()
            : 0
        const b = bar("bottom")
        const metrics = BarGeometry.metrics(b, true, {}, barInFrame("bottom"))
        if (!metrics.active || BarGeometry.hidesAway(b)) return penH
        if (metrics.ruler) return Math.max(penH, frameModeOf("bottom") === "fused" ? bezelRimBottom : metrics.height)
        const inset = metrics.attach === "flush" ? 0 : metrics.inset
        const depth = barNotches("bottom").reduce((max, notch) => Math.max(max, notch.depth), 0)
        return Math.max(penH, Math.round(inset + metrics.height + depth + floatRim("bottom")))
    }
    // ── public API ──────────────────────────────────────────────────────────────────────────────────
    // module → section → bar → global (services/state/ModuleStyle.js)
    function resolve(barId, moduleKey, key) { return MS.value(geometry, layout, barId, moduleKey, key) }
    // the bars have cut corners, not round ones: what a corner piece left on AUTO follows (CornerShapes.kindOf)
    readonly property bool cutCorners: (Number(barValue("top", "chamferSize")) || 0) > 0 && !((Number(barValue("top", "cornerRadius")) || 0) > 0)
    function barValue(barId, key) { return geometrySlice.barValue(barId, key) }    function sourceOf(barId, moduleKey, key) { return MS.source(geometry, layout, barId, moduleKey, key) }
    // a Module style edit: fn(G, L) works on clones and returns { geometry, layout } (what changed); both are validated first
    function editModuleStyle(fn) {
        const next = { geometry: clone(geometry), layout: clone(layout) }, r = fn(next.geometry, next.layout) || {}
        for (const k of ["geometry", "layout"]) if (r[k]) { const e = V.checkDocument(k, next[k], k === "geometry" ? defaultGeometry : defaultLayout); if (e) return e }
        for (const k of ["geometry", "layout"]) if (r[k]) { root[k] = next[k]; scheduleSave(k) }
        return ""
    }
    function bar(barId) { return layoutSlice.bar(barId) }
    function screenProfile(outputName) { return layoutSlice.screenProfile(outputName) }

    // returns "" on success or an "ERR: …" string; a rejected write leaves state and state/*.json untouched
    function set(file, path, value) {
        const err = V.checkPath(file, path) || V.checkValue(file, path, value); if (err) return err
        Touched.note(file, path); if (file === "hypr" && value !== undefined && HO.adds(hypr, path)) { hypr = HO.own(hypr, path); scheduleSave(file) }
        const before = get(file, path)
        if (before === value || (before !== undefined && value !== undefined && typeof value === "object" && JSON.stringify(before) === JSON.stringify(value))) return ""
        const obj = clone(root[file])
        const parts = path.split(".")
        let o = obj
        for (let i = 0; i < parts.length - 1; i++) {
            if (!Object.prototype.hasOwnProperty.call(o, parts[i]) || typeof o[parts[i]] !== "object" || o[parts[i]] === null) o[parts[i]] = {}
            o = o[parts[i]]
        }
        if (value === undefined) { delete o[parts[parts.length - 1]]; H.pruneEmpty(obj, parts) }
        else o[parts[parts.length - 1]] = value
        if (file === "layout") H.normalizeLayout(obj)
        root[file] = obj
        scheduleSave(file); return ""
    }
    function get(file, path) {
        if (V.checkPath(file, path)) return undefined
        return V.lookup(root[file], path)
    }
    function setModule(moduleKey, key, value) { return setModuleMany(moduleKey, { [key]: value }) }
    function resetModule(moduleKey, key) { setModule(moduleKey, key, undefined) }
    // layout edits run on a clone (services/state/LayoutEdits.js); a false result means no change and no save
    function editLayout(fn) { const L = clone(layout), r = fn(L); if (r === false || r === null) return r; layout = L; scheduleSave("layout"); return r }
    function setModuleMany(moduleKey, patch) {
        const err = V.checkPatch(patch, String(moduleKey)); if (err) return err
        editLayout(L => LE.patchModule(L, moduleKey, patch)); return ""
    }
    function setModules(keys, patch, fit) {
        const err = V.checkPatch(patch, "modules"); if (err) return err
        editLayout(L => LE.patchModules(L, keys, patch, fit)); return ""
    }
    function clearModule(moduleKey) { editLayout(L => LE.clearModule(L, moduleKey)) }
    function splitAllModules(barId, split) { editLayout(L => LE.splitAll(L, barId, split)) }
    function isExpanderKey(key) { return LE.isExpanderKey(key) }
    function addExpander(barId, section) { return editLayout(L => LE.addExpander(L, barId || "top", section || "right")) }
    function toggleExpanderModule(barId, expanderMk, childKey, moveFromBar) {
        if (!expanderMk || !childKey || isExpanderKey(childKey)) return
        editLayout(L => LE.toggleExpanderChild(L, barId || "top", expanderMk, childKey, moveFromBar !== false))
    }
    function toggleNotchModule(barId, childKey, moveFromBar) {
        if (!childKey || isExpanderKey(childKey)) return
        editLayout(L => LE.toggleNotchChild(L, barId || "top", childKey, moveFromBar !== false))
    }

    function applyPreset(name) {
        if (!V.isPresetId(name)) return "ERR: invalid preset ID"
        const result = presetFile.load(name)
        if (result.error) return result.error
        if (result.preset.layout) result.preset.layout.look = name   // a whole look, not a colour set alone
        return applyPresetData(result.preset) || "OK"
    }
    // what a preset changes is computed in services/state/PresetApply.js; this assigns and saves it
    function applyPresetData(p) {
        if (!p || typeof p !== "object" || Array.isArray(p)) return "ERR: invalid preset"
        const defs = { geometry: defaultGeometry, layout: defaultLayout, theme: defaultTheme, hud: defaultHud, hypr: defaultHypr }
        p = clone(p)
        for (const k of Object.keys(defs)) if (p[k] !== undefined) {
            R.migrateRetired(k, p[k])
            const error = V.checkDocument(k, p[k], defs[k]); if (error) return error
        }
        const unknown = PA.unknownHyprKeys(p.hypr)
        if (unknown.length) console.warn("chameleon: preset window options not allowed, skipped:", unknown.join(", "))
        const next = PA.apply(p, { geometry: geometry, layout: layout, theme: theme, hud: hud, hypr: hypr },
                              { geometry: defaultGeometry, layout: defaultLayout, theme: defaultTheme, hud: defaultHud, hypr: defaultHypr })
        // All candidate domains must pass before any is applied.
        for (const k of Object.keys(next)) {
            const error = V.checkDocument(k, next[k], defs[k]); if (error) return error
        }
        const candidate = Object.assign({ geometry: geometry, layout: layout, theme: theme, hud: hud, hypr: hypr }, next)
        const fatal = Inv.fatal(Inv.check(candidate))
        if (fatal.length) return "ERR: " + fatal.map(Inv.line).join("; ")
        for (const k of ["geometry", "layout", "theme", "hud", "hypr"]) if (next[k]) { root[k] = next[k]; scheduleSave(k) }
        return ""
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

    // ── SYS.CFG session undo (state/EditSession.qml + EditJournal.js) ───────────────────────────────
    EditSession { id: editSession; host: root }
    readonly property bool sessionActive: editSession.active
    readonly property int sessionChanges: editSession.count
    function beginEditSession() { editSession.begin() }
    function endEditSession() { editSession.end() }
    function revertSession() { return editSession.revert() }
    readonly property int undoCount: editSession.undoCount; readonly property int redoCount: editSession.redoCount
    readonly property alias edits: editSession
    property string historyStatus: ""
    function stepHistory(reverse, n) {
        const error = editSession.step(reverse, n)
        historyStatus = error || (reverse ? qsTr("Undone") : qsTr("Redone"))
    }
    function applyHistoryDomain(file, value) {
        if (safeMode || !allDomainsReady || V.files.indexOf(file) < 0) return "ERR: history unavailable"
        const defs = SD.defaultsFor(root)
        const err = V.checkDocument(file, value, defs[file])
        if (err) return err
        const candidate = { theme: theme, geometry: geometry, layout: layout, hud: hud, hypr: hypr }
        candidate[file] = value
        const fatal = Inv.fatal(Inv.check(candidate))
        if (fatal.length) return "ERR: " + fatal.map(Inv.line).join("; ")
        root[file] = value
        scheduleSave(file)
        return ""
    }
    // a write from outside the editor (IPC): applied like set(), never undone by REVERT SESSION
    function setExternal(file, path, value) { editSession.external = true; try { return set(file, path, value) } finally { editSession.external = false } }
    // the IPC write path: type-check against the file's defaults, then write; never throws into the log
    function setFromIpc(file, path, value) {
        const defs = ({ layout: defaultLayout, geometry: defaultGeometry, theme: defaultTheme, hud: defaultHud, hypr: defaultHypr })[file]
        const typeErr = value === undefined || !defs ? "" : V.checkIpcType(defs, path, value)
        if (typeErr) return typeErr
        try { return setExternal(file, path, value) || "OK" } catch (e) { return "ERR: " + e }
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
    function publishLoaded(file, value) {
        if (JSON.stringify(root[file]) === JSON.stringify(value)) return
        const externalBefore = editSession.external
        editSession.external = true
        try { root[file] = value; editGeneration++ } finally { editSession.external = externalBefore }
    }
    function restoreDomains(doc, expectedGeneration, repair) { return setupTransfer.restoreDomains(doc, expectedGeneration, repair === true) }

    // disk side (state/StateStore.qml): five FileViews, 200ms debounced atomic writes, retries
    StateStore { id: store; host: root }
    property int editGeneration: 0
    readonly property var saveErrors: store.saveErrors
    readonly property bool pendingWrites: store.pendingWrites
    readonly property bool writing: store.writing
    readonly property bool allDomainsReady: themeLoaded && loaded && _geometryReady && _hyprReady && store.hudReady
    function scheduleSave(file) { store.scheduleSave(file) }
    function retryFailedSaves() { store.retryFailedSaves() }

    Component.onCompleted: if (safeMode) {
        theme = clone(defaultTheme); geometry = clone(defaultGeometry); layout = clone(defaultLayout); hud = clone(defaultHud); hypr = clone(defaultHypr)
        theme.reducedMotion = true
        theme = clone(theme)
        layout = merge(layout, { activityTracking: false, appImageAutoRegister: false })
        loaded = true; themeLoaded = true; _geometryReady = true; _hyprReady = true; store.hudFile.ready = true
    }
    SetupTransfer { id: setupTransfer; host: root }   // IPC chameleon-setup (export / import)
    PresetLoader { id: presetFile }

}
