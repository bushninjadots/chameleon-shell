.pragma library
.import "../launcher/InkformEngine.js" as IE

// InkFx — the Inkform rim effect, shared by the dropdown terminal (DropInk) and app windows (WindowInk).
// An orb (InkOrb, the search's living C-ring) blooms inside the top of a rectangle, pulls ink dust in from around it,
// and sends ink grains out on the engine's curled flights to assemble the rectangle's rim, top centre first, down
// both sides, across the bottom; they settle and fade into the real border. Closing flies the rim back into the orb.
// Everything is timed on a 1000-unit choreography scaled to the effect's duration (e.k = dur / 1000).
// With attachIcon() the orb is replaced by the app's icon made of ink dots: the dots gather into the icon, the dust and
// the rim's grains fly into / out of the icon's dots instead of the ring (the caller hides its InkOrb).

// the rim as one path from the top centre: out to a top corner, down the side, in along the bottom
function rimPoint(r, cx, d, dir) {
    var hw = r.width / 2 + 1
    if (d <= hw) return [cx + dir * d, r.y - 1]
    if (d <= hw + r.height + 2) return [cx + dir * hw, r.y - 1 + (d - hw)]
    return [cx + dir * (hw - (d - hw - r.height - 2)), r.y + r.height + 1]
}

// rect {x,y,width,height}; o: { orbR, orbInset, maxGrains, dust, dustArea {x,y,width,height}, lite }
// lite: no grain / dust lists, only their counts and spacing (WindowInk draws them on the GPU, shaders/ink-grains.vert)
function make(rect, open, dur, o) {
    o = o || {}
    var cx = rect.x + rect.width / 2, cy = rect.y + (o.orbInset || 30)
    var half = rect.width / 2 + 1 + rect.height + 2 + rect.width / 2 + 1
    var step = Math.max(3.2, half * 2 / (o.maxGrains || 1800)), n = Math.floor(half / step)
    if (o.lite) {
        var ar = o.dustArea || rect
        return { rect: rect, area: Qt.rect(ar.x, ar.y, ar.width, ar.height), cx: cx, cy: cy, open: open, dur: Math.max(1, dur),
                 k: Math.max(1, dur) / 1000, orbR: o.orbR || 22, nHalf: n, step: step, nDust: o.dust || 140, born: o.born || 0 }
    }
    var seeds = IE.createParticles(900, 0x44524F50), grains = []
    for (var i = 0; i < n; i++) for (var s = 0; s < 2; s++) {
        var dir = s ? 1 : -1, pt = rimPoint(rect, cx, i * step, dir), p = seeds[grains.length % seeds.length], order = i / n
        grains.push({ x: pt[0], y: pt[1], order: order, p: p, delay: 140 + order * 430 + p.s * 40,
                      flight: 230 + order * 120 + p.o * 60, bend: (p.o - 0.5) * 120, size: 1.1 + p.s * 0.9 })
    }
    var area = o.dustArea || rect, dust = [], dseeds = IE.createParticles(Math.max(60, o.dust || 360), 0x44555354)
    for (var j = 0; j < (o.dust || 360) && j < dseeds.length; j++) {
        var q = dseeds[j]
        dust.push({ x: area.x + q.a * area.width, y: area.y + q.s * area.height, delay: q.o * 260, flight: 360 + q.s * 220, bend: (q.o - 0.5) * 160, p: q })
    }
    return { rect: rect, area: Qt.rect(Math.min(area.x, rect.x), Math.min(area.y, rect.y), Math.max(area.width, rect.width), Math.max(area.height, rect.height)), cx: cx, cy: cy, open: open, dur: Math.max(1, dur), k: Math.max(1, dur) / 1000, orbR: o.orbR || 22,
             grains: grains, dust: dust, born: o.born || 0 }
}

function mix(a, b, t) {
    return "rgb(" + Math.round((a.r + (b.r - a.r) * t) * 255) + "," + Math.round((a.g + (b.g - a.g) * t) * 255) + "," + Math.round((a.b + (b.b - a.b) * t) * 255) + ")"
}

