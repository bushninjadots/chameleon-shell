.pragma library

var WIN_STYLES = ["liquid", "paper", "cloth", "swarm", "bubble", "smoke", "burn", "construction"]
var WS_STYLES = ["rotation", "cube", "planet_hop", "lava"]
var CUBE_VARIANTS = ["solid", "inside_out"]
var LAVA_VARIANTS = ["crust_plates", "cooling_flow", "basalt_flow", "pahoehoe"]
var SWARM_SPRITES = ["spider", "beetle", "ant", "bat", "moth"]

function _luaStr(s) {
    return JSON.stringify(String(s || ""))
}

function _num(v, d, lo, hi) {
    var n = Number(v)
    if (!isFinite(n)) n = d
    if (n < lo) n = lo
    if (n > hi) n = hi
    return Math.round(n)
}

function luaLines(hm, reduced) {
    if (!hm || typeof hm !== "object") return []
    var enabled = hm.enabled === true && !reduced
    if (!enabled) {
        return ['pcall(hl.config, { plugin = { ["hyprimate"] = { window = { enabled = false }, workspace = { enabled = false } } } })']
    }
    var wStyle = WIN_STYLES.indexOf(hm.windowStyle) >= 0 ? hm.windowStyle : "liquid"
    var wsStyle = WS_STYLES.indexOf(hm.workspaceStyle) >= 0 ? hm.workspaceStyle : "rotation"
    var cubeVar = CUBE_VARIANTS.indexOf(hm.cubeVariant) >= 0 ? hm.cubeVariant : "solid"
    var lavaVar = LAVA_VARIANTS.indexOf(hm.lavaVariant) >= 0 ? hm.lavaVariant : "crust_plates"
    var rawSprite = typeof hm.swarmSprite === "string" ? hm.swarmSprite.trim() : ""
    var sprite = /^[A-Za-z0-9_-]{1,32}$/.test(rawSprite) ? rawSprite : "spider"
    var wOpen = hm.windowOpen !== false
    var wClose = hm.windowClose !== false
    var wMove = hm.windowMove !== false
    var wsOn = hm.workspaceEnabled === true
    var openMs = _num(hm.openDuration, 450, 100, 2000)
    var closeMs = _num(hm.closeDuration, 400, 100, 2000)
    var moveMs = _num(hm.moveDuration, 300, 100, 1500)
    var wsMs = _num(hm.workspaceDuration, 500, 100, 2000)
    var swarmSpd = _num(hm.swarmSpeed, 1400, 300, 4000)
    return [
        'pcall(hl.config, { decoration = { wobble = { enabled = false } }, plugin = { ["hyprimate"] = { '
        + "window = { enabled = true, style = " + _luaStr(wStyle)
        + ", open = { enabled = " + wOpen + ", effect_duration = " + openMs + " }"
        + ", close = { enabled = " + wClose + ", effect_duration = " + closeMs + " }"
        + ", move = { effect_duration = " + moveMs + " }"
        + ", movement = { enabled = " + wMove + " }"
        + ", options = { swarm = { sprite = " + _luaStr(sprite) + ", speed = " + swarmSpd + " } } }, "
        + "workspace = { enabled = " + wsOn + ", style = " + _luaStr(wsStyle)
        + ", effect_duration = " + wsMs
        + ", options = { rotation = { duration = " + wsMs + " }"
        + ", cube = { variant = " + _luaStr(cubeVar) + ", duration = " + wsMs + " }"
        + ", planet_hop = { duration = " + wsMs + " }"
        + ", lava = { variant = " + _luaStr(lavaVar) + " } } } "
        + "} } })"
    ]
}
