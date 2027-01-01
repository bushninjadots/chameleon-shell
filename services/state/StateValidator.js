.pragma library
.import "StateRules.js" as R
// StateValidator — write-path checks for ShellState.set / setModuleMany. The IPC payload decoders are in IpcParse.js.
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
// enum keys, checked in the layout and geometry files only (other files reuse some of these names)
var enums = {
    contextProfile: ["off", "auto", "gaming", "focus", "battery", "coding", "music", "presentation"],
    wallTransition: ["fade", "wipe", "wave", "grow", "outer", "left", "right", "top", "bottom", "random", "pixels", "dissolve", "ink", "glitch"],   // = WallTransition.ALL
    stepShape: ["original", "deeper", "double", "drop", "three"],   // = StepShape.shapes
    stepShow: ["line", "workspaces", "battery", "volume", "cpu", "song", "day", "music", "open"],
    borderColorMode: ["window", "shell", "theme", "custom"],
    fill: ["solid", "glass", "gradient", "tinted", "none"],
    border: ["hairline", "double-bevel", "stepped", "accent", "glow", "dashed", "none"],
    shape: ["islands", "frameless", "pill", "notch", "full", "cutout", "pill-only"],
    barShape: ["islands", "frameless", "pill", "notch", "full", "cutout", "pill-only"],
    attach: ["inherit", "floating", "flush", "center-flush", "notch"],
    buttonStyle: ["", "tile", "glass", "blade", "disc", "key", "light", "segments", "outline"],   // = Plates.kinds
    density: ["icon", "compact", "full"],
    barWords: ["plain", "capitals"],
    dayRibbonStyle: ["prism", "rail", "solar"],
    workspaceStyle: ["pills", "chevrons", "sectors"],
    notchStyle: ["cells", "pins"],
    shapeOverride: ["inherit", "pill", "chamfer", "square", "parallelogram"],
    barStyle: ["classic", "cyber", "relay", "daybreak", "faultline"],   // cyber, daybreak, faultline: retired, read only to migrate (RemovedLooksGuard)
    launcherStyle: ["classic", "inkform"],
    inkBackdrop: ["ribbons", "sea", "threads", "aurora", "contours", "vortex", "off"],
    inkLevel: ["full", "light", "off"],
    visualiser: ["off", "lightning", "storm", "radial", "horizon", "strands", "waves", "bars", "mirror", "led", "spikes", "dots", "scope", "liquid", "helix"],   // = layout.activityPill.visualiser
    visualiserSize: ["small", "medium", "large"],
    pointerInk: ["off", "subtle", "lively"],
    inkGlyph: ["morph", "crescent", "halo", "eclipse", "trilobe", "spiral", "fracture", "bloom", "vortex", "binary", "logogram", "nebula"],
    arrivalMode: ["ambient", "reactive", "conscious", "hybrid"],
    launcherSilk: ["off", "on", "music"],
    launcherBackdrop: ["backdrop", "transparent"],
    textSize: ["normal", "large", "larger"],
    wallpaperPicker: ["skwd", "chameleon"],
    wallView: ["darkroom", "slices", "depth", "hex", "wall", "sandy", "hand", "collection"],
    wallBackdrop: ["backdrop", "transparent"],
    overviewInk: ["off", "subtle", "full"],
    overviewLook: ["room", "canvas"],
    settingsLook: ["apart", "window"],
    skin: ["none", "cyber", "relay", "daybreak", "faultline"],
    switcherStyle: ["overview", "index"],
    edge: ["top", "bottom", "left", "right"],   // layout.bars.<id>.edge, layout.penBar.edge
    wallProcedural: ["", "contours", "planes", "field", "grid", "terrain", "faultline", "silk", "koi", "ascii", "daybreak"]
}

// layout.inkwell, the music player (not in enums: the bars and notches use some of these names for other things)
var inkwell = {
    enabled: "boolean", place: ["top-left", "top", "top-right", "bottom-left", "bottom", "bottom-right"], closed: ["well", "drop", "hidden"],
    size: [90, 260], openSize: [360, 520], trigger: ["click", "hover+click"], cover: ["sharp", "ink", "theme"],
    show: ["cover", "visuals"], look: ["tunnel", "silk", "kaleido", "metal", "fractal", "nova", "lightning", "skull", "storm", "change"]
}

// layout.visuals, the visualiser screen (its looks: modules/visuals/Visuals.js)
var visuals = { look: ["tunnel", "silk", "kaleido", "metal", "fractal", "nova", "lightning", "skull", "storm", "milkdrop"], auto: "boolean", every: [10, 300], colours: ["wallpaper", "all"], calm: "boolean" }

