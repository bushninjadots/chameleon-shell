.pragma library
.import "../widgets/WidgetLayoutMath.js" as WM

// AppSuit — which widgets suit the app that has a display to itself, and what was chosen for one app
// (modules/widgets/frame/FrameSuit.qml, modules/customizer/FrameAppsSection.qml). No state and no Qt; tools/app-suit-check.mjs tests it.

var ROOMS = ["auto", "over", "beside", "none"]        // the widgets: as for all apps | over the window | beside it, on a strip it always leaves | away
var SETS = ["auto", "own", "music", "work"]    // the widgets: what suits the app | the ones you placed | one of the sets

// as window classes; a program that is installed and says what it is needs no entry here
var MUSIC = ["spotify", "spotify-launcher", "com.spotify.client", "tidal-hifi", "cider", "feishin", "supersonic", "plexamp", "strawberry", "elisa", "org.kde.elisa",
    "rhythmbox", "org.gnome.music", "io.bassi.amberol", "amberol", "deadbeef", "audacious", "quodlibet", "lollypop", "com.github.th_ch.youtube_music", "youtube-music", "tauon music box", "ncspot", "rmpc", "ncmpcpp"]
var WORK = ["kitty", "foot", "footclient", "alacritty", "com.mitchellh.ghostty", "ghostty", "org.wezfurlong.wezterm", "wezterm", "konsole", "org.kde.konsole", "gnome-terminal-server",
    "org.gnome.ptyxis", "org.gnome.console", "xfce4-terminal", "xterm", "tilix", "warp", "dev.warp.warp", "rio", "contour",
    "code", "code-oss", "codium", "vscodium", "cursor", "zed", "dev.zed.zed", "neovide", "emacs", "sublime_text", "windsurf"]

function key(cls) { return String(cls || "").trim().toLowerCase().replace(/\.desktop$/, "") }

function kind(cls, entry) {
    var k = key(cls), c = entry && entry.categories, has = function (n) { for (var i = 0; c && i < c.length; i++) if (c[i] === n) return true; return false }
    if (!k) return ""
    if (MUSIC.indexOf(k) >= 0 || has("Music") || has("Player") && has("Audio") && !has("Video")) return "music"
    if (WORK.indexOf(k) >= 0 || /^jetbrains-/.test(k) || has("TerminalEmulator") || has("IDE")) return "work"
    return ""
}

// the saved choices: { class: { room, set } }, without what is not one
function clean(apps) {
    var out = {}, n = 0
    for (var id in (apps && typeof apps === "object" && !Array.isArray(apps) ? apps : {})) {
        var k = key(id), a = apps[id]
        if (!k || k.length > 128 || !a || typeof a !== "object" || k === "__proto__") continue
        var room = ROOMS.indexOf(a.room) >= 0 ? a.room : "auto", set = SETS.indexOf(a.set) >= 0 ? a.set : "auto"
        if (room === "auto" && set === "auto" || ++n > 100) continue
        out[k] = { room: room, set: set }
    }
    return out
}
function choice(cls, apps) { var k = key(cls); return Object.prototype.hasOwnProperty.call(apps, k) ? apps[k] : { room: "auto", set: "auto" } }
// the choices with one of them changed; one that says nothing any more goes
function chosen(cls, apps, part, value) {
    var next = Object.assign({}, apps), a = Object.assign({}, choice(cls, apps))
    a[part] = value
    next[key(cls)] = a
    return clean(next)
}

// the set to show, "" for the person's own widgets. on: the switch for all apps; there: { music, agents }, what there is to show
function setFor(cls, entry, apps, on, there) {
    var set = choice(cls, apps).set, k = set === "auto" ? (on ? kind(cls, entry) : "") : set === "own" ? "" : set
    return k === "music" && !there.music ? "" : k
}

// the edge most of them live on
function homeEdge(spots) {
    var n = {}, best = "right"
    for (var id in spots) n[spots[id].edge] = (n[spots[id].edge] || 0) + 1
    ;["right", "left", "bottom", "top"].forEach(function (e) { if ((n[e] || 0) > (n[best] || 0)) best = e })
    return best
}

// the widgets of a set: the person's own one of a kind where there is one, else a new one in the look of theirs. The clock stays.
// o: the frame's opening; edge: where they go. Work without an agent keeps everything and adds the machine's load
function widgets(set, own, edge, o, there) {
    var types = set === "music" ? ["media", "lyrics"] : set === "work" ? (there.agents ? ["herdr", "telemetry"] : ["telemetry"]) : []
    if (!types.length) return own
    var side = edge === "left" || edge === "right", like = own[0] || {}, W = o[2] - o[0], H = o[3] - o[1]
    // as wide as what stands there already, so all of it lines up
    var wide = own.reduce(function (n, w) { return Math.max(n, w.w) }, 0); wide = Math.min(360, Math.max(272, wide || 288))
    var size = side ? { media: [wide, 176, "vinyl"], lyrics: [wide, 432, "sheet"], herdr: [wide, 320, "heart"], telemetry: [wide, 192, ""] }
        : { media: [304, 176, "vinyl"], lyrics: [560, 96, "line"], herdr: [420, 176, "heart"], telemetry: [288, 176, ""] }
    var made = types.map(function (t, i) {
        var s = size[t], mine = own.find(function (w) { return w.type === t })
        if (mine) return Object.assign({}, mine, { edge: edge }, t === "lyrics" || t === "herdr" ? { w: s[0], h: s[1], style: s[2] } : {})
        var along = (i + 1.4) / (types.length + 1), w = WM.addWidget([], t, { x: 0, y: 0, w: o[2], h: o[3] }, "suit-" + t, { style: s[2] || undefined, w: s[0], h: s[1], tone: like.tone, fill: like.fill, visual: like.visual, x: 0, y: 0 })[0]
        var inside = function (v, a, b) { return Math.round(Math.max(a, Math.min(v, b))) }
        return Object.assign(w, { place: "frame", edge: edge,
            x: side ? Math.round(edge === "left" ? o[0] : o[2] - w.w) : inside(o[0] + W * along - w.w / 2, o[0], o[2] - w.w),
            y: side ? inside(o[1] + H * along - w.h / 2, o[1], o[3] - w.h) : Math.round(edge === "top" ? o[1] : o[3] - w.h) })
    })
    return made.concat(own.filter(function (w) { return types.indexOf(w.type) < 0 && (w.type === "clock" || set === "work" && !there.agents) }))
}
