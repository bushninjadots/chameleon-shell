.pragma library

// ReactorGeom — pure helpers for the Corner Reactor (modules/reactor/): corner parsing, time format, the tick ring and
// panel outlines, lyric timing, spectrum resampling, transport glyphs. Checked by tools/reactor-check.mjs.

function clamp(v, a, b) { return Math.max(a, Math.min(b, v)) }

// layout.reactor.corner: "bottom-left" | "bottom-right" | "top-left" | "top-right" (short tl/tr/bl/br accepted)
function corner(value) {
    var s = String(value || "bottom-left").toLowerCase()
    var right = s.indexOf("right") >= 0 || s === "tr" || s === "br"
    var top = s.indexOf("top") >= 0 || s === "tl" || s === "tr"
    return { left: !right, top: top }
}

function pad2(n) { n = Math.max(0, Math.floor(Number(n) || 0)); return (n < 10 ? "0" : "") + n }
function fmt(sec) {
    var s = Math.max(0, Math.floor(Number(sec) || 0))
    var h = Math.floor(s / 3600), m = Math.floor((s % 3600) / 60)
    return (h > 0 ? h + ":" + pad2(m) : String(m)) + ":" + pad2(s % 60)
}
function wrap360(a) { return ((a % 360) + 360) % 360 }

// 0..1 around the dial, clockwise from 12 o'clock, for a point (dx, dy) from the centre (y down)
function ringFraction(dx, dy) {
    var a = Math.atan2(dy, dx) + Math.PI / 2
    if (a < 0) a += Math.PI * 2
    return a / (Math.PI * 2)
}

// one step of a scrub drag round the ring: a jump of more than half a turn is the pointer crossing 12 o'clock, so the
// scrub holds at the end it came from instead of wrapping (past the end stays at 1, back past the start stays at 0)
function scrubStep(prev, next) {
    var p = clamp(Number(prev) || 0, 0, 1), n = clamp(Number(next) || 0, 0, 1)
    if (n - p > 0.5) return 0
    if (p - n > 0.5) return 1
    return n
}
// is a point at distance d from the centre on the scrub ring (radius ringR, band ± half)?
function onRing(d, ringR, half) { return Math.abs(d - ringR) < half }

// radial ticks around (c, c): every `every`-th tick is longLen, the rest len (sandbox geometry.tickRing)
function tickRing(c, r, count, len, every, longLen) {
    var d = ""
    for (var i = 0; i < count; i++) {
        var a = (i / count) * Math.PI * 2 - Math.PI / 2, l = i % every === 0 ? longLen : len
        var ca = Math.cos(a), sa = Math.sin(a)
        d += "M " + (c + ca * r).toFixed(2) + " " + (c + sa * r).toFixed(2)
           + " L " + (c + ca * (r - l)).toFixed(2) + " " + (c + sa * (r - l)).toFixed(2) + " "
    }
    return d
}

// chamfered HUD plate with a notched top edge (sandbox drawPanelShape), drawn for a left corner; mirror for right
function panelPath(w, h) {
    var n = Math.round(w * 0.42), b = Math.round(w * 0.36)
    var p = [[0, 18], [18, 0], [n, 0], [n + 14, 12], [w - 22, 12], [w, 34], [w, h - 18], [w - 18, h], [b, h], [b - 12, h - 12], [12, h - 12], [0, h - 24]]
    return "M " + p.map(function (q) { return q[0] + " " + q[1] }).join(" L ") + " Z"
}
function hatchPath(w) {
    var n = Math.round(w * 0.42), d = ""
    for (var i = 0; i < 7; i++) {
        var x = n + 30 + i * 9
        d += "M " + x + " 4 L " + (x + 6) + " 4 L " + (x + 1) + " 11 L " + (x - 5) + " 11 Z "
    }
    return d
}

// index of the synced line sung at pos (-1 before the first)
function lineAt(lines, pos) {
    var lo = 0, hi = (lines || []).length - 1, ans = -1
    while (lo <= hi) {
        var mid = (lo + hi) >> 1
        if (lines[mid].t <= pos) { ans = mid; lo = mid + 1 } else hi = mid - 1
    }
    return ans
}
// karaoke wipe 0..1 across line i: done at 82 % of the gap to the next line (sandbox music.lyric)
function lineProgress(lines, i, pos) {
    if (!lines || i < 0 || i >= lines.length) return 0
    var t = lines[i].t, next = i + 1 < lines.length ? lines[i + 1].t : t + 4
    return clamp((pos - t) / (Math.max(0.4, next - t) * 0.82), 0, 1)
}

