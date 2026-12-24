.pragma library

// WallViewSchema — modes, defaults, context controls, premade presets & skwd-wall-v2 importer.

var MODES = ["darkroom", "slices", "depth", "hex", "wall", "sandy", "hand", "collection"]

var MODE_META = {
    darkroom:   { label: "Preview", hint: "One big picture, with the rest in a strip below" },
    slices:     { label: "Slices",  hint: "Thin slanted slices; the picked one opens wide" },
    depth:      { label: "Stack",   hint: "Cards one behind the other, the picked one in front" },
    hex:        { label: "Shapes",  hint: "Small tiles cut as hexagons, diamonds or triangles" },
    wall:       { label: "Grid",    hint: "Many pictures at once, in rows" },
    sandy:      { label: "Ribbon",  hint: "A curved row of tall cards" },
    hand:       { label: "Fan",     hint: "Held like a hand of playing cards" },
    collection: { label: "Groups",  hint: "One pile per folder or per color; open a pile to see inside" }
}

var DEFAULTS = {
    slices:     { visibleCount: 9, sliceWidth: 88, expandedWidth: 460, sliceHeight: 420, spacing: 10, skew: 14, cornerRadius: 8 },
    depth:      { count: 9, cardWidth: 440, cardHeight: 280, spacing: 135, falloff: 0.78, skew: 18, cornerStyle: "chamfer", cornerRadius: 12 },
    hex:        { hexShape: "hexagon", cols: 7, rows: 3, hexRadius: 104, gap: 10, curve: "flat", lens: true, lensRadius: 190, twist: 0 },
    wall:       { gridLayout: "uniform", cols: 5, rows: 3, gap: 12, stagger: 0.5, cornerRadius: 8, cylinderBend: 0.22, flowWave: 0.12, selectedScale: 1.08 },
    sandy:      { count: 11, sliceWidth: 165, sliceHeight: 330, spacing: 96, arc: 0.55, waist: 0.35, fan: 14, twist: 0.35 },
    hand:       { count: 9, cardWidth: 270, cardHeight: 360, spread: 88, arch: 72, fanAngle: 34, handCut: "straight", cornerRadius: 10 },
    collection: { groupBy: "folder", cardSize: 210, spacing: 26, tilt: 7, cornerRadius: 10 }
}

