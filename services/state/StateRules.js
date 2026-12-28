.pragma library
.import "LayoutNames.js" as LayoutNames
// StateRules — the write-path rules of single features, split out of StateValidator.js: the moving screen frame, the lit window
// edge, the prism bar, HyprGlass and hyprimate. Same contract: "" when the write is acceptable, or an "ERR: ..." string.

// geometry.frameMusic numbers that are not 0..1 (cornerRadius: saved by early builds, unused)
var frameMusicRanges = {
    depth: [24, 600], taper: [0, 0.5], colorSpeed: [0, 2], crestStrength: [0, 1.5], bassDrive: [0, 1.5], trebleDrive: [0, 1.5],
    transientStrength: [0, 1.5], beatGlow: [0, 1.5], sensitivity: [0.2, 2.5], motionSpeed: [0, 3], attack: [0.2, 2.5],
    release: [0.2, 2.5], smoothing: [0, 8], cornerRadius: [0, 200]
}
function frameMusicError(where, key, value) {
    var fmEdges = ["top", "right", "bottom", "left"]
    if (/^frameMusic\.edges\.\d+$/.test(String(where)))
        return (typeof value === "string" && fmEdges.indexOf(value) >= 0) ? "" : "ERR: " + where + " contains unsupported edge " + JSON.stringify(value)
    if (key === "edges") {
        if (!Array.isArray(value)) return "ERR: " + where + " must be a list"
        for (var fi = 0; fi < value.length; fi++)
            if (typeof value[fi] !== "string" || fmEdges.indexOf(value[fi]) < 0)
                return "ERR: " + where + " contains unsupported edge " + JSON.stringify(value[fi])
        return ""
    }
    var fmEnums = {
        shape: ["flow", "ribbon", "cells", "filament"],
        material: ["silk", "aurora", "contour", "liquid"],
        effect: ["clean", "shimmer", "echo", "prism", "bloom", "caustic", "afterglow"],
        colorMode: ["flow", "spectrum", "pulse", "static"],
        join: ["auto", "separate"],
        layer: ["bottom", "top"],
        idleMode: ["ambient", "hidden"],
        flow: ["clockwise", "counterclockwise"],
        profile: ["flat", "bass", "warm", "vocal", "treble", "smile"]
    }
    if (Object.prototype.hasOwnProperty.call(fmEnums, key)) {
        if (typeof value !== "string" || fmEnums[key].indexOf(value) < 0)
            return "ERR: " + where + " must be one of " + fmEnums[key].join("|") + ", got " + JSON.stringify(value)
        return ""
    }
    if (["enabled", "audioReactive", "respectBars", "demo",
         "drops", "living", "lightning", "songSpark", "coverColors", "alerts", "batteryDrain"].indexOf(key) >= 0)   // demo, audioReactive, respectBars: saved by earlier builds, unused
        return typeof value === "boolean" ? "" : "ERR: " + where + " must be a boolean"
    if (typeof value !== "number" || !isFinite(value))
        return "ERR: " + where + " must be a finite number"
    var fmRange = Object.prototype.hasOwnProperty.call(frameMusicRanges, key) ? frameMusicRanges[key] : [0, 1]
    return value < fmRange[0] || value > fmRange[1] ? "ERR: " + where + " out of range " + fmRange[0] + ".." + fmRange[1] + ", got " + value : ""
}

// geometry.frame.litEdge (modules/WindowLitEdge.qml)
var litEdgeRules = { edge: ["bottom", "top", "left", "right", "all"], color: ["window", "rim", "signal"], glow: 12, thickness: 4, inset: 64 }
function litEdgeError(where, key, value) {
    var rule = litEdgeRules[key]
    if (Array.isArray(rule)) return rule.indexOf(value) >= 0 ? "" : "ERR: " + where + " must be one of " + rule.join("|")
    if (rule) { var low = key === "thickness" ? 1 : 0; return typeof value === "number" && value >= low && value <= rule ? "" : "ERR: " + where + " must be " + low + ".." + rule }
    return ["enabled", "showUnfocused", "music"].indexOf(key) < 0 || typeof value === "boolean" ? "" : "ERR: " + where + " must be a boolean"
}

