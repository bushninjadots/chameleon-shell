.pragma library
// StateValidator — write-path checks for ShellState.set / setModuleMany and the IPC payload decoders.
// Every function returns "" when the write is acceptable, or a caller-visible "ERR: ..." string.
// `undefined` (and `null`, setModuleMany's delete marker) always passes: unset / resetModule, so module → bar → global inheritance falls back.
// Renderer clamps (components/Geometry.js) stay as a second layer; this layer keeps bad values out of state/*.json.

var files = ["layout", "geometry", "theme", "hud", "hypr"]
// Keep in sync with services/Theme.qml motionPresets.
var motions = ["m3", "snappy", "fluid", "bouncy", "smooth", "fade", "pop", "zoom"]

// numeric keys: [min, max] inclusive; NaN / Infinity / non-numbers are rejected
var ranges = {
    arrivalIntensity: [0, 1],
    cornerRadius: [0, 999], chamferSize: [0, 200], borderSize: [0, 16], borderWidth: [1, 4], opacity: [0, 1],
    chamferAngle: [15, 75], skewAngle: [-45, 45], height: [0, 2000], width: [0, 2000], gapsOut: [0, 200], islandGap: [0, 200],
    padX: [0, 200], dotIntensity: [0, 1], crt: [0, 1], wallTransitionMs: [200, 4000],
    inset: [0, 64], length: [0.3, 1], holdMs: [1000, 8000],
    affection: [0, 100], todayGain: [0, 21]   // hud.pet.memory (modules/pet/PetVitals.js)   // layout.penBar (modules/PenBar.js), activityPill.holdMs
}
// geometry.frameMusic numbers that are not 0..1 (cornerRadius: saved by early builds, unused)
var frameMusicRanges = {
    depth: [24, 600], taper: [0, 0.5], colorSpeed: [0, 2], crestStrength: [0, 1.5], bassDrive: [0, 1.5], trebleDrive: [0, 1.5],
    transientStrength: [0, 1.5], beatGlow: [0, 1.5], sensitivity: [0.2, 2.5], motionSpeed: [0, 3], attack: [0.2, 2.5],
    release: [0.2, 2.5], smoothing: [0, 8], cornerRadius: [0, 200]
}
// enum keys, checked in the layout and geometry files only (other files reuse some of these names)
var enums = {
    contextProfile: ["off", "auto", "gaming", "focus", "battery", "coding", "music", "presentation"],
    wallTransition: ["fade", "wipe", "wave", "grow", "outer", "left", "right", "top", "bottom", "random", "pixels", "dissolve", "ink", "glitch"],   // = WallTransition.ALL
    borderColorMode: ["window", "shell", "theme", "custom"],
    fill: ["solid", "glass", "gradient", "tinted", "none"],
    border: ["hairline", "double-bevel", "stepped", "accent", "glow", "dashed", "none"],
    shape: ["islands", "frameless", "pill", "notch", "full", "cutout", "pill-only"],
    barShape: ["islands", "frameless", "pill", "notch", "full", "cutout", "pill-only"],
    attach: ["inherit", "floating", "flush", "center-flush", "notch"],
    density: ["icon", "compact", "full"],
    dayRibbonStyle: ["prism", "rail", "solar"],
    workspaceStyle: ["pills", "chevrons", "sectors"],
    notchStyle: ["cells", "pins"],
    shapeOverride: ["inherit", "pill", "chamfer", "square", "parallelogram"],
    barStyle: ["classic", "cyber", "relay", "daybreak", "faultline"],   // cyber, daybreak: retired, read only to migrate (PenSurfaces)
    launcherStyle: ["classic", "inkform"],
    inkBackdrop: ["ribbons", "sea", "threads", "aurora", "contours", "vortex", "off"],
    pointerInk: ["off", "subtle", "lively"],
    inkGlyph: ["morph", "crescent", "halo", "eclipse", "trilobe", "spiral", "fracture", "bloom", "vortex", "binary", "logogram", "nebula"],
    arrivalMode: ["ambient", "reactive", "conscious", "hybrid"],
    launcherSilk: ["off", "on", "music"],
    wallpaperPicker: ["skwd", "chameleon"],
    wallpaperStyle: ["classic", "inkplate"],
    wallView: ["darkroom", "slices", "depth", "hex", "wall", "sandy", "hand", "collection"],
    wallBackdrop: ["backdrop", "transparent"],
    overviewInk: ["off", "subtle", "full"],
    skin: ["none", "cyber", "relay", "daybreak", "faultline"],
    switcherStyle: ["overview", "index"],
    edge: ["top", "bottom", "left", "right"],   // layout.bars.<id>.edge, layout.penBar.edge
    wallProcedural: ["", "contours", "planes", "field", "grid", "terrain", "faultline", "silk", "koi", "ascii", "daybreak"]
}