var CONTROLS = {
    slices: [
        { key: "visibleCount", label: "Pictures shown", kind: "slider", min: 5, max: 13, step: 2 },
        { key: "sliceWidth", label: "Slice width", kind: "slider", min: 48, max: 160, step: 4, unit: "px" },
        { key: "expandedWidth", label: "Picked width", kind: "slider", min: 280, max: 680, step: 10, unit: "px" },
        { key: "sliceHeight", label: "Height", kind: "slider", min: 240, max: 540, step: 10, unit: "px" },
        { key: "spacing", label: "Gap", kind: "slider", min: 2, max: 28, step: 2, unit: "px" },
        { key: "skew", label: "Slant", kind: "slider", min: -36, max: 36, step: 2, unit: "px" },
        { key: "cornerRadius", label: "Rounded corners", kind: "slider", min: 0, max: 24, step: 2, unit: "px" }
    ],
    depth: [
        { key: "count", label: "Pictures shown", kind: "slider", min: 5, max: 13, step: 2 },
        { key: "cardWidth", label: "Card width", kind: "slider", min: 260, max: 640, step: 10, unit: "px" },
        { key: "cardHeight", label: "Card height", kind: "slider", min: 180, max: 420, step: 10, unit: "px" },
        { key: "spacing", label: "Spacing", kind: "slider", min: 70, max: 240, step: 5, unit: "px" },
        { key: "falloff", label: "Shrink with distance", kind: "slider", min: 0.55, max: 0.94, step: 0.02 },
        { key: "skew", label: "Turn", kind: "slider", min: 0, max: 42, step: 2, unit: "°" },
        { key: "cornerStyle", label: "Corners", kind: "pick", options: [{ v: "round", t: "Round" }, { v: "chamfer", t: "Cut" }] },
        { key: "cornerRadius", label: "Rounded corners", kind: "slider", min: 0, max: 28, step: 2, unit: "px" }
    ],
    hex: [
        { key: "hexShape", label: "Shape", kind: "pick", options: [{ v: "hexagon", t: "Hexagon" }, { v: "diamond", t: "Diamond" }, { v: "rhombus", t: "Rhombus" }, { v: "triangle", t: "Triangle" }] },
        { key: "curve", label: "Curve", kind: "pick", options: [{ v: "flat", t: "Flat" }, { v: "arc", t: "Arc" }, { v: "wave", t: "Wave" }, { v: "s", t: "S-bend" }, { v: "cylinder", t: "Cylinder" }] },
        { key: "cols", label: "Columns", kind: "slider", min: 4, max: 11, step: 1 },
        { key: "rows", label: "Rows", kind: "slider", min: 2, max: 5, step: 1 },
        { key: "hexRadius", label: "Tile size", kind: "slider", min: 64, max: 165, step: 4, unit: "px" },
        { key: "gap", label: "Gap", kind: "slider", min: 2, max: 28, step: 2, unit: "px" },
        { key: "lens", label: "Grow near pointer", kind: "pick", options: [{ v: true, t: "On" }, { v: false, t: "Off" }] },
        { key: "lensRadius", label: "Pointer reach", kind: "slider", min: 100, max: 320, step: 10, unit: "px" },
        { key: "twist", label: "Twist", kind: "slider", min: -16, max: 16, step: 1, unit: "°" }
    ],
    wall: [
        { key: "gridLayout", label: "Layout", kind: "pick", options: [{ v: "uniform", t: "Uniform" }, { v: "brick", t: "Brick" }, { v: "masonry", t: "Masonry" }, { v: "justified", t: "Justified" }, { v: "editorial", t: "Magazine" }, { v: "cylinder", t: "Cylinder" }] },
        { key: "cols", label: "Columns", kind: "slider", min: 3, max: 8, step: 1 },
        { key: "rows", label: "Rows", kind: "slider", min: 2, max: 5, step: 1 },
        { key: "gap", label: "Gap", kind: "slider", min: 4, max: 30, step: 2, unit: "px" },
        { key: "stagger", label: "Row offset", kind: "slider", min: 0.1, max: 1.0, step: 0.05 },
        { key: "cornerRadius", label: "Rounded corners", kind: "slider", min: 0, max: 24, step: 2, unit: "px" },
        { key: "cylinderBend", label: "Bend", kind: "slider", min: -0.75, max: 0.75, step: 0.05 },
        { key: "flowWave", label: "Wave", kind: "slider", min: 0, max: 0.5, step: 0.04 },
        { key: "selectedScale", label: "Picked size", kind: "slider", min: 1.0, max: 1.24, step: 0.02 }
    ],
    sandy: [
        { key: "count", label: "Pictures shown", kind: "slider", min: 5, max: 15, step: 2 },
        { key: "sliceWidth", label: "Slice width", kind: "slider", min: 90, max: 260, step: 5, unit: "px" },
        { key: "sliceHeight", label: "Height", kind: "slider", min: 200, max: 460, step: 10, unit: "px" },
        { key: "spacing", label: "Spacing", kind: "slider", min: 56, max: 170, step: 4, unit: "px" },
        { key: "arc", label: "Arc", kind: "slider", min: 0, max: 1.2, step: 0.05 },
        { key: "waist", label: "Narrow the ends", kind: "slider", min: 0, max: 0.65, step: 0.05 },
        { key: "fan", label: "Fan out", kind: "slider", min: 0, max: 32, step: 2, unit: "°" },
        { key: "twist", label: "Twist", kind: "slider", min: -1.0, max: 1.0, step: 0.05 }
    ],
    hand: [
        { key: "handCut", label: "Card edge", kind: "pick", options: [{ v: "straight", t: "Straight" }, { v: "slant", t: "Slant" }, { v: "steep", t: "Steep" }] },
        { key: "count", label: "Pictures shown", kind: "slider", min: 5, max: 13, step: 2 },
        { key: "cardWidth", label: "Card width", kind: "slider", min: 180, max: 380, step: 10, unit: "px" },
        { key: "cardHeight", label: "Card height", kind: "slider", min: 220, max: 480, step: 10, unit: "px" },
        { key: "spread", label: "Spacing", kind: "slider", min: 48, max: 160, step: 4, unit: "px" },
        { key: "arch", label: "Arch", kind: "slider", min: 10, max: 140, step: 4, unit: "px" },
        { key: "fanAngle", label: "Fan out", kind: "slider", min: 10, max: 60, step: 2, unit: "°" },
        { key: "cornerRadius", label: "Rounded corners", kind: "slider", min: 0, max: 24, step: 2, unit: "px" }
    ],
    collection: [
        { key: "groupBy", label: "Group by", kind: "pick", options: [{ v: "folder", t: "Folder" }, { v: "color", t: "Color" }] },
        { key: "cardSize", label: "Pile size", kind: "slider", min: 150, max: 290, step: 10, unit: "px" },
        { key: "spacing", label: "Gap", kind: "slider", min: 10, max: 52, step: 2, unit: "px" },
        { key: "tilt", label: "Pile spread", kind: "slider", min: 0, max: 18, step: 1, unit: "°" },
        { key: "cornerRadius", label: "Rounded corners", kind: "slider", min: 0, max: 24, step: 2, unit: "px" }
    ]
}

