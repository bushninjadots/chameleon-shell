pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io

// ShellState — the single source of truth for every setting.
//
// Three JSON files in state/ (theme, geometry, layout). Each is deep-merged over the built-in defaults below,
// so a missing or partial file never breaks the shell. CHAM-1 (opencode) writes the default files: they MUST
// use the same shape as these defaults.
//
// Inheritance: Global → Bar profile → Module instance.
//   resolve("top", "top.right.net", "fill")  →  module override ?? bar value ?? global value
//
// UI changes apply in memory at once; disk writes are debounced 200ms (Figma: "SAVE + IPC / 200ms").
Singleton {
    id: root

    readonly property string dir: Quickshell.shellDir + "/state"
    readonly property int saveDebounceMs: 200

    // ── built-in defaults (= the "minimal islands" preset) ──────────────────────────────────────────
    readonly property var defaultTheme: ({
        source: "static",              // "static" | "matugen"
        matugenPath: "~/.cache/matugen/chameleon.json",
        hsl: { hue: 0, saturation: 0, contrast: 0 },
        tokens: {
            chassisBase: "#111214", chassisSurface: "#1C1E22", chassisElevated: "#25282E",
            strokeHairline: "#38E5E5E5", textPrimary: "#F2F2F0", textMuted: "#7A7E85",
            accentSignal: "#FF4D29", accentNominal: "#B8FF2C", accentWarning: "#FFB800"
        }
    })
    readonly property var defaultGeometry: ({
        global: {
            fill: "solid",             // solid | glass | none
            border: "hairline",        // hairline | double-bevel | brackets | none
            cornerRadius: 4,           // px, clamped to min(value, w/2, h/2)
            chamferSize: 0,            // px, 0 = no cut
            chamferAngle: 45,          // degrees, 15–75
            borderSize: 1,
            opacity: 0.92,
            density: "compact",        // icon | compact | full
            blur: 16,
            visStyle: "strands",       // audio visualiser: waves bars mirror strands led spikes dots scope
            visColour: "gradient"      // gradient | accent | mono
        },
        bars: { top: {}, bottom: {} }, // bar-profile overrides of `global`
        windowFocus: { mode: "hairline", padding: 12 }, // legacy mirror of frame.activeFrameMode
        frame: {
            activeFrameMode: "brackets",    // none | brackets | hairline | double-bevel | stepped
            unfocusedFrameMode: "ticks",    // none | hairline | ticks
            linkFrameGeometry: true,        // inherit cornerRadius / chamferSize / chamferAngle / borderSize from global
            frameChamfer: 8,
            frameRadius: 0,
            frameStrokeWidth: 2,
            bracketLength: 16,
            showFrameTab: true,
            frameTabStyle: "clipped",       // clipped | minimal | pill
            showFrameCoords: true
        },
        hudLayout: "overlay",               // overlay | docked-perimeter
        bezel: {
            enabled: false,
            mode: "off",                    // off | hairline | solid | cockpit
            width: 10,                      // 0..24 px
            innerRadius: 10,                // 0..28 px
            innerChamfer: 0,                // 0..28 px
            vernierTicks: true
        },
        cornerArc: {
            enabled: true,
            corner: "bottom-right",         // bottom-right | bottom-left | top-right | top-left
            mode: "hover-peek",             // docked | hover-peek | pinned
            defaultFace: "composite"        // composite | chrono | vinyl | calendar | notifications
        }
    })
    readonly property var defaultLayout: ({
        bars: {
            top: {
                enabled: true,
                edge: "top",
                mode: "normal",
                shape: "islands",      // frameless | islands | pill | notch | full
                height: 30,
                gapsOut: 6,            // inset from screen edges (islands / pill / notch)
                islandGap: 8,
                exclusiveZone: true,
                notches: [],           // [{ edge:"bottom", pos:0.5, width:300, depth:28, slope:28, radius:0 }]
                left: ["workspaces"],
                center: ["clock"],
                right: ["net", "volume"],
                unused: ["sysstatus", "cpumem", "settings"],
                reveal: {
                    mode: "all",             // all | center | left | right | center-left | center-right | edges
                    trigger: "pinned",       // pinned | module | edge
                    triggerModule: "clock",
                    origin: "center",        // center | edge | slide-y
                    openDelayMs: 60,
                    closeDelayMs: 650,
                    clickPin: true,
                    peekOnEvents: []         // notifications | volume | music | workspace
                },
                notchMotion: {
                    behavior: "static",      // static | fold-in | extend | fold-away
                    trigger: "hover+click",  // hover | click | hover+click | event
                    openDelayMs: 60,
                    closeDelayMs: 650,
                    extendDepth: 22,
                    extendWidth: 140,
                    modules: [],
                    peekOnEvents: ["notifications", "volume", "music"],
                    peekHoldMs: 3000
                }
            },
            bottom: {
                enabled: true,
                edge: "bottom",
                mode: "off",           // off | ruler | islands | dock | notched
                shape: "islands",
                attach: "flush",       // floating | flush | center-flush
                height: 22,
                gapsOut: 6,
                islandGap: 8,
                exclusiveZone: true,
                notches: [
                    { edge: "top", pos: 0.5, width: 260, depth: 12, slope: 12, radius: 0 }
                ],
                left: ["sysstatus"],
                center: ["visualizer"],
                right: ["cpumeter", "memmeter", "barcode"],
                reveal: {
                    mode: "all",
                    trigger: "pinned",
                    triggerModule: "visualizer",
                    origin: "center",
                    openDelayMs: 60,
                    closeDelayMs: 650,
                    clickPin: true,
                    peekOnEvents: []
                },
                notchMotion: {
                    behavior: "static",
                    trigger: "hover+click",
                    openDelayMs: 60,
                    closeDelayMs: 650,
                    extendDepth: 20,
                    extendWidth: 140,
                    modules: [],
                    peekOnEvents: ["notifications", "volume", "music"],
                    peekHoldMs: 3000
                }
            }
        },
        moduleOverrides: {},           // { "top.right.net": { fill:"glass", border:"brackets", chamferSize:12, shapeOverride:"parallelogram" } }
        screenProfiles: {},            // { "DP-1": { barShape: "islands", decals: false, hudEnabled: false } }
        weather: { city: "TARRAGONA", lat: 41.1189, lon: 1.2445 }
    })
    readonly property var defaultDecals: ({
        showGrid: true,
        showCrosshairs: true,
        showTopLeft: true,
        showTopRight: true,
        showBottomLeft: true,
        showBottomRight: true,
        showRuler: true,
        stampStyle: "code128",         // code128 | datamatrix | serial-tag | reticle | custom-text
        customLabel: "CHAMELEON // 01",
        scale: 1.0,
        offsets: {
            topLeft: { dx: 0, dy: 0 },
            topRight: { dx: 0, dy: 0 },
            bottomLeft: { dx: 0, dy: 0 },
            bottomRight: { dx: 0, dy: 0 }
        }
    })

    readonly property var defaultRadial: ({
        slots: {
            leftFan: "projects-github",
            rightActions: "quick-settings",
            bottomArcs: "music",
            bottomRightGraph: "wallpapers-theme"
        },
        activeQuadrant: 0,
        visualizer360: true,
        showGrid: true,
        scale: 1.0,
        thickness: 1.5,
        backdropOpacity: 0.88,
        dislocationPx: 32,
        repos: [
            { slug: "bushninjadots/chameleon-shell", path: "~/.config/quickshell/chameleon" },
            { slug: "bushninjadots/geo-lidar", path: "~/Projects/geo-lidar" }
        ],
        folders: [
            { name: "Projects", path: "~/Projects" },
            { name: "Chameleon", path: "~/.config/quickshell/chameleon" },
            { name: "Wallpapers", path: "~/Pictures/Wallpapers" },
            { name: "Downloads", path: "~/Downloads" }
        ]
    })

    readonly property var defaultHypr: ({
        layout: "dwindle",                      // scrolling | dwindle | master
        scrolling: {
            direction: "right",                 // right | left | down | up
            column_width: 0.65,
            fullscreen_on_one_column: true,
            focus_fit_method: 0,                // 0 center | 1 fit
            follow_focus: true,
            wrap_focus: true,
            explicit_column_widths: "0.333, 0.5, 0.667, 1.0"
        },
        dwindle: {
            pseudotile: true,
            preserve_split: true
        },
        master: {
            mfact: 0.55,
            orientation: "left"
        },
        decoration: {
            gaps_in: 6,
            gaps_out: 12,
            border_size: 1,
            rounding: 4,
            active_opacity: 1.0,
            inactive_opacity: 0.94,
            dim_inactive: false,
            dim_strength: 0.12,
            blur_enabled: true,
            blur_size: 6,
            blur_passes: 2,
            shadow_enabled: true
        },
        animations: {
            enabled: true,
            speed: 1.0
        },
        vrr: 0,
        workspaceLayouts: {}
    })

    // ── live state (merged) ─────────────────────────────────────────────────────────────────────────
    property var theme: defaultTheme
    property var geometry: defaultGeometry
    property var layout: defaultLayout
    property var hud: defaultHud
    property var decals: defaultDecals
    property var radial: defaultRadial
    property var hypr: defaultHypr

    // ── computed reserved bar heights (used by WallpaperSwitcher, Drawers, Decals, HUD, Customizer) ──
    readonly property real topBarReservedHeight: {
        const b = bar("top")
        if (b.enabled === false) return 0
        const sh = b.shape || "islands"
        const att = b.attach || (sh === "full" ? "flush" : "floating")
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
        const att = b.attach || (sh === "full" ? "flush" : "floating")
        const gap = (sh === "full" && att === "flush") ? 0 : (b.gapsOut !== undefined ? Number(b.gapsOut) : 6)
        const botG = att === "flush" ? 0 : gap
        const defH = mode === "dock" ? 36 : 32
        const h = Number(b.height) >= 24 ? Number(b.height) : defH
        const nd = (att !== "center-flush" && sh === "notch" && b.notches)
                 ? b.notches.reduce((m, n) => Math.max(m, Number(n.depth) || 0), 0) : 0
        return Math.round(botG + h + nd)
    }

    // HUD frame widgets (state/hud.json). Positions in px from the screen's top-left; style = HudFrame frameStyle.
    readonly property var defaultHud: ({
        multiWindow: false,           // frame every window on the workspace, not just the focused one
        frames: {
            sys_diag:         { visible: false, x: 64,   y: 140, style: "cockpit" },
            net_link:         { visible: false, x: 64,   y: 420, style: "double-bevel" },
            audio_spec:       { visible: false, x: 1500, y: 140, style: "brackets" },
            optical_gauge:    { visible: false, x: 1500, y: 420, style: "cockpit" },
            workspace_matrix: { visible: false, x: 1500, y: 700, style: "hairline" }
        }
    })
    property bool loaded: false

    // ── public API ──────────────────────────────────────────────────────────────────────────────────

    // Value of `key` for a module instance, walking module → bar → global.
    function resolve(barId, moduleKey, key) {
        const mo = (layout.moduleOverrides || {})[moduleKey]
        if (mo && mo[key] !== undefined) return mo[key]
        return barValue(barId, key)
    }
    function barValue(barId, key) {
        const bp = ((geometry.bars || {})[barId]) || {}
        if (bp[key] !== undefined) return bp[key]
        return (geometry.global || {})[key]
    }
    // Which tier a module's value comes from: "module" | "bar" | "global" (for the ↺ indicator).
    function sourceOf(barId, moduleKey, key) {
        const mo = (layout.moduleOverrides || {})[moduleKey]
        if (mo && mo[key] !== undefined) return "module"
        const bp = ((geometry.bars || {})[barId]) || {}
        return bp[key] !== undefined ? "bar" : "global"
    }
    function bar(barId) { return (layout.bars || {})[barId] || {} }
    function screenProfile(outputName) { return (outputName && layout.screenProfiles && layout.screenProfiles[outputName]) || ({}) }

    // set("geometry", "global.cornerRadius", 12) — dotted path, creates objects as needed.
    // value === undefined removes the key (used by ↺ reset).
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
    // moduleKey contains dots ("top.right.net"), so it is one key, never a path.
    function setModule(moduleKey, key, value) {
        const L = clone(layout)
        const mo = L.moduleOverrides || (L.moduleOverrides = {})
        const o = mo[moduleKey] || (mo[moduleKey] = {})
        if (value === undefined) delete o[key]; else o[key] = value
        if (Object.keys(o).length === 0) delete mo[moduleKey]
        layout = L
        scheduleSave("layout")
    }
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
                if (split) {
                    mo[mk] = Object.assign({}, mo[mk] || {}, { split: true })
                } else if (mo[mk]) {
                    delete mo[mk].split
                    delete mo[mk].attach
                    if (Object.keys(mo[mk]).length === 0) delete mo[mk]
                }
            }
        }
        layout = L
        scheduleSave("layout")
    }

    function isExpanderKey(key) {
        return key === "expander" || (typeof key === "string" && key.indexOf("expander_") === 0)
    }

    function addExpander(barId, section) {
        const bid = barId || "top"
        const sec = section || "right"
        const L = clone(layout)
        const b = (L.bars || {})[bid]
        if (!b) return null
        const used = {}
        for (const s of ["left", "center", "right"]) {
            for (const k of (b[s] || [])) used[k] = true
        }
        let key = "expander"
        let n = 2
        while (used[key]) { key = "expander_" + n; n++ }
        const dst = (b[sec] || []).slice()
        dst.push(key)
        b[sec] = dst
        const mk = bid + "." + sec + "." + key
        const mo = L.moduleOverrides || (L.moduleOverrides = {})
        mo[mk] = {
            modules: ["tray", "cpumeter", "memmeter"],
            trigger: "hover+click",
            direction: sec === "left" ? "right" : "left",
            openDelayMs: 80,
            closeDelayMs: 550,
            glyph: "chevrons",
            customLabel: "AUX",
            showCount: true,
            panelStyle: "inherit",
            peekOnEvents: [],
            peekHoldMs: 2600
        }
        layout = L
        scheduleSave("layout")
        return { key: key, section: sec, moduleKey: mk }
    }

    function toggleExpanderModule(barId, expanderMk, childKey, moveFromBar) {
        if (!expanderMk || !childKey || isExpanderKey(childKey)) return
        const bid = barId || "top"
        const L = clone(layout)
        const mo = L.moduleOverrides || (L.moduleOverrides = {})
        const ov = mo[expanderMk] || (mo[expanderMk] = {})
        const cur = Array.isArray(ov.modules) ? ov.modules.slice() : []
        const idx = cur.indexOf(childKey)
        if (idx >= 0) {
            cur.splice(idx, 1)
        } else {
            cur.push(childKey)
            if (moveFromBar !== false && L.bars && L.bars[bid]) {
                for (const s of ["left", "center", "right"]) {
                    if (Array.isArray(L.bars[bid][s]))
                        L.bars[bid][s] = L.bars[bid][s].filter(k => k !== childKey)
                }
            }
        }
        ov.modules = cur
        layout = L
        scheduleSave("layout")
    }

    function toggleNotchModule(barId, childKey, moveFromBar) {
        if (!childKey || isExpanderKey(childKey)) return
        const bid = barId || "top"
        const L = clone(layout)
        const b = (L.bars || {})[bid]
        if (!b) return
        const nm = b.notchMotion || (b.notchMotion = {})
        const cur = Array.isArray(nm.modules) ? nm.modules.slice() : []
        const idx = cur.indexOf(childKey)
        if (idx >= 0) {
            cur.splice(idx, 1)
        } else {
            cur.push(childKey)
            if (moveFromBar !== false) {
                for (const s of ["left", "center", "right"]) {
                    if (Array.isArray(b[s]))
                        b[s] = b[s].filter(k => k !== childKey)
                }
            }
        }
        nm.modules = cur
        layout = L
        scheduleSave("layout")
    }

    // Replace geometry + layout (+ theme if present) from presets/<name>.json, merged over defaults.
    function applyPreset(name) { presetFile.pending = name; presetFile.path = Quickshell.shellDir + "/presets/" + name + ".json"; presetFile.reload() }

    // Guaranteed visible fallback (panic recovery).
    function resetSafe() {
        theme = defaultTheme; geometry = defaultGeometry; layout = defaultLayout; hud = defaultHud; decals = defaultDecals; radial = defaultRadial; hypr = defaultHypr
        scheduleSave("hud"); scheduleSave("decals"); scheduleSave("radial"); scheduleSave("hypr")
        scheduleSave("theme"); scheduleSave("geometry"); scheduleSave("layout")
    }

    // ── internals ───────────────────────────────────────────────────────────────────────────────────
    function clone(o) { return JSON.parse(JSON.stringify(o)) }
    function merge(base, over) {
        if (over === null || typeof over !== "object" || Array.isArray(over)) return over === undefined ? clone(base) : over
        const out = (base && typeof base === "object" && !Array.isArray(base)) ? clone(base) : {}
        for (const k in over) out[k] = (k in out) ? merge(out[k], over[k]) : over[k]
        return out
    }
    function parse(fv, def) {
        const t = fv.text()
        if (!t || !t.trim()) return def
        try { return merge(def, JSON.parse(t)) } catch (e) {
            // keep the broken file before the next save overwrites it with defaults, and say so
            console.warn("chameleon: bad JSON in", fv.path, e)
            Quickshell.execDetached(["sh", "-c",
                'b="$1.bad.$(date +%s)"; cp -f "$1" "$b" && notify-send -a Chameleon -u critical "Settings file was unreadable" "Started $(basename "$1") from defaults. The broken copy is $b"',
                "sh", fv.path])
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
    Timer { id: writeGuard; interval: 300; onTriggered: root.writing = false }   // ignore our own change events

    component StateFile: FileView {
        required property string name
        path: root.dir + "/" + name + ".json"
        watchChanges: true
        printErrors: false
        atomicWrites: true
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
                if (p.geometry) { root.geometry = root.merge(root.defaultGeometry, p.geometry); root.scheduleSave("geometry") }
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