// linear resample of a 0..1 spectrum to n bins
function resample(spec, n) {
    var out = [], len = (spec || []).length
    for (var k = 0; k < n; k++) {
        if (!len) { out.push(0); continue }
        var f = (k / Math.max(1, n - 1)) * (len - 1), i = Math.floor(f), t = f - i
        var a = Number(spec[i]) || 0, b = Number(spec[Math.min(len - 1, i + 1)]) || 0
        out.push(clamp(a + (b - a) * t, 0, 1))
    }
    return out
}
function kick(spec) {
    if (!spec || !spec.length) return 0
    var n = Math.min(3, spec.length), s = 0
    for (var i = 0; i < n; i++) s += Number(spec[i]) || 0
    return clamp(s / n, 0, 1)
}

// the characters of a string, an emoji's two code units kept together (Qt's engine splits them in Array.from)
function chars(s) { return String(s || "").match(/[\ud800-\udbff][\udc00-\udfff]|[^]/g) || [] }

// the orbiting caption, repeated to fill exactly n characters
function ringText(parts, n) {
    var seg = parts.filter(function (p) { return String(p || "").trim() }).map(function (p) { return String(p).toUpperCase() }).join(" // ") + " // "
    if (seg.length < 6) seg = "NOTHING PLAYING // "
    if (chars(seg).length > n) return chars(seg).slice(0, n - 3).join("") + " … "   // too long for one turn: say so at the seam
    var s = ""
    while (s.length < n * 2) s += seg                    // whole characters: an emoji is two code units
    return chars(s).slice(0, n).join("")
}

// ── tendril bar (design/corner-reactor-handoff.md) ── all lengths in px, the bar grows away from the corner
var BAR_H = 108          // bar height: meta, transport + seek, visualiser, tabs
var BAR_R = 54           // rounded leading end
// dial centre offset from the corner edges: the orbit halo (1.31–1.64 r0) just reaches the screen edge, as in the prototype
function dialOffset(margin, r0) { return margin + r0 * 1.45 }
// usable bar length: the setting (layout.reactor.barLength, default 1400) capped to the screen beside the dial
function barLength(setting, screenW, start) {
    var want = Number(setting) > 0 ? Number(setting) : 1400
    return Math.max(240, Math.min(want, (Number(screenW) || 1920) - start - 24))
}
// the full-length bar rect beside a dial at (cx, cy): its inner end tucks 0.72 r0 under the dial
function barRect(cx, cy, r0, left, len) {
    var inner = r0 * 0.72
    return { x: left ? cx + inner : cx - inner - len, y: cy - BAR_H / 2, w: len, h: BAR_H }
}
// a channel's step target with a lead/lag after the toggle (t = seconds since it, delays already in seconds)
function lagTarget(open, t, delayOpen, delayClose) { return open ? (t > delayOpen ? 1 : 0) : (t > delayClose ? 0 : 1) }
// content segment i fades in as the bar's front passes it and its stagger slot has come; out at once
function contentTarget(open, bar, t, i, slot0, slotStep) { return open && bar > Math.min(0.85, 0.3 + 0.16 * i) && t > slot0 + slotStep * i ? 1 : 0 }
function approach(x, target, rate, dt) { return x + (target - x) * clamp(rate * dt, 0, 1) }
// spectrum dial: a short spread kick after opening, a swallow (pull-in) while closing
function kickAt(open, t, span) { return open && span > 0 ? clamp(1 - t / span, 0, 1) : 0 }
function swallowAt(open, t, from, to) { return !open && t > from && t < to ? Math.sin(Math.PI * (t - from) / (to - from)) : 0 }
// leading-end droplet stretch from the bar spring's velocity, and the edge ripple amplitude
function droplet(v) { return clamp((Number(v) || 0) * 28, -18, 46) }
function rippleAmp(bass, energy) { return 1.2 + 3.5 * bass + 2 * energy }
function energy(spec) {
    var n = (spec || []).length, s = 0
    for (var i = 0; i < n; i++) s += Number(spec[i]) || 0
    return n ? clamp(s / n, 0, 1) : 0
}
// 16 values from a spectrum starting at bin `from` (a mat4 uniform: ShaderEffect has no arrays)
function slice16(spec, from) {
    var out = []
    for (var i = 0; i < 16; i++) out.push(clamp(Number((spec || [])[from + i]) || 0, 0, 1))
    return out
}
// peak hold: each bin falls 0.5 per second unless the live level is higher
function peaks(prev, spec, dt) {
    var out = []
    for (var i = 0; i < 32; i++) out.push(Math.max(Number((spec || [])[i]) || 0, (Number((prev || [])[i]) || 0) - dt * 0.5))
    return out
}
// the seek bar's dot waveform: n stable heights (0..1) seeded by the track, so each song has its own silhouette
function waveHeights(n, seed) {
    var h = 0, s = String(seed || "")
    for (var k = 0; k < s.length; k++) h = (h * 31 + s.charCodeAt(k)) % 997
    var out = []
    for (var i = 0; i < n; i++)
        out.push(clamp((8 + 26 * Math.abs(Math.sin(i * 0.37 + h) * Math.cos(i * 0.11 + h * 0.5)) + 6 * (((i + h) * 7) % 5) / 5) / 40, 0.15, 1))
    return out
}
// album title key for owned/missing matching: case and punctuation insensitive
function albumKey(t) { return String(t || "").toLowerCase().replace(/[^a-z0-9]+/g, "") }
// release groups the library does not have (owned: titles from the library), newest first, at most n
function missingAlbums(all, owned, n) {
    var have = {}
    ;(owned || []).forEach(function (t) { have[albumKey(t)] = true })
    return (all || []).filter(function (a) { return a && a.title && !have[albumKey(a.title)] })
        .slice().sort(function (a, b) { return String(b.year || "").localeCompare(String(a.year || "")) }).slice(0, n)
}
// what a missing release is: "EP · 2022", "Album · 2019"
function releaseTag(a) {
    var ty = capital((a || {}).type) || "Album"
    if (/^ep$/i.test(ty)) ty = "EP"
    var y = String((a || {}).year || "")
    return y.length === 4 ? ty + " · " + y : ty
}