// pts: IconSampler dots [nx, ny, r, g, b]; original: the icon's own colours, else its brightness on the theme
// (dark → secondary, mid → primary, light → text). The icon floats just above the window's top edge, centred;
// a window right under the bar (no room above, the bar would cover it) gets it tucked just inside its top edge.
function attachIcon(e, pts, original, primary, secondary, text) {
    var S = Math.round(e.orbR * 1.8), dots = []
    e.cy = e.rect.y >= S + 60 ? e.rect.y - S / 2 - 6 : e.rect.y + S / 2 + 6
    for (var i = 0; i < pts.length; i++) {
        var p = pts[i], l = (p[2] * 0.3 + p[3] * 0.59 + p[4] * 0.11) / 255, ang = i * 2.399963, far = 26 + (i * 7919 % 37)
        dots.push({ dx: (p[0] - 0.5) * S, dy: (p[1] - 0.5) * S, sx: Math.cos(ang) * far, sy: Math.sin(ang) * far,
                    col: original ? "rgb(" + p[2] + "," + p[3] + "," + p[4] + ")"
                                  : (l < 0.5 ? mix(secondary, primary, l * 2) : mix(primary, text, (l - 0.5) * 2)) })
    }
    e.icon = dots
    return e
}

// the GPU path: only where the icon floats (the same rule as attachIcon); the shader reads the icon texture itself
function placeIcon(e) {
    var S = Math.round(e.orbR * 1.8)
    e.cy = e.rect.y >= S + 60 ? e.rect.y - S / 2 - 6 : e.rect.y + S / 2 + 6
    e.hasIcon = true
    return e
}

// where icon dot i sits at bloom a (0..1): flown in from a scatter around the centre, breathing slightly
function iconPoint(e, i, a, time) {
    var d = e.icon[i % e.icon.length], ea = 1 - Math.pow(1 - a, 3), sc = 0.6 + 0.4 * ea
    return [e.cx + d.dx * sc + d.sx * (1 - ea) + 0.5 * Math.sin(time * 2.2 + i), e.cy + d.dy * sc + d.sy * (1 - ea)]
}

// the orb blooms fast, holds, folds away at the end; on close it shrinks once the grains are in
function orbScale(e, ms) {
    var u = ms / e.dur
    if (u >= 1) return 0
    return e.open ? (u < 0.15 ? 1 - Math.pow(1 - u / 0.15, 3) : u > 0.78 ? Math.max(0, 1 - (u - 0.78) / 0.22) : 1)
                  : (u < 0.1 ? u / 0.1 : u > 0.7 ? Math.max(0, 1 - (u - 0.7) / 0.3) : 1)
}

// alpha ramps (21 steps) per colour, cached on the effect: no colour string is built per grain per frame
function ramp(e, slot, c) {
    var key = slot + c.r + "," + c.g + "," + c.b, r = e["_r" + slot]
    if (r && r.key === key) return r
    r = []; r.key = key
    for (var i = 0; i <= 20; i++) r.push(rgba(c, i / 20))
    e["_r" + slot] = r
    return r
}
function rgba(c, a) { return "rgba(" + Math.round(c.r * 255) + "," + Math.round(c.g * 255) + "," + Math.round(c.b * 255) + "," + Math.max(0, Math.min(1, a)) + ")" }

