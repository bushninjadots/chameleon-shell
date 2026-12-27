.pragma library
// DeckBoard — the drawn keyboard of the Command Deck: its keys in units (15 wide), for the big one (DeckKeyMap) and the
// small one beside a shortcut (DeckMiniKeys), and the way back from a drawn key to what Hyprland calls it.

function one(text) { return text.split("").map(function (k) { return [k, 1] }) }
var ROWS = [
    [["`", 1]].concat(one("1234567890"), [["-", 1], ["=", 1], ["BACKSPACE", 2, "BKSP"]]),
    [["TAB", 1.5]].concat(one("QWERTYUIOP"), [["[", 1], ["]", 1], ["\\", 1.5]]),
    [["ESCAPE", 1.75, "ESC"]].concat(one("ASDFGHJKL"), [[";", 1], ["'", 1], ["ENTER", 2.25]]),
    [["SHIFT", 2.25, "", true]].concat(one("ZXCVBNM"), [[",", 1], [".", 1], ["/", 1], ["SHIFT", 2.75, "", true]]),
    [["CTRL", 1.5, "", true], ["SUPER", 1.5, "", true], ["ALT", 1.5, "", true], ["SPACE", 6.5], ["LEFT", 1, "←"], ["UP", 1, "↑"], ["DOWN", 1, "↓"], ["RIGHT", 1, "→"]]
]
var MEDIA = ["VOL DOWN", "VOL UP", "MUTE", "MIC MUTE", "BRIGHT DOWN", "BRIGHT UP", "PREV", "PLAY", "PAUSE", "NEXT"].map(function (k) { return [k, 1.5] })
var MORE = ["LMB", "RMB", "WHEELUP", "WHEELDOWN", "PRINT", "DELETE", "HOME", "END"].map(function (k) { return [k, 1.875] })

// [{ id, w, legend, mod, row, x }]
function caps(rows) {
    var out = []
    rows.forEach(function (row, r) {
        var x = 0
        row.forEach(function (k) { out.push({ id: k[0], w: k[1], legend: k[2] || k[0], mod: k[3] === true, row: r, x: x }); x += k[1] })
    })
    return out
}

var BITS = { SUPER: 64, CTRL: 4, ALT: 8, SHIFT: 1 }
var NAMES = { "/": "slash", ",": "comma", ".": "period", "-": "minus", "=": "equal", ";": "semicolon", "'": "apostrophe", "[": "bracketleft", "]": "bracketright", "\\": "backslash", "`": "grave",
    ENTER: "return", "VOL UP": "xf86audioraisevolume", "VOL DOWN": "xf86audiolowervolume", MUTE: "xf86audiomute", "MIC MUTE": "xf86audiomicmute", "BRIGHT UP": "xf86monbrightnessup",
    "BRIGHT DOWN": "xf86monbrightnessdown", PREV: "xf86audioprev", PLAY: "xf86audioplay", PAUSE: "xf86audiopause", NEXT: "xf86audionext" }

// layer "SUPER+SHIFT" and a drawn key → { raw, label } like DeckRank.pressed, or { error }
function combo(layer, id) {
    var mods = layer ? layer.split("+") : [], mask = mods.reduce(function (sum, m) { return sum + BITS[m] }, 0)
    if (/^(LMB|RMB|WHEEL)/.test(id)) return { error: "mouse" }
    if (!(mask & 76) && !/^xf86/.test(NAMES[id] || "") && id !== "PRINT") return { error: "modifier" }
    return { raw: mask + ":" + (NAMES[id] || id.toLowerCase()), label: mods.concat([id]).join("+") }
}

// is every key of this combo drawn on the small keyboard?
function drawn(label) {
    var keys = String(label).split("+"), all = caps(ROWS).map(function (c) { return c.id })
    return label !== "" && keys.every(function (k) { return all.indexOf(k) >= 0 })
}
