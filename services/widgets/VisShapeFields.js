.pragma library
// VisShapeFields — the desktop visualiser widget's shape fields as slider rows (bar count, thickness, lean, bend):
// range, step, the saved value read back as a number and the badge text. Shared by the widget editor's Shape panel
// (modules/widgets/VisShapePanel.qml) and SYS.CFG › Desktop widgets. components/vis/visShape.mjs draws them and clamps
// whatever is saved; null / missing = the style's own. Pure: loads in node vm (tools/vis-shape-check.mjs).

var FIELDS = {
    visCount: { from: 0, to: 128, step: 4, def: 0 },            // 0 = AUTO (the style's own count)
    visWeight: { from: 0, to: 1, step: 0.01, def: 1 / 3 },      // thin 0 · regular 1/3 · bold 2/3 · heavy 1
    visLean: { from: -60, to: 60, step: 1, def: 0 },            // degrees, + tips right
    visBend: { from: -180, to: 180, step: 5, def: 0 },          // degrees, + arch ∩, - bowl ∪
    helixReact: { from: 0.3, to: 1.6, step: 0.05, def: 1 },     // HELIX: how hard the sound moves it
    helixTurn: { from: 0, to: 2.5, step: 0.05, def: 1 }         // HELIX: how fast it turns; 0 = only by hand
}
var KEYS = ["visCount", "visWeight", "visLean", "visBend"]
// which rows a layout uses (a missing style is the widget's default, HORIZON); caps: whether the style shows them unset
var ALL = { visCount: true, visWeight: true, visLean: true, visBend: true, visCaps: true }
var LINES = { visCount: false, visWeight: true, visLean: true, visBend: true, visCaps: false }
var SUPPORT = {
    bars: ALL, mirror: ALL, led: ALL, spikes: ALL,
    dots: { visCount: true, visWeight: true, visLean: true, visBend: true, visCaps: false },
    waves: LINES, strands: LINES, scope: LINES,
    horizon: ALL,                                                                              // lean shears, bend arcs the horizon
    radial: { visCount: true, visWeight: true, visLean: true, visBend: false, visCaps: true },  // lean swirls the spokes
    liquid: { visCount: false, visWeight: false, visLean: false, visBend: false, visCaps: false },
    helix: { visCount: false, visWeight: false, visLean: false, visBend: false, visCaps: false, helixReact: true, helixTurn: true }
}
var HELIX = ["helixAngle", "helixInks", "helixReact", "helixTurn"]    // the helix's own options, saved the same way
var CAPS_ON = ["led", "horizon"]
var WEIGHT_NAMES = { thin: 0, regular: 1 / 3, bold: 2 / 3, heavy: 1 }

function styleOf(style) { return SUPPORT[style] ? style : "horizon" }
function supports(style, key) { return SUPPORT[styleOf(style)][key] === true }
function supportsAny(style) { return KEYS.concat(["visCaps"]).some(function (k) { return supports(style, k) }) }
function capsDefault(style) { return CAPS_ON.indexOf(styleOf(style)) >= 0 }

function field(key) { return FIELDS[key] || FIELDS.visLean }

// the saved value as the slider's number (old named thickness included), clamped to the slider's range
function read(key, saved) {
    var f = field(key)
    if (key === "visWeight" && typeof saved === "string" && WEIGHT_NAMES[saved] !== undefined) return WEIGHT_NAMES[saved]
    var n = Number(saved)
    if (saved === null || saved === undefined || saved === "" || !isFinite(n)) return f.def
    return Math.max(f.from, Math.min(f.to, n))
}
// what to save for a slider value: null when it is the style's own (so the plain drawing path stays exact)
function store(key, v) {
    var f = field(key), n = Math.max(f.from, Math.min(f.to, Number(v) || 0))
    if (key === "visCount") n = Math.round(n)
    else if (key === "visWeight" || HELIX.indexOf(key) >= 0) n = Math.round(n * 100) / 100
    else n = Math.round(n)
    return Math.abs(n - f.def) < (key === "visWeight" || HELIX.indexOf(key) >= 0 ? 0.005 : 0.5) || (key === "visCount" && n < 4) ? null : n
}
function isSet(key, saved) { return store(key, read(key, saved)) !== null }
function text(key, v) {
    var n = Number(v) || 0
    if (key === "visCount") return n < 4 ? "AUTO" : String(Math.round(n))
    if (key === "visWeight" || HELIX.indexOf(key) >= 0) return Math.round(n * 100) + "%"
    if (key === "visLean") return Math.round(n) === 0 ? "0°" : (n < 0 ? "◂ " : "") + Math.abs(Math.round(n)) + "°" + (n > 0 ? " ▸" : "")
    return Math.round(n) === 0 ? "FLAT" : (n > 0 ? "∩ " : "∪ ") + Math.abs(Math.round(n)) + "°"
}
function capsValue(saved) { return saved === true || saved === "on" ? "on" : saved === false || saved === "off" ? "off" : "" }
