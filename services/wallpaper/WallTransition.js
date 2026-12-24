.pragma library

// WallTransition — the wallpaper switch effects (layout.wallTransition). awww draws the native ones itself; the
// "shader" ones play in modules/WallpaperTransition.qml over the old picture while awww swaps instantly underneath.
// Checked by tools/state-check.mjs (validator) and tools/stats-check.mjs.

var NATIVE = ["fade", "wipe", "wave", "grow", "outer", "left", "right", "top", "bottom", "random"]
var SHADER = ["pixels", "dissolve", "ink", "glitch"]
var ALL = NATIVE.concat(SHADER)
var LABELS = { fade: "Fade", wipe: "Wipe", wave: "Wave", grow: "Circle opens", outer: "Circle closes", left: "From left", right: "From right",
               top: "From top", bottom: "From bottom", random: "Surprise me", pixels: "Pixels", dissolve: "Dissolve", ink: "Ink", glitch: "Glitch" }
var LENGTHS = [400, 700, 1000, 1500, 2500]     // ms on offer in the switcher
function nearestLength(ms) { return LENGTHS.reduce(function (a, b) { return Math.abs(b - ms) < Math.abs(a - ms) ? b : a }) }
var SHADER_KIND = { pixels: 0, dissolve: 1, glitch: 2, ink: 3 }

function normalize(kind) { return ALL.indexOf(kind) >= 0 ? kind : "wipe" }

// RANDOM picks any other effect (native or shader) for each switch; r in [0, 1)
function resolve(kind, r) {
    var k = normalize(kind)
    if (k !== "random") return k
    var pool = ALL.filter(function (x) { return x !== "random" })
    return pool[Math.min(pool.length - 1, Math.floor((Number(r) || 0) * pool.length))]
}

// the next / previous effect in the picker order (E / Shift+E in the wallpaper switcher)
function cycle(kind, dir) {
    var i = ALL.indexOf(normalize(kind))
    return ALL[(i + (dir < 0 ? ALL.length - 1 : 1)) % ALL.length]
}
function isShader(kind) { return SHADER.indexOf(kind) >= 0 }

// awww arguments for one switch: shader effects and reduced motion make awww swap at once
function awwwType(kind, reduced) {
    var k = normalize(kind)
    if (reduced || isShader(k)) return "none"
    return k
}
// grow / outer start their circle at the pointer ("cursor" is resolved by tools/apply-wallpaper.sh)
function awwwPos(kind) { var k = normalize(kind); return k === "grow" || k === "outer" ? "cursor" : "center" }

function durationSec(ms) { return Math.max(0.2, Math.min(4, (Number(ms) || 700) / 1000)).toFixed(2) }
