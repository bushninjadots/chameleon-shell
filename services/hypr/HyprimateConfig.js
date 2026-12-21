.pragma library

var WIN_STYLES = ["liquid", "paper", "cloth", "swarm", "bubble", "smoke", "burn", "construction"]
var WS_STYLES = ["rotation", "cube", "planet_hop", "lava"]
var CUBE_VARIANTS = ["solid", "inside_out"]
var LAVA_VARIANTS = ["crust_plates", "cooling_flow", "basalt_flow", "pahoehoe"]
var SWARM_SPRITES = ["spider", "beetle", "ant", "bat", "moth"]

function _luaStr(s) {
    return JSON.stringify(String(s || ""))
}

function luaLines(hm, reduced) {
    if (!hm || typeof hm !== "object") return []
    var enabled = hm.enabled === true && !reduced
    if (!enabled) {
        return ['if hl.plugin and hl.plugin.hyprimate then hl.config({ plugin = { ["hyprimate"] = { window = { enabled = false }, workspace = { enabled = false } } } }) end']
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
    return [
        'if hl.plugin and hl.plugin.hyprimate then hl.config({ decoration = { wobble = { enabled = false } }, plugin = { ["hyprimate"] = { '
        + "window = { enabled = true, style = " + _luaStr(wStyle)
        + ", open = { enabled = " + wOpen + " }, close = { enabled = " + wClose + " }, movement = { enabled = " + wMove + " }"
        + ", options = { swarm = { sprite = " + _luaStr(sprite) + " } } }, "
        + "workspace = { enabled = " + wsOn + ", style = " + _luaStr(wsStyle)
        + ", options = { cube = { variant = " + _luaStr(cubeVar) + " }, lava = { variant = " + _luaStr(lavaVar) + " } } } "
        + "} } }) end"
    ]
}