function checkPath(file, path) {
    if (files.indexOf(file) < 0) return "ERR: unknown state file '" + file + "' (expected " + files.join("|") + ")"
    if (typeof path !== "string" || path.length === 0) return "ERR: empty path"
    var parts = path.split(".")
    for (var i = 0; i < parts.length; i++) {
        if (parts[i] === "") return "ERR: empty segment in path '" + path + "'"
        if (parts[i] === "__proto__" || parts[i] === "prototype" || parts[i] === "constructor") return "ERR: forbidden path segment '" + parts[i] + "'"
    }
    return ""
}

function checkKey(file, key, value, where) {
    if (file === "theme" && where === "motion" && value !== undefined && (value === null || motions.indexOf(value) < 0))
        return "ERR: theme.motion must be one of m3|snappy|fluid|bouncy|smooth|fade|pop|zoom, got " + JSON.stringify(value)
    if (file === "theme" && where === "mode" && value !== undefined && ["dark", "light", "auto"].indexOf(value) < 0)
        return "ERR: theme.mode must be one of dark|light|auto, got " + JSON.stringify(value)
    if (value === undefined || value === null) return ""   // unset / delete-override
    if (file === "geometry" && ["dotEnabled", "dotPointer", "dotFlip"].includes(key) && typeof value !== "boolean")
        return "ERR: " + where + " must be a boolean"
    if (file === "layout" && ["contextAdaptVisuals", "appImageAutoRegister", "contextAutoPower"].indexOf(where) >= 0 && typeof value !== "boolean")
        return "ERR: " + where + " must be a boolean"
    var covMatch = file === "layout" ? /^contextOverrides\.([^.]+)\.(inkGlyph|inkBackdrop|barQuiet)$/.exec(String(where || "")) : null
    if (covMatch) {
        if (enums.contextProfile.indexOf(covMatch[1]) < 0 || covMatch[1] === "off" || covMatch[1] === "auto")
            return "ERR: " + where + " targets unsupported context profile"
        if (covMatch[2] === "barQuiet") return typeof value === "boolean" ? "" : "ERR: " + where + " must be a boolean"
        if (value === "") return ""
        var allowedCov = enums[covMatch[2]]
        return (typeof value === "string" && allowedCov.indexOf(value) >= 0)
            ? "" : "ERR: " + where + " must be \"\" or " + allowedCov.join("|") + ", got " + JSON.stringify(value)
    }
    if (file === "layout" && /^contextOverrides\.[^.]+\.[^.]+$/.test(String(where || "")))
        return "ERR: unsupported contextOverrides key " + where
    if (file === "layout" && String(where || "").indexOf("activityPill.") === 0 && (key === "enabled" || key === "magneticLean" || key === "lyrics") && typeof value !== "boolean")
        return "ERR: " + where + " must be a boolean"
    if (file === "layout" && where === "activityPill.events") {
        if (!Array.isArray(value)) return "ERR: " + where + " must be a list"
        var allowed = ["music", "notifications", "volume", "charging", "workspace", "herdr", "recording", "timer", "transfer"]
        for (var j = 0; j < value.length; j++) {
            if (typeof value[j] !== "string" || allowed.indexOf(value[j]) < 0)
                return "ERR: " + where + " contains unsupported event " + JSON.stringify(value[j])
        }
    }
    if (file === "layout" && where === "reactor.dial" && ["monolith", "hud", "vinyl"].indexOf(value) < 0)
        return "ERR: " + where + " must be one of monolith|hud|vinyl, got " + JSON.stringify(value)
    if (file === "layout" && where === "reactor.trigger" && ["click", "hover+click"].indexOf(value) < 0)   // not in enums: bar/notch triggers differ
        return "ERR: " + where + " must be one of click|hover+click, got " + JSON.stringify(value)
    if (file === "layout" && where === "weather.units" && ["metric", "imperial"].indexOf(value) < 0)
        return "ERR: " + where + " must be metric|imperial, got " + JSON.stringify(value)
    if (file === "layout" && where === "weather.place" && !(typeof value === "string" && value.length <= 64 && !/[\x00-\x1f]/.test(value)))
        return "ERR: " + where + " must be a city name or \"lat,lon\" of at most 64 characters (\"\" = the timezone's city)"
    if (key === "clockFormat" && !(typeof value === "string" && /^[A-Za-z0-9 :./,'-]{1,32}$/.test(value)))
        return "ERR: " + where + " must be a Qt time format of 1-32 characters (letters, digits, space : . / , ' -), got " + JSON.stringify(value)
    if (key === "clockTimezone" && !(typeof value === "string" && (value === "" || (value.length <= 64 && value.indexOf("..") < 0 && /^[A-Za-z0-9_+-]+(\/[A-Za-z0-9_+-]+)*$/.test(value)))))
        return "ERR: " + where + " must be \"\" (local) or a zoneinfo name like \"Europe/Madrid\", got " + JSON.stringify(value)
    if (key === "borderCustomColor" && !(typeof value === "string" && /^#[0-9a-f]{6}$/i.test(value)))
        return "ERR: " + where + " must be a six-digit RGB hex color"
    if (file === "geometry" && String(where || "").indexOf("frameMusic.") === 0) {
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
        if (["enabled", "audioReactive", "respectBars", "demo"].indexOf(key) >= 0)   // demo: saved by early builds, unused
            return typeof value === "boolean" ? "" : "ERR: " + where + " must be a boolean"
        if (typeof value !== "number" || !isFinite(value))
            return "ERR: " + where + " must be a finite number"
        var fmRange = Object.prototype.hasOwnProperty.call(frameMusicRanges, key) ? frameMusicRanges[key] : [0, 1]
        return value < fmRange[0] || value > fmRange[1] ? "ERR: " + where + " out of range " + fmRange[0] + ".." + fmRange[1] + ", got " + value : ""
    }
    var own = function (o) { return Object.prototype.hasOwnProperty.call(o, key) ? o[key] : undefined }   // "toString" etc. are not settings
    var r = own(ranges)
    if (r) {
        if (typeof value !== "number" || !isFinite(value)) return "ERR: " + where + " must be a finite number, got " + (typeof value === "number" ? String(value) : JSON.stringify(value))
        if (value < r[0] || value > r[1]) return "ERR: " + where + " out of range " + r[0] + ".." + r[1] + ", got " + value
    }
    var e = own(enums)
    if (e && (file === "layout" || file === "geometry")) {
        if (typeof value !== "string" || e.indexOf(value) < 0) return "ERR: " + where + " must be one of " + e.join("|") + ", got " + JSON.stringify(value)
    }
    return ""
}

// Validates the value written at file/path. Objects are walked so a whole subtree (setb64 of a bar) is checked too.
function checkValue(file, path, value) {
    var pathError = checkPath(file, path)
    if (pathError) return pathError
    var parts = path.split(".")
    return _walk(file, parts[parts.length - 1], value, path, 0)
}
function layoutContainerError(file, where, value) {
    if (file !== "layout" || value === undefined || value === null) return ""
    var parts = where.split(".")
    var expected = ""
    if (where === "bars" || (parts.length === 2 && parts[0] === "bars") ||
            (parts.length === 3 && parts[0] === "bars" && ["reveal", "notchMotion"].indexOf(parts[2]) >= 0) ||
            (parts.length === 4 && parts[0] === "bars" && parts[2] === "notches" && /^\d+$/.test(parts[3]))) {
        expected = "object"
    } else if (parts.length === 3 && parts[0] === "bars" && ["left", "center", "right", "top", "bottom", "notches"].indexOf(parts[2]) >= 0) {
        expected = "list"
    } else if ((parts.length === 5 && parts[0] === "bars" && parts[2] === "notches" && /^\d+$/.test(parts[3]) && parts[4] === "modules") ||
            (parts.length === 4 && parts[0] === "bars" && parts[2] === "notchMotion" && ["modules", "peekOnEvents"].indexOf(parts[3]) >= 0) ||
            (parts.length === 4 && parts[0] === "bars" && parts[2] === "reveal" && parts[3] === "peekOnEvents")) {
        expected = "list"
    } else if (where === "corners" || where === "profile" || where === "screenProfiles" || (parts.length === 2 && parts[0] === "screenProfiles") ||
            where === "contextOverrides" || (parts.length === 2 && parts[0] === "contextOverrides") ||
            where === "deskWidgets" || where === "reactor" || where === "penBar" || where === "activityPill" || where === "weather" || where === "appDock") {
        expected = "object"
    } else if ((parts.length === 2 && parts[0] === "corners") || where === "activityPill.events" ||
            (parts.length === 3 && parts[0] === "screenProfiles" && ["left", "center", "right"].indexOf(parts[2]) >= 0)) {
        expected = "list"
    }
    if (!expected) return ""
    var valid = expected === "list" ? Array.isArray(value) : typeof value === "object" && !Array.isArray(value)
    return valid ? "" : "ERR: " + where + " must be an " + expected
}
// chameleon-66b: bars.<id>.prism (modules/bar/PrismStrip.qml, customizer/PrismCard.qml)
var prismFeels = ["snappy", "dial", "heavy", "wobbly"], prismLayouts = ["inline", "solo", "wings"]
var prismPipStyles = ["bars", "dots", "fraction", "ticks"], prismPipPos = ["bottom", "side"], prismEventActions = ["flash", "roll"]
var prismEvents = ["music", "workspace", "volume", "notifications", "battery", "net", "updates"]
function prismError(file, where, value) {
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
    if (sub === "prevShape") return enums.shape.indexOf(value) >= 0 ? "" : bad(enums.shape.join("|"))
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
var hmWinStyles = ["liquid", "paper", "cloth", "swarm", "bubble", "smoke", "burn", "construction"]
var hmWsStyles = ["rotation", "cube", "planet_hop", "lava"]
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
var hmSprites = ["spider", "bird", "cat"]
    if (sub === "swarmSprite") return hmSprites.indexOf(value) >= 0 ? "" : bad(hmSprites.join("|"))
    return ""
}
function _walk(file, key, value, where, depth) {
    var prismErr = prismError(file, where, value)
    if (prismErr) return prismErr
    var glassErr = hyprGlassError(file, where, value)
    if (glassErr) return glassErr
    var hmErr = hyprimateError(file, where, value)
    if (hmErr) return hmErr
    var shapeErr = layoutContainerError(file, where, value)
    if (shapeErr) return shapeErr
    var err = checkKey(file, key, value, where)
    if (err || value === null || typeof value !== "object") return err
    if (depth > 8) return "ERR: state nesting exceeds validation limit at " + where
    for (var k in value) {
        if (!Object.prototype.hasOwnProperty.call(value, k)) continue
        if (k === "__proto__" || k === "constructor" || k === "prototype") return "ERR: forbidden key '" + k + "' in " + where
        err = _walk(file, k, value[k], where + "." + k, depth + 1)
        if (err) return err
    }
    return ""
}

function checkPatch(patch, where) {
    if (patch === null || typeof patch !== "object" || Array.isArray(patch)) return "ERR: module patch must be an object"
    for (var k in patch) {
        if (!Object.prototype.hasOwnProperty.call(patch, k)) continue
        if (k === "__proto__" || k === "constructor" || k === "prototype") return "ERR: forbidden patch key " + k
        var err = _walk("layout", k, patch[k], where + "." + k, 0)
        if (err) return err
    }
    return ""
}

// ── IPC-only checks (chameleon-mdm) ──
// value at a dotted path, or undefined
function lookup(obj, path) {
    var o = obj, parts = String(path).split(".")
    for (var i = 0; i < parts.length; i++) { if (o === undefined || o === null || typeof o !== "object") return undefined; if (!Object.prototype.hasOwnProperty.call(o, parts[i])) return undefined; o = o[parts[i]] }
    return o
}
// IPC `set` keeps the type of a boolean or numeric default (`set theme reducedMotion "yes"` is refused). Keys with no
// default, string defaults and objects pass: they may legitimately hold several types. UI writes do not go through here.
function checkIpcType(defaults, path, value) {
    if (value === undefined || value === null) return ""
    var def = lookup(defaults, path)
    if (typeof def === "boolean" && typeof value !== "boolean")
        return "ERR: " + path + " must be true or false, got " + JSON.stringify(value)
    if (typeof def === "number" && (typeof value !== "number" || !isFinite(value)))
        return "ERR: " + path + " must be a finite number, got " + JSON.stringify(value)
    // containers keep their shape: a string pasted over bars.top.notches would break every reader of the list
    if (Array.isArray(def) && !Array.isArray(value))
        return "ERR: " + path + " must be a list, got " + JSON.stringify(value)
    if (def !== null && typeof def === "object" && !Array.isArray(def) && (typeof value !== "object" || Array.isArray(value)))
        return "ERR: " + path + " must be an object, got " + JSON.stringify(value)
    return ""
}
// `dnd on|off|toggle` (also 1/0/true/false); anything else is an error and leaves DND alone
function parseDnd(state) {
    var s = String(state || "").toLowerCase()
    if (s === "toggle") return { value: "toggle" }
    if (s === "on" || s === "1" || s === "true") return { value: true }
    if (s === "off" || s === "0" || s === "false") return { value: false }
    return { error: "ERR: dnd expects on|off|toggle, got " + JSON.stringify(String(state)) }
}

// ── IPC payload decoding ──
// set: JSON, or a bare word (letters, digits, . _ - : /) kept as a string, so `set layout bars.top.shape notch`,
// `set layout clockFormat HH:mm` and `set layout clockTimezone Europe/Madrid` all work unquoted.
function parseSetArg(text) {
    try { return { value: JSON.parse(text) } } catch (e) {}
    if (/^[A-Za-z][A-Za-z0-9._:\/-]*$/.test(String(text))) return { value: String(text) }
    return { error: "ERR: invalid JSON payload" }
}
// setb64: strict base64 → UTF-8 → JSON; no Qt.atob (deprecated, and it logs a WARN on every call)
function parseB64Arg(b64) {
    var s = String(b64 || "").replace(/\s+/g, "")
    if (s.length === 0 || s.length % 4 !== 0 || !/^[A-Za-z0-9+/]*={0,2}$/.test(s)) return { error: "ERR: invalid base64 payload" }
    var abc = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/", pct = ""
    for (var i = 0; i < s.length; i += 4) {
        var n = 0, pad = 0
        for (var j = 0; j < 4; j++) {
            var c = s.charAt(i + j)
            if (c === "=") { pad++; n <<= 6 } else n = (n << 6) | abc.indexOf(c)
        }
        var bytes = [(n >> 16) & 255, (n >> 8) & 255, n & 255].slice(0, 3 - pad)
        for (var b = 0; b < bytes.length; b++) pct += "%" + (bytes[b] < 16 ? "0" : "") + bytes[b].toString(16)
    }
    var text
    try { text = decodeURIComponent(pct) } catch (e) { return { error: "ERR: base64 payload is not valid UTF-8" } }
    try { return { value: JSON.parse(text) } } catch (e) { return { error: "ERR: invalid JSON payload" } }
}

// Presets, including user-added ones, are addressed by a single filename stem.
function isPresetId(name) {
    return typeof name === "string" && /^[A-Za-z0-9][A-Za-z0-9_-]*$/.test(name) && !/[^A-Za-z0-9_-]/.test(name)
}

function parseHyprOption(option, raw) {
    const text = raw.trim()
    switch (option) {
    case "general:gaps_in":
    case "general:gaps_out":
        if (/^\d{1,3}(?: +\d{1,3}){0,3}$/.test(text)) {
            const gaps = text.split(/ +/).map(Number)
            if (gaps.every(n => n <= 200))
                return { value: gaps.length === 1 ? gaps[0] : gaps.join(" ") }
        }
        break
    case "general:border_size":
    case "decoration:rounding":
    case "decoration:blur:size":
    case "decoration:blur:passes":
    case "misc:vrr": {
        const limits = { "general:border_size": 16, "decoration:rounding": 100,
            "decoration:blur:size": 18, "decoration:blur:passes": 8, "misc:vrr": 2 }
        if (/^\d{1,3}$/.test(text) && Number(text) <= limits[option]) return { value: Number(text) }
        break
    }
    case "decoration:active_opacity":
    case "decoration:inactive_opacity":
    case "decoration:dim_strength":
        if (/^(?:\d+(?:\.\d+)?|\.\d+)$/.test(text) && Number(text) <= 1)
            return { value: Number(text) }
        break
    case "decoration:blur:enabled":
    case "decoration:shadow:enabled":
    case "decoration:dim_inactive":
    case "animations:enabled":
        if (text === "true" || text === "1") return { value: true }
        if (text === "false" || text === "0") return { value: false }
        break
    default:
        return { error: "ERR: unsupported Hyprland option" }
    }
    return { error: "ERR: invalid Hyprland option value" }
}

// Import boundary: validate structure before any merge or live assignment. Unknown extension keys
// remain supported, but every nested value is bounded and prototype keys are refused.
function checkDocument(file, value, defaults) {
    if (files.indexOf(file) < 0 || !value || typeof value !== "object" || Array.isArray(value)) return "ERR: invalid " + file + " document"
    var count = 0
    function walk(v, def, path, depth) {
        if (++count > 30000 || depth > 16) return "ERR: configuration exceeds structural limit"
        if (typeof v === "string" && v.length > 65536) return "ERR: oversized value at " + path
        if (typeof v === "number" && !Number.isFinite(v)) return "ERR: non-finite value at " + path
        if (def !== undefined && def !== null) {
            var gap = file === "hypr" && /^decoration\.gaps_(in|out)$/.test(path)
            if (!gap && (v === null || typeof v !== typeof def || Array.isArray(v) !== Array.isArray(def))) return "ERR: invalid type at " + file + "." + path
        }
        if (v !== null && typeof v === "object") {
            for (var k of Object.keys(v)) {
                if (k === "__proto__" || k === "constructor" || k === "prototype") return "ERR: forbidden key at " + path
                var childDef = def && typeof def === "object" && Object.prototype.hasOwnProperty.call(def, k) ? def[k] : undefined
                var err = walk(v[k], childDef, path ? path + "." + k : k, depth + 1)
                if (err) return err
            }
        }
        return ""
    }
    var structure = walk(value, defaults, "", 0)
    if (structure) return structure
    for (var k of Object.keys(value)) {
        var err = checkValue(file, k, value[k])
        if (err) return err
    }
    return ""
}