var PREMADES = [
    { id: "classic", label: "Many slices", mode: "slices", values: { visibleCount: 11, sliceWidth: 72, expandedWidth: 480, skew: 16 } },
    { id: "depth", label: "Close stack", mode: "depth", values: { count: 9, spacing: 115, falloff: 0.78, cornerStyle: "chamfer" } },
    { id: "compact-hex", label: "Small hexagons", mode: "hex", values: { hexShape: "hexagon", cols: 9, rows: 3, hexRadius: 80, curve: "flat" } },
    { id: "diamond-arc", label: "Diamond arc", mode: "hex", values: { hexShape: "diamond", cols: 7, rows: 3, hexRadius: 104, curve: "arc" } },
    { id: "tri-wave", label: "Triangle wave", mode: "hex", values: { hexShape: "triangle", cols: 8, rows: 3, hexRadius: 108, curve: "wave" } },
    { id: "gallery", label: "Gallery wall", mode: "wall", values: { gridLayout: "justified", cols: 6, rows: 3, gap: 10 } },
    { id: "editorial", label: "Magazine", mode: "wall", values: { gridLayout: "editorial", cols: 5, rows: 3, stagger: 0.65 } },
    { id: "cylinder", label: "Curved wall", mode: "wall", values: { gridLayout: "cylinder", cols: 6, rows: 3, cylinderBend: 0.55 } },
    { id: "sandy", label: "Deep ribbon", mode: "sandy", values: { count: 11, arc: 0.65, waist: 0.4, twist: 0.45 } },
    { id: "hand-slant", label: "Slanted fan", mode: "hand", values: { count: 9, spread: 96, fanAngle: 38, handCut: "slant" } }
]

// is this ready-made look the one on screen? (every value it sets is the current one)
function premadeActive(p, mode, cfg) {
    if (!p || p.mode !== mode) return false
    const cur = (cfg && cfg[mode]) || {}
    return Object.keys(p.values).every(k => cur[k] === p.values[k])
}

// the options of one "pick" control, for the quick row in the header
function optionsFor(mode, key) {
    const c = (CONTROLS[mode] || []).find(x => x.key === key)
    return c ? c.options : []
}

function clamp(v, lo, hi) { return Math.max(lo, Math.min(hi, v)) }

function wrapIndex(i, n) {
    if (!(n > 0)) return -1
    return ((i % n) + n) % n
}

function cloneObj(o) {
    const out = {}
    if (!o) return out
    for (const k in o) out[k] = o[k]
    return out
}

function defaultFor(mode) { return cloneObj(DEFAULTS[mode] || DEFAULTS.depth) }

function mergeConfig(saved) {
    const out = {}
    for (const m in DEFAULTS) {
        out[m] = cloneObj(DEFAULTS[m])
        const src = saved && saved[m]
        if (!src || typeof src !== "object") continue
        const ctrls = CONTROLS[m] || []
        for (const k in src) {
            if (out[m][k] === undefined || src[k] === null || src[k] === undefined) continue
            const c = ctrls.find(x => x.key === k)
            if (c && c.kind === "slider") out[m][k] = clamp(Number(src[k]), c.min, c.max)
            else if (c && c.kind === "pick") {
                if (c.options.some(o => o.v === src[k])) out[m][k] = src[k]
            } else out[m][k] = src[k]
        }
    }
    return out
}