// chameleon-66b: bars.<id>.prism (modules/bar/PrismStrip.qml, customizer/PrismCard.qml)
var prismFeels = ["snappy", "dial", "heavy", "wobbly"], prismLayouts = ["inline", "solo", "wings"]
var prismPipStyles = ["bars", "dots", "fraction", "ticks"], prismPipPos = ["bottom", "side"], prismEventActions = ["flash", "roll"]
var prismEvents = ["music", "workspace", "volume", "notifications", "battery", "net", "updates"]
function prismError(file, where, value, shapes) {
    if (file !== "layout" || value === undefined) return ""
    var m = /^bars\.[^.]+\.prism(?:\.(.+))?$/.exec(where)
    if (!m) return ""
    var sub = m[1] || "", bad = function (what) { return "ERR: " + where + " must be " + what + ", got " + JSON.stringify(value) }
    // wings.left / wings.right hold { faces, home } with the centre's rules
    var w = /^wings(?:\.([^.]+)(?:\.(.+))?)?$/.exec(sub)
    if (w) {
        if (w[1] !== undefined && w[1] !== "left" && w[1] !== "right") return bad("wings.left or wings.right")
        if (w[2] === undefined) return value === null || (typeof value === "object" && !Array.isArray(value)) ? "" : bad("an object")
        if (w[2] !== "home" && !/^faces(\.|$)/.test(w[2])) return bad("a wing's faces or home")
        sub = w[2]
    }
    if (value === null && !/^faces\.\d+/.test(sub)) return ""   // null = delete marker, except inside a face list
    var num = function (lo, hi) { return typeof value === "number" && isFinite(value) && value >= lo && value <= hi }
    if (sub === "") return typeof value === "object" && !Array.isArray(value) ? "" : bad("an object")
    if (sub === "enabled" || sub === "react" || sub === "showTag" || sub === "showPips" || sub === "sheen") return typeof value === "boolean" ? "" : bad("true or false")
    if (sub === "feel") return prismFeels.indexOf(value) >= 0 ? "" : bad(prismFeels.join("|"))
    if (sub === "layout") return prismLayouts.indexOf(value) >= 0 ? "" : bad(prismLayouts.join("|"))
    if (sub === "eventAction") return prismEventActions.indexOf(value) >= 0 ? "" : bad(prismEventActions.join("|"))
    if (sub === "pipStyle") return prismPipStyles.indexOf(value) >= 0 ? "" : bad(prismPipStyles.join("|"))
    if (sub === "pipPos") return prismPipPos.indexOf(value) >= 0 ? "" : bad(prismPipPos.join("|"))
    if (sub === "reactEvents") return Array.isArray(value) && value.every(function (v) { return prismEvents.indexOf(v) >= 0 }) ? "" : bad("events from " + prismEvents.join("|"))
    if (/^reactEvents\.\d+$/.test(sub)) return prismEvents.indexOf(value) >= 0 ? "" : bad(prismEvents.join("|"))
    if (sub === "prevShape") return shapes.indexOf(value) >= 0 ? "" : bad(shapes.join("|"))
    if (sub === "home") return num(0, 5) && value === Math.floor(value) ? "" : bad("a face index 0..5")
    if (sub === "homeDelay") return num(0, 20) ? "" : bad("0..20 seconds")
    if (sub === "flashSec") return num(1, 10) ? "" : bad("1..10 seconds")
    if (sub === "pad") return num(8, 28) ? "" : bad("8..28 px")
    if (sub === "tilt") return num(0, 15) ? "" : bad("0..15 degrees")
    if (sub === "faces") return Array.isArray(value) && value.length <= 6 ? "" : bad("a list of at most 6 faces")
    if (/^faces\.\d+$/.test(sub)) return value !== null && typeof value === "object" && !Array.isArray(value) ? "" : bad("a face { name, keys }")
    if (/^faces\.\d+\.name$/.test(sub)) return typeof value === "string" && value.length <= 10 ? "" : bad("a name of at most 10 characters")
    if (/^faces\.\d+\.keys$/.test(sub)) return Array.isArray(value) && value.length <= 12 ? "" : bad("a list of at most 12 module keys")
    if (/^faces\.\d+\.keys\.\d+$/.test(sub)) return typeof value === "string" && /^[A-Za-z0-9_-]{1,32}$/.test(value) ? "" : bad("a module key")
    return ""
}
var hyprGlassPresets = ["default", "clear", "subtle", "high_contrast", "glass"]
function hyprGlassError(file, where, value) {
    if (file !== "hypr" || value === undefined || value === null) return ""
    var m = /^hyprglass(?:\.(.+))?$/.exec(where)
    if (!m) return ""
    var sub = m[1] || "", bad = function (what) { return "ERR: " + where + " must be " + what + ", got " + JSON.stringify(value) }
    var num = function (lo, hi) { return typeof value === "number" && isFinite(value) && value >= lo && value <= hi }
    if (sub === "") return typeof value === "object" && !Array.isArray(value) ? "" : bad("an object")
    if (sub === "enabled" || sub === "layers") return typeof value === "boolean" ? "" : bad("true or false")
    if (sub === "preset") return hyprGlassPresets.indexOf(value) >= 0 ? "" : bad(hyprGlassPresets.join("|"))
    if (sub === "blurStrength") return num(0, 4) ? "" : bad("0..4")
    if (sub === "blurIterations") return num(1, 5) && value === Math.floor(value) ? "" : bad("an integer 1..5")
    if (sub === "refractionStrength") return num(0, 4) ? "" : bad("0..4")
    if (sub === "chromaticAberration") return num(0, 1.5) ? "" : bad("0..1.5")
    if (sub === "specularStrength") return num(0, 1.5) ? "" : bad("0..1.5")
    if (sub === "glassOpacity") return num(0.2, 1) ? "" : bad("0.2..1")
    if (sub === "noiseStrength") return num(0, 0.4) ? "" : bad("0..0.4")
    return ""
}
// hypr.workspaceLayouts: { "<workspace number>": "<layout>" }
function workspaceLayoutsError(file, where, value) {
    if (file !== "hypr" || value === undefined || value === null) return ""
    var m = /^workspaceLayouts(?:\.(.*))?$/.exec(where)
    if (!m) return ""
    if (m[1] === undefined) return typeof value === "object" && !Array.isArray(value) ? "" : "ERR: " + where + " must be an object"
    return LayoutNames.error(m[1], value)
}
var hmWinStyles = ["liquid", "paper", "cloth", "swarm", "bubble", "smoke", "burn", "construction"]
var hmWsStyles = ["rotation", "cube", "planet_hop", "lava"]
var hmSprites = ["spider", "bird", "cat"]
var hmCubeVars = ["solid", "inside_out"], hmLavaVars = ["crust_plates", "cooling_flow", "basalt_flow", "pahoehoe"]
function hyprimateError(file, where, value) {
    if (file !== "hypr" || value === undefined || value === null) return ""
    var m = /^hyprimate(?:\.(.+))?$/.exec(where)
    if (!m) return ""
    var sub = m[1] || "", bad = function (what) { return "ERR: " + where + " must be " + what + ", got " + JSON.stringify(value) }
    var num = function (lo, hi) { return typeof value === "number" && isFinite(value) && value >= lo && value <= hi }
    if (sub === "") return typeof value === "object" && !Array.isArray(value) ? "" : bad("an object")
    if (sub === "enabled" || sub === "windowOpen" || sub === "windowClose" || sub === "windowMove" || sub === "workspaceEnabled") return typeof value === "boolean" ? "" : bad("true or false")
    if (sub === "openDuration" || sub === "closeDuration" || sub === "workspaceDuration") return num(100, 2000) ? "" : bad("100..2000 ms")
    if (sub === "moveDuration") return num(100, 1500) ? "" : bad("100..1500 ms")
    if (sub === "swarmSpeed") return num(300, 4000) ? "" : bad("300..4000")
    if (sub === "windowStyle") return hmWinStyles.indexOf(value) >= 0 ? "" : bad(hmWinStyles.join("|"))
    if (sub === "workspaceStyle") return hmWsStyles.indexOf(value) >= 0 ? "" : bad(hmWsStyles.join("|"))
    if (sub === "cubeVariant") return hmCubeVars.indexOf(value) >= 0 ? "" : bad(hmCubeVars.join("|"))
    if (sub === "lavaVariant") return hmLavaVars.indexOf(value) >= 0 ? "" : bad(hmLavaVars.join("|"))
    if (sub === "swarmSprite") return hmSprites.indexOf(value) >= 0 ? "" : bad(hmSprites.join("|"))
    return ""
}