// layout.player, the full-screen music player (its looks: modules/music/InkMath.js)
var player = { look: ["record", "water", "glass"] }

// layout.inkline, the ink line along the bar
var inkline = { enabled: "boolean", show: "boolean", line: ["song", "day", "none"], sound: "boolean", pictures: "boolean", news: "boolean", search: ["bar", "own"] }

// layout.hotCorners (services/settings/Corners.js) and layout.pointer (PointerService.qml)
var _corner = ["none", "overview", "launcher", "control", "notifications", "music", "notes", "wallpaper", "clipboard", "lock"]
var hotCorners = { tl: _corner, tr: _corner, bl: _corner, br: _corner, wait: ["now", "short", "long"] }
var pointer = { size: [0, 96], was: [0, 256] }

// layout.recording, what a screen recording holds
var recording = { sound: "boolean", mic: "boolean", cursor: "boolean", fps: [30, 120] }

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
    if (file === "layout" && ["contextAdaptVisuals", "appImageAutoRegister", "contextAutoPower", "batterySaver"].indexOf(where) >= 0 && typeof value !== "boolean")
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
    if (file === "layout" && String(where || "").indexOf("activityPill.") === 0 && (key === "enabled" || key === "magneticLean" || key === "lyrics" || key === "visualiserStays") && typeof value !== "boolean")
        return "ERR: " + where + " must be a boolean"
    if (file === "layout" && where === "activityPill.events") {
        if (!Array.isArray(value)) return "ERR: " + where + " must be a list"
        var allowed = ["music", "notifications", "volume", "charging", "workspace", "herdr", "recording", "timer", "transfer"]
        for (var j = 0; j < value.length; j++) {
            if (typeof value[j] !== "string" || allowed.indexOf(value[j]) < 0)
                return "ERR: " + where + " contains unsupported event " + JSON.stringify(value[j])
        }
    }
    if (file === "layout" && (where === "games.pause" || where === "games.placed" || where === "games.away") && typeof value !== "boolean") return "ERR: " + where + " must be a boolean"
    if (file === "layout" && where === "games.apps" && !(Array.isArray(value) && value.length <= 100 && value.every(function (v) { return typeof v === "string" && v.length > 0 && v.length <= 128 })))
        return "ERR: " + where + " must be a list of at most 100 window classes"
    if (file === "layout" && where === "games.pins" && !(Array.isArray(value) && value.length <= 100 && value.every(function (v) { return typeof v === "string" && v.length > 0 && v.length <= 4096 })))
        return "ERR: " + where + " must be a list of at most 100 games"
    if (file === "layout" && where === "games.folders" && !(Array.isArray(value) && value.length <= 20 && value.every(function (v) { return typeof v === "string" && /^[~\/][^\x00-\x1f]*$/.test(v) && v.length <= 4096 })))
        return "ERR: " + where + " must be a list of at most 20 folders"
    var part = file === "layout" ? /^(inkwell|inkline|recording|visuals|player|hotCorners|pointer)\.(.+)$/.exec(String(where)) : null
    if (part) {
        var own2 = { inkwell: inkwell, inkline: inkline, recording: recording, visuals: visuals, player: player, hotCorners: hotCorners, pointer: pointer }[part[1]]
        var iw = Object.prototype.hasOwnProperty.call(own2, part[2]) ? own2[part[2]] : null
        if (iw === "boolean" ? typeof value !== "boolean" : iw && typeof iw[0] === "number" ? !(typeof value === "number" && value >= iw[0] && value <= iw[1]) : iw && iw.indexOf(value) < 0)
            return "ERR: " + where + " must be " + (iw === "boolean" ? "a boolean" : typeof iw[0] === "number" ? "a number, " + iw.join(" to ") : "one of " + iw.join("|")) + ", got " + JSON.stringify(value)
    }
    // a theme becomes a word on hyprctl's command line and in the runtime file: a plain folder name
    if (file === "layout" && where === "pointer.theme" && !(typeof value === "string" && /^(?!-)[\w .+()-]{0,64}$/.test(value)))
        return "ERR: " + where + " must be the folder name of a pointer theme or \"\""
    if (file === "layout" && where === "startApps" && !(Array.isArray(value) && value.length <= 20 && value.every(function (v) { return typeof v === "string" && /^[^\x00-\x1f\/-][^\x00-\x1f\/]{0,199}$/.test(v) })))
        return "ERR: " + where + " must be a list of at most 20 desktop entry ids"
    if (file === "layout" && where === "weather.units" && ["metric", "imperial"].indexOf(value) < 0)
        return "ERR: " + where + " must be metric|imperial, got " + JSON.stringify(value)
    if (file === "layout" && where === "weather.place" && !(typeof value === "string" && value.length <= 64 && !/[\x00-\x1f]/.test(value)))
        return "ERR: " + where + " must be a city name or \"lat,lon\" of at most 64 characters (\"\" = the timezone's city)"
    if (file === "layout" && where === "look" && !(typeof value === "string" && (value === "" || isPresetId(value))))
        return "ERR: " + where + " must be a look's id or \"\""
    if (key === "clockFormat" && !(typeof value === "string" && /^[A-Za-z0-9 :./,'-]{1,32}$/.test(value)))
        return "ERR: " + where + " must be a Qt time format of 1-32 characters (letters, digits, space : . / , ' -), got " + JSON.stringify(value)
    if (key === "clockTimezone" && !(typeof value === "string" && (value === "" || (value.length <= 64 && value.indexOf("..") < 0 && /^[A-Za-z0-9_+-]+(\/[A-Za-z0-9_+-]+)*$/.test(value)))))
        return "ERR: " + where + " must be \"\" (local) or a zoneinfo name like \"Europe/Madrid\", got " + JSON.stringify(value)
    if (key === "borderCustomColor" && !(typeof value === "string" && /^#[0-9a-f]{6}$/i.test(value)))
        return "ERR: " + where + " must be a six-digit RGB hex color"
    if (file === "geometry") {
        if (String(where || "").indexOf("frame.litEdge.") === 0) return R.litEdgeError(where, key, value)
        if (String(where || "").indexOf("frameMusic.") === 0) return R.frameMusicError(where, key, value)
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
            where === "deskWidgets" || where === "inkwell" || where === "inkline" || where === "visuals" || where === "player" || where === "recording" || where === "games" || where === "penBar" || where === "activityPill" || where === "weather" || where === "appDock" || where === "shadows" || where === "shadows.edges" || where === "shadows.parts" || (parts.length === 3 && parts[0] === "shadows" && parts[1] === "parts")) {
        expected = "object"
    } else if ((parts.length === 2 && parts[0] === "corners") || where === "activityPill.events" || where === "shadows.skip" ||
            (parts.length === 3 && parts[0] === "screenProfiles" && ["left", "center", "right"].indexOf(parts[2]) >= 0)) {
        expected = "list"
    }
    if (!expected) return ""
    var valid = expected === "list" ? Array.isArray(value) : typeof value === "object" && !Array.isArray(value)
    return valid ? "" : "ERR: " + where + " must be an " + expected
}
function _walk(file, key, value, where, depth) {
    var prismErr = R.prismError(file, where, value, enums.shape)
    if (prismErr) return prismErr
    var glassErr = R.hyprGlassError(file, where, value)
    if (glassErr) return glassErr
    var hmErr = R.hyprimateError(file, where, value)
    if (hmErr) return hmErr
    var wsErr = R.workspaceLayoutsError(file, where, value)
    if (wsErr) return wsErr
    if (file === "hypr" && where === "owned" && value !== undefined && !(Array.isArray(value) && value.length <= 64 && value.every(function (p) { return typeof p === "string" && p.length <= 64 }))) return "ERR: owned must be a list of option names"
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

// Presets, including user-added ones, are addressed by a single filename stem.
function isPresetId(name) {
    return typeof name === "string" && /^[A-Za-z0-9][A-Za-z0-9_-]*$/.test(name) && !/[^A-Za-z0-9_-]/.test(name)
}

// Import boundary: validate structure before any merge or live assignment. Unknown extension keys
// remain supported, but every nested value is bounded and prototype keys are refused.
function checkDocument(file, value, defaults) {
    if (files.indexOf(file) < 0 || !value || typeof value !== "object" || Array.isArray(value)) return "ERR: invalid " + file + " document"
    var structure = _structure(file, value, defaults, "", 0)
    if (structure) return structure
    for (var k of Object.keys(value)) {
        var err = checkValue(file, k, value[k])
        if (err) return err
    }
    return ""
}
// Size, nesting, number and type limits for a value at a path; defaults give the expected types ("" when fine).
function _structure(file, value, defaults, at, level) {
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
    return walk(value, defaults, at, level)
}