function importSkwdConfig(skwdJson) {
    const next = mergeConfig(null)
    if (!skwdJson || typeof skwdJson !== "object") return { cfg: next, activeMode: "", found: false }
    let vals = null
    const outs = skwdJson.pickerLayouts && skwdJson.pickerLayouts.outputs
    if (outs && typeof outs === "object") {
        for (const k in outs) { if (outs[k] && outs[k].values) { vals = outs[k].values; break } }
    }
    if (!vals) return { cfg: next, activeMode: "", found: false }
    const g = key => vals["components.wallpaperSelector." + key]
    const n = (key, m, ck) => {
        const raw = g(key)
        if (raw === null || raw === undefined || isNaN(Number(raw))) return
        const c = (CONTROLS[m] || []).find(x => x.key === ck)
        next[m][ck] = c ? clamp(Number(raw), c.min, c.max) : Number(raw)
    }
    n("visibleCount", "slices", "visibleCount"); n("sliceWidth", "slices", "sliceWidth"); n("expandedWidth", "slices", "expandedWidth")
    n("sliceHeight", "slices", "sliceHeight"); n("sliceSpacing", "slices", "spacing"); n("skewOffset", "slices", "skew")
    n("depthCount", "depth", "count"); n("depthWidthPx", "depth", "cardWidth"); n("depthHeight", "depth", "cardHeight")
    n("depthSpacingPx", "depth", "spacing"); n("depthFalloffFactor", "depth", "falloff"); n("depthSkew", "depth", "skew"); n("depthCornerAll", "depth", "cornerRadius")
    if (g("depthCornerStyle") === "chamfered") next.depth.cornerStyle = "chamfer"
    else if (g("depthCornerStyle") === "rounded" || g("depthCornerStyle") === "round") next.depth.cornerStyle = "round"
    n("hexCols", "hex", "cols"); n("hexRows", "hex", "rows"); n("hexRadius", "hex", "hexRadius"); n("hexGapX", "hex", "gap"); n("hexTwist", "hex", "twist")
    if (["flat", "arc", "wave", "s", "cylinder"].includes(g("hexCurve"))) next.hex.curve = g("hexCurve")
    if (["hexagon", "diamond", "rhombus", "triangle"].includes(g("hexShape"))) next.hex.hexShape = g("hexShape")
    if (typeof g("hexLens") === "boolean") next.hex.lens = g("hexLens")
    n("hexLensRadius", "hex", "lensRadius")
    n("gridColumns", "wall", "cols"); n("gridRows", "wall", "rows"); n("gridGapX", "wall", "gap"); n("gridCornerRadius", "wall", "cornerRadius")
    n("gridCylinderBend", "wall", "cylinderBend"); n("gridFlowWave", "wall", "flowWave"); n("gridSelectedScale", "wall", "selectedScale"); n("gridStagger", "wall", "stagger")
    if (["uniform", "brick", "masonry", "justified", "editorial", "cylinder"].includes(g("gridLayout"))) next.wall.gridLayout = g("gridLayout")
    n("sandySliceWidth", "sandy", "sliceWidth"); n("sandySliceHeight", "sandy", "sliceHeight"); n("sandySpacing", "sandy", "spacing")
    n("sandyArc", "sandy", "arc"); n("sandyWaist", "sandy", "waist"); n("sandyFan", "sandy", "fan"); n("sandyTwist", "sandy", "twist")
    n("handCount", "hand", "count"); n("handCardWidth", "hand", "cardWidth"); n("handCardHeight", "hand", "cardHeight")
    n("handSpread", "hand", "spread"); n("handArch", "hand", "arch"); n("handFanAngle", "hand", "fanAngle"); n("handCornerRadius", "hand", "cornerRadius")
    if (["straight", "slant", "steep"].includes(g("handCut"))) next.hand.handCut = g("handCut")
    n("collectionSize", "collection", "cardSize"); n("collectionSpacing", "collection", "spacing"); n("collectionTilt", "collection", "tilt")
    const dm = String(g("displayMode") || "")
    return { cfg: next, activeMode: MODES.includes(dm) ? dm : "", found: true }
}