// ── bar sections ── the content row's blocks, in the user's order (layout.reactor.sections); the bar can fit them
var SECTIONS = ["meta", "transport", "vis", "tabs"]
var SECTION_W = { meta: 350, transport: 280, vis: 130, tabs: 560 }
var SECTION_MIN = { meta: 230, transport: 240, vis: 130, tabs: 480 }
var SECTION_GAP = 16                                      // between blocks (ReactorBar's row spacing)
var BAR_PAD = 110                                         // content margins: 66 by the dial, 44 at the far end
// keep known keys once each, in order; an empty or broken list falls back to all four
function normSections(list) {
    var out = []
    ;(Array.isArray(list) ? list : []).forEach(function (k) { if (SECTIONS.indexOf(k) >= 0 && out.indexOf(k) < 0) out.push(k) })
    return out.length ? out : SECTIONS.slice()
}
function _sum(s, widths) {
    var w = BAR_PAD + SECTION_GAP * (s.length - 1)
    s.forEach(function (k) { w += widths[k] })
    return w
}
// the bar length that just holds the sections (never so short that the settings page can't open over it)
function fitLength(list) { return Math.max(480, _sum(normSections(list), SECTION_W)) }
// the sections that fit a bar of this length: the visualiser goes first, then the lists, then now playing
function shownSections(list, len) {
    var s = normSections(list)
    ;["vis", "tabs", "meta"].forEach(function (k) {
        if (s.length > 1 && s.indexOf(k) >= 0 && _sum(s, SECTION_MIN) > len) s = s.filter(function (x) { return x !== k })
    })
    return s
}
// the source label: MPD's own long name is cut to three letters, the others keep theirs with a capital first letter
function playerName(identity) {
    var s = String(identity || "")
    return /music player daemon/i.test(s) ? "MPD" : s.charAt(0).toUpperCase() + s.slice(1)
}
// "1 song", "12 songs"
function count(n, one, many) { n = Math.max(0, Math.floor(Number(n) || 0)); return n + " " + (n === 1 ? one : many) }
function capital(s) { s = String(s || ""); return s.charAt(0).toUpperCase() + s.slice(1) }
// when an artist was active: "since 1998", "1998 to 2009"; a person's dates are a life, "born 1975", "1940 to 1980"
function years(info) {
    var a = String((info || {}).begin || "").slice(0, 4), b = String((info || {}).end || "").slice(0, 4)
    if (!a) return b ? "until " + b : ""
    return b ? a + " to " + b : (/person/i.test(String(info.type || "")) ? "born " : "since ") + a
}
function _script(n) { return n >= 0x5d0 && n < 0x2000 || n > 0x303f && n < 0xd800 || n >= 0xf900 && n < 0xfe00 }   // letters without case (Hebrew, Thai, CJK…), not emoji
// the first letter or digit of a title, for a card without a cover
function initial(title) {
    var all = chars(title)
    for (var i = 0; i < all.length; i++) {
        var c = all[i], up = c.toUpperCase()
        if (up !== c.toLowerCase() || /[0-9]/.test(c) || _script(c.charCodeAt(0))) return up
    }
    return "♪"
}
// move key by delta (-1 up / +1 down) within the full order; returns a new array
function moveSection(list, key, delta) {
    var s = Array.isArray(list) ? list.slice() : SECTIONS.slice(), i = s.indexOf(key), j = i + delta
    if (i < 0 || j < 0 || j >= s.length) return s
    s.splice(i, 1); s.splice(j, 0, key)
    return s
}
// the morph neck: a smooth union of the bar and the shelf (polynomial smooth min, same as the shader)
function smin(a, b, k) { var h = clamp(0.5 + 0.5 * (b - a) / k, 0, 1); return b * (1 - h) + a * h - k * h * (1 - h) }