// paint one effect at ms into it; primary / text: Qt colors; time: the orbs' living time
function paint(c, e, ms, time, primary, text) {
    var u = ms / e.dur, t = ms / e.k, os = orbScale(e, ms), R = e.orbR * Math.max(0.2, os)
    if (u >= 1) return
    var icon = e.icon && e.icon.length ? e.icon : null, rp = ramp(e, "p", primary), rt = ramp(e, "t", text)
    function ra(r, a) { return r[Math.max(0, Math.min(20, Math.round(a * 20)))] }
    function home(p, i) { return icon ? iconPoint(e, i, os, time) : IE.ringHome(p, e.cx, e.cy, R, time) }
    function fly(ox, oy, tx, ty, v, bend) {
        var dx = tx - ox, dy = ty - oy, ln = Math.hypot(dx, dy) || 1, curl = Math.sin(Math.PI * v) * bend
        return [ox + dx * v - dy / ln * curl, oy + dy * v + dx / ln * curl]
    }
    // 1. ink dust pulled into the orb, accelerating (the search's pullFromBackground ease)
    for (var j = 0; j < e.dust.length; j++) {
        var d = e.dust[j], v = (t - d.delay) / d.flight
        if (v <= 0 || v >= 1) continue
        if (!e.open) v = 1 - v
        var hm = home(d.p, j * 13), pt = fly(d.x, d.y, hm[0], hm[1], v * v, d.bend)
        var a = Math.min(v * 4, (1 - v) * 3 + 0.2)
        c.fillStyle = d.p.o > 0.65 ? ra(rp, 0.55 * a) : ra(rt, 0.42 * a)
        var sz = 0.9 + d.p.s * 1.1; c.fillRect(pt[0], pt[1], sz, sz)
    }
    // 1b. the icon itself, its dots gathering in as the orb would bloom and scattering as it folds
    if (icon && os > 0.01) {
        c.globalAlpha = Math.min(1, os * 1.2)
        for (var m = 0; m < icon.length; m++) {
            var ip = iconPoint(e, m, os, time)
            c.fillStyle = icon[m].col; c.fillRect(ip[0] - 1, ip[1] - 1, 2, 2)
        }
        c.globalAlpha = 1
    }
    // 2. the rim's grains: out of the orb's ring, along a curl, onto the rim; settle and fade (open), or back (close)
    var settle = e.open ? Math.max(0, (u - 0.8) / 0.2) : 0
    for (var i = 0; i < e.grains.length; i++) {
        var g = e.grains[i]
        var w = e.open ? Math.min(1, Math.max(0, (t - g.delay) / g.flight))
                       : 1 - Math.min(1, Math.max(0, (t - (1 - g.order) * 260) / g.flight))
        if (w <= 0) continue
        var ee = w * w * (3 - 2 * w), h = home(g.p, i), q = fly(h[0], h[1], g.x, g.y, ee, g.bend)
        var landed = w >= 1, al = (landed ? 0.95 : 0.3 + 0.65 * ee) * (1 - settle)
        if (icon && !landed) { c.globalAlpha = al; c.fillStyle = icon[i % icon.length].col }   // grains carry the icon's colour out
        else c.fillStyle = landed || g.p.o > 0.7 ? ra(rp, al) : ra(rt, al)
        var gs = landed ? 1.3 : g.size; c.fillRect(q[0] - gs / 2, q[1] - gs / 2, gs, gs)
        c.globalAlpha = 1
    }
    // 3. the orb's splash as it blooms (the search's prism burst)
    var sp = e.open ? u / 0.3 : -1
    if (sp > 0 && sp < 1) {
        var es = 1 - Math.pow(1 - sp, 3)
        c.strokeStyle = rgba(primary, (1 - sp) * 0.5); c.lineWidth = 1
        c.beginPath(); c.arc(e.cx, e.cy, e.orbR * (0.9 + 2.4 * es), 0, Math.PI * 2); c.stroke()
        c.fillStyle = rgba(primary, (1 - sp) * 0.9)
        for (var k = 0; k < 56; k++) {
            var ang = (k / 56) * Math.PI * 2 + (k % 3) * 0.11, r = e.orbR * 0.85 + (0.55 + ((k * 37) % 10) / 10) * es * e.orbR * 2.4
            c.fillRect(e.cx + Math.cos(ang) * r, e.cy + Math.sin(ang) * r, 2.2, 2.2)
        }
    }
}