// layout.news, the spoken news. A source is a web address that somebody typed, so it is held to a shape
function newsError(where, value) {
    var k = String(where).slice(5), one = { look: ["edge", "split", "words", "eclipse", "pill", "off"], style: ["host", "plain"], voice: ["max", "vera", "george", "isabella", "dad"], volume: ["quiet", "normal", "loud"], every: [15, 30, 60, 180] }
    if (["enabled", "speak", "pause", "updates", "games", "music", "hello", "facts", "breaking", "site", "pictures"].indexOf(k) >= 0) return typeof value === "boolean" ? "" : "ERR: " + where + " must be a boolean"
    if (Object.prototype.hasOwnProperty.call(one, k)) return one[k].indexOf(value) >= 0 ? "" : "ERR: " + where + " must be one of " + one[k].join("|") + ", got " + JSON.stringify(value)
    if (k === "night") return typeof value === "string" && /^$|^([01]?\d|2[0-3])-([01]?\d|2[0-3])$/.test(value) ? "" : "ERR: " + where + " must be \"\" or two hours like \"23-8\""
    if (k === "sources") return Array.isArray(value) && value.length <= 40 && value.every(function (s) {
        return s && typeof s === "object" && ["news", "youtube", "podcast", "social", "game", "project", "topic", "group"].indexOf(s.kind) >= 0 && typeof s.url === "string" && /^https?:\/\/[^\s]{3,2000}$/.test(s.url) && typeof s.name === "string" && s.name.length <= 60 && (s.quiet === undefined || typeof s.quiet === "boolean")
    }) ? "" : "ERR: " + where + " must be a list of at most 40 sources { kind, url, name }"
    return ""
}