// ── shelf, vinyl, visualiser modes ──
var SHELF_H = 250                                         // the shelf's height before its first list is known
var SHELF_HEAD = 75                                       // the shelf's own rows above its list, margins included
var SHELF_ROW = 50                                        // one list row and its gap
var SHELF_HINT = 24                                       // the keyboard hint under a list
var SHELF_MAX = SHELF_HEAD + SHELF_HINT + SHELF_ROW * 7   // seven whole rows
var visModes = ["dots", "bars", "mirror", "wave"]
function visIndex(name) { var i = visModes.indexOf(String(name || "")); return i < 0 ? 0 : i }
function nextVis(name) { return visModes[(visIndex(name) + 1) % visModes.length] }
// tonearm: the angle (deg, screen axes, y down) of an arm of length la pivoting at (px, py) from the record's centre
// so that its stylus sits at radius r; the swing that lands from outside the record
function armAngle(px, py, la, r) {
    var d = Math.sqrt(px * px + py * py)
    var c = clamp((d * d + la * la - r * r) / (2 * la * d), -1, 1)
    var toCentre = Math.atan2(-py, -px)
    return (toCentre + (px * py < 0 ? -1 : 1) * Math.acos(c)) * 180 / Math.PI
}
// the stylus radius over a track: outer groove 0.92 R at the start, run-out 0.5 R at the end
function grooveRadius(R, prog) { return R * (0.92 - 0.42 * clamp(Number(prog) || 0, 0, 1)) }

// transport glyphs on a 14x14 grid (solid: filled)
var glyphs = {
    play: { d: "M 4 2.5 L 11.5 7 L 4 11.5 Z", solid: true },
    pause: { d: "M 3.5 2.5 L 6 2.5 L 6 11.5 L 3.5 11.5 Z M 8 2.5 L 10.5 2.5 L 10.5 11.5 L 8 11.5 Z", solid: true },
    prev: { d: "M 2.5 2.5 L 4.5 2.5 L 4.5 11.5 L 2.5 11.5 Z M 11.5 2.5 L 5 7 L 11.5 11.5 Z", solid: true },
    next: { d: "M 9.5 2.5 L 11.5 2.5 L 11.5 11.5 L 9.5 11.5 Z M 2.5 2.5 L 9 7 L 2.5 11.5 Z", solid: true },
    shuffle: { d: "M 1.5 4 L 4.5 4 L 9.5 10 L 12.5 10 M 1.5 10 L 4.5 10 L 9.5 4 L 12.5 4 M 10.5 2 L 12.5 4 L 10.5 6 M 10.5 8 L 12.5 10 L 10.5 12", solid: false },
    loop: { d: "M 2 7 L 2 5 L 3.5 3.5 L 11.5 3.5 M 9.5 1.5 L 11.5 3.5 L 9.5 5.5 M 12 7 L 12 9 L 10.5 10.5 L 2.5 10.5 M 4.5 8.5 L 2.5 10.5 L 4.5 12.5", solid: false },
    heartOff: { d: "M 7 12.2 L 2.2 7.2 C 0.6 5.5 1.4 2.4 4 2.4 C 5.3 2.4 6.3 3.2 7 4.3 C 7.7 3.2 8.7 2.4 10 2.4 C 12.6 2.4 13.4 5.5 11.8 7.2 Z", solid: false },
    heart: { d: "M 7 12.2 L 2.2 7.2 C 0.6 5.5 1.4 2.4 4 2.4 C 5.3 2.4 6.3 3.2 7 4.3 C 7.7 3.2 8.7 2.4 10 2.4 C 12.6 2.4 13.4 5.5 11.8 7.2 Z", solid: true }
}
