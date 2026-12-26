.pragma library

// GameRules — which windows are games (services/GameService.qml). Pure: tools/games-check.mjs.

// launchers sit in the desktop's "Game" category too, but are no games
var LAUNCHERS = ["steam", "steamwebhelper", "lutris", "net.lutris.lutris", "heroic", "com.heroicgameslauncher.hgl", "bottles", "com.usebottles.bottles",
    "prismlauncher", "org.prismlauncher.prismlauncher", "minecraft-launcher", "protontricks", "protonup-qt", "net.davidotek.pupgui2", "protonplus", "com.vysp3r.protonplus",
    "faugus-launcher", "io.github.faugus.faugus-launcher", "ludusavi", "com.github.mtkennerly.ludusavi", "gamemode", "mangohud"]

function key(cls) { return String(cls || "").trim().toLowerCase().replace(/\.desktop$/, "") }
function isLauncher(cls) { return LAUNCHERS.indexOf(key(cls)) >= 0 }
function hasCategory(entry) {
    var c = entry && entry.categories
    if (!c) return false
    for (var i = 0; i < c.length; i++) if (c[i] === "Game") return true
    return false
}

// a game in any window: the person's own list, Steam and gamescope, Minecraft itself, or an installed app filed under Games
function isGame(cls, mine, entry) {
    var k = key(cls)
    if (!k) return false
    if ((mine || []).indexOf(k) >= 0) return true
    if (isLauncher(k)) return false
    return /^(steam_app_\d+|gamescope|minecraft[* ].*|minecraft|bg3(_dx11)?\.exe|projectzomboid64(\.exe)?)$/.test(k) || hasCategory(entry)
}

// full screen says more: any Windows program then counts, and a window that calls itself a game
function isFullGame(win, mine, entry) {
    if (!win || !(Number(win.fullscreen) >= 2) || win.mapped === false) return false
    var k = key(win.class)
    return isGame(k, mine, entry) || win.contentType === "game" || (/\.exe$/.test(k) && !isLauncher(k))
}

function clean(list) {
    var out = []
    for (var i = 0; i < (Array.isArray(list) ? list.length : 0) && out.length < 100; i++) {
        var k = typeof list[i] === "string" ? key(list[i]) : ""
        if (k && k.length <= 128 && out.indexOf(k) < 0) out.push(k)
    }
    return out
}
