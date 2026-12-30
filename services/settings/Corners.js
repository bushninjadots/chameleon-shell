.pragma library

// Corners — what a corner of the screen can open (layout.hotCorners), for Settings (HotCornersCard, the picture StartSheet) and for
// modules/HotCorners.qml, which runs it. The ids are checked against StateValidator.js by tools/start-mouse-check.mjs.
var ACTIONS = [
    { v: "none", t: "Nothing", icon: "" },
    { v: "overview", t: "All windows", icon: "monitor" },
    { v: "launcher", t: "Launcher", icon: "lens" },
    { v: "control", t: "Control center", icon: "bento" },
    { v: "notifications", t: "Notifications", icon: "bell" },
    { v: "music", t: "Music player", icon: "note" },
    { v: "notes", t: "Notes", icon: "pen" },
    { v: "wallpaper", t: "Wallpapers", icon: "visuals" },
    { v: "clipboard", t: "Clipboard", icon: "list" },
    { v: "lock", t: "Lock the screen", icon: "lock" }
]
var PLACES = [{ v: "tl", t: "Top left" }, { v: "tr", t: "Top right" }, { v: "bl", t: "Bottom left" }, { v: "br", t: "Bottom right" }]
var WAITS = { now: 0, short: 200, long: 600 }        // ms the pointer rests there first

function action(v) { for (var i = 0; i < ACTIONS.length; i++) if (ACTIONS[i].v === v) return ACTIONS[i]; return ACTIONS[0] }
function after(v) { var i = ACTIONS.indexOf(action(v)); return ACTIONS[(i + 1) % ACTIONS.length].v }
function waitOf(cfg) { var w = WAITS[(cfg || {}).wait]; return w === undefined ? WAITS.short : w }
function used(cfg) { return PLACES.filter(function (p) { return action((cfg || {})[p.v]).v !== "none" }).map(function (p) { return p.v }) }
// Something that opens lies over the corner, and gives the pointer back to it when it closes; a lock screen does the same.
// That is not a visit: `sinceClosed` ms ago the last one closed, `locked`: the corner locked the screen just before.
function counts(sinceClosed, locked) { return !locked && sinceClosed > 800 }
