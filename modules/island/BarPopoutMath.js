.pragma library
.import "../../components/ContinuousCorner.js" as CC

// BarPopoutMath — the geometry and the small rules behind the panels that grow out of a bar (BarPopoutStage, Bento).
// Pure functions, no QML. What the pointer means for an open panel is in PopoutIntent.js.

function size(v) { return Math.max(0, Number(v) || 0) }        // a length: never negative, never NaN
function within(v, lo, hi) { return Math.max(lo, Math.min(hi, v)) }

// Left edge of a panel centred on `middle` that keeps `pad` px, and room for its flare, clear at both screen ends.
function clampedCenterX(middle, panelW, screenW, flare, pad) {
    const margin = size(flare) + (pad === undefined ? 6 : pad), w = size(panelW)
    const last = Math.max(margin, size(screenW) - w - margin)
    return Math.round(within((Number(middle) || 0) - w / 2, margin, last))
}

// A flare curves along the panel's side, so it is never taller than the straight part of that side that shows.
function flareRadius(flare, panelY, panelH, corner, edgeY, isBottom) {
    const top = Number(panelY) || 0, edge = Number(edgeY) || 0
    const straight = isBottom ? edge - top : top + size(panelH) - edge
    return within(straight - size(corner), 0, size(flare))
}

function shoulderRise(fl) {
    if (!fl) return 0
    return Math.max(
        fl.leftShoulder ? Math.max(fl.leftShoulder.s, fl.leftShoulder.rise || 0) : 0,
        fl.rightShoulder ? Math.max(fl.rightShoulder.s, fl.rightShoulder.rise || 0) : 0,
        fl.leftFlush || 0,
        fl.rightFlush || 0
    )
}

// A panel edge that lands on its island's rounded corner has no straight run to flare into: slide the panel until that
// edge is flush with the island's wall. reach: the corner plus the flare it would need.
function flushWithHost(x, w, hx1, hx2, reach) {
    const l = x - hx1, r = hx2 - (x + w)
    const dl = l > 0 && l < reach ? -l : 0, dr = r > 0 && r < reach ? r : 0
    if (dl && dr) return Math.round(-dl <= dr ? x + dl : x + dr)
    return Math.round(x + dl + dr)
}

// How one side of a panel meets the island it hangs from. `reach` is how far the island goes on past the panel on that
// side (negative: the panel is the wider one). Returns one of: a flare curving out along the island, a shoulder stepping
// out of the island's wall, or, with the two walls in line, the height over which the panel fills its rounded corner.
function sideJoin(reach, wall, r, round) {
    if (!isFinite(reach)) return { flare: r, shoulder: null, flush: 0 }
    if (reach < -2) {
        const step = Math.min(r, -reach / 2)
        return { flare: 0, shoulder: { hx: wall, s: step, rise: Math.max(step, round) }, flush: 0 }
    }
    if (reach <= 2 && round > 0) return { flare: 0, shoulder: null, flush: round }
    return { flare: within(reach, 0, r), shoulder: null, flush: 0 }
}

// Both sides of a panel at panelX on an island from hostX1 to hostX2. A bar that runs on past the panel gets full flares.
function sideFlares(flare, panelX, panelW, hostX1, hostX2, continuous, maxR, hostCorner) {
    const r = Math.min(size(flare), size(maxR)), round = Math.min(size(hostCorner), 20)
    const x = Number(panelX) || 0, wall1 = Number(hostX1), wall2 = Number(hostX2)
    let l = { flare: r, shoulder: null, flush: 0 }, e = l
    if (r > 0 && !continuous) {
        l = sideJoin(x - wall1, wall1, r, round)
        e = sideJoin(wall2 - x - (Number(panelW) || 0), wall2, r, round)
    }
    return { left: l.flare, right: e.flare, leftShoulder: l.shoulder, rightShoulder: e.shoulder, leftFlush: l.flush, rightFlush: e.flush }
}

// ── the outline ───────────────────────────────────────────────────────────────────────────────────────────────────
// Every outline is one side drawn twice: a list of points from the bar's edge down to the middle of the far edge, then
// the same list mirrored and walked back. Points are in top-bar coordinates (y grows away from the bar) and measured
// from the panel's own side wall (x grows into the panel). turn: undefined = straight, 0 = round corner, 1 = hollow.
function sidePoints(join, flare, edge, far, corner) {
    const step = join.shoulder, pts = []
    const add = (x, y, turn) => pts.push({ x: x, y: y, turn: turn })
    if (step) {                                    // out of the island's wall, along its lower edge, round into our side
        const up = Math.max(step.s, Number(step.rise) || 0), own = within(step.in - step.s, 0, corner)
        add(step.in, edge - up)
        if (up > step.s + 0.5) add(step.in, edge - step.s)
        add(step.in - step.s, edge, 1)
        add(own > 0.5 ? own : 0, edge)
        if (own > 0.5) add(0, edge + own, 0)
    } else if (join.flush > 0) {                   // straight on from the island's wall
        add(0, edge - join.flush)
        add(0, edge)
    } else {                                       // a flare off the bar's edge
        add(-flare, edge)
        if (flare > 0.5) add(0, edge + flare, 1)
    }
    add(0, far - corner)
    if (corner > 0.5) add(corner, far, 0)
    return pts
}

// Turns points into a path. at(): where a point is on the screen; flip: 1 when that mirrors it, which turns curves round.
function tracePoints(pts, at, flip, chamfered) {
    const num = v => Number(v).toFixed(2)
    let from = at(pts[0]), d = "M" + num(from[0]) + "," + num(from[1])
    for (let i = 1; i < pts.length; i++) {
        const p = pts[i], to = at(p)
        d += p.turn === undefined || chamfered ? " L" + num(to[0]) + "," + num(to[1])
                                               : CC.arc(from[0], from[1], to[0], to[1], p.turn === flip ? 0 : 1, num)
        from = to
    }
    return d
}

// The outline of a panel at a bar's edge: { fill: closed under the bar, stroke: open, along the panel only }.
// shoulders: what sideFlares() returned, or { detached: true } for a panel that floats clear of the bar.
function panelSvg(panelX, panelY, panelW, panelH, barEdge, overlap, rL, rR, corner, isBottom, shoulders, chamfered) {
    if (!(panelW > 0 && panelH > 0)) return { fill: "", stroke: "" }
    const edge = Number(barEdge) || 0, x1 = panelX + panelW, sh = shoulders || {}
    const flip = isBottom ? 1 : 0, y = v => isBottom ? 2 * edge - v : v
    const near = isBottom ? 2 * edge - panelY - panelH : panelY, far = near + panelH
    const most = chamfered ? 0.45 : 0.5, c = Math.max(0, Math.min(corner, panelW * most, panelH * most))
    const side = (step, flush, flare, inward) => sh.detached
        ? [{ x: c, y: near }, { x: 0, y: near + c, turn: 0 }, { x: 0, y: far - c }, { x: c, y: far, turn: 0 }]
        : sidePoints({ shoulder: step ? { in: inward(step.hx), s: step.s, rise: step.rise } : null, flush: step ? 0 : flush || 0 }, flare, edge, far, c)
    const left = side(sh.leftShoulder, sh.leftFlush, rL, hx => hx - panelX).map(p => ({ x: panelX + p.x, y: p.y, turn: p.turn }))
    const right = side(sh.rightShoulder, sh.rightFlush, rR, hx => x1 - hx).map(p => ({ x: x1 - p.x, y: p.y, turn: p.turn }))
    // walked back, a point is reached by the turn that used to lead away from it; mirrored as well, the turn stays itself
    const back = right.map((p, i) => ({ x: p.x, y: p.y, turn: i + 1 < right.length ? right[i + 1].turn : undefined })).reverse()
    const stroke = tracePoints(left.concat(back), p => [p.x, y(p.y)], flip, chamfered)
    if (sh.detached) return { fill: stroke + " Z", stroke: stroke + " Z" }
    // The fill goes on under the bar: over the overlap, or a 1.5 px strip so no wallpaper shows at the join. Beside a
    // shoulder it rises behind the island to the shoulder's top, so the island's cut-away corners show panel, not
    // wallpaper. That top is a whole pixel: the island's own fill stops there (BarPopoutSeam fillTop), and a half-covered
    // row reads as a line.
    const rise = shoulderRise(shoulders), under = Math.min(near, edge) - Math.max(overlap > 0 ? overlap : 1.5, rise)
    const top = rise > 0 && !isBottom ? Math.floor(under) : under, a = left[0], b = back[back.length - 1]
    const lid = [[b.x, Math.min(b.y, top)], [b.x, top], [a.x, top], [a.x, Math.min(a.y, top)]]
    return { fill: stroke + lid.map(p => " L" + p[0].toFixed(2) + "," + y(p[1]).toFixed(2)).join("") + " Z", stroke: stroke }
}

// The corners of a panel follow its bar's; a really round bar gets really round panels.
function panelCorner(barRadius) {
    const r = Math.max(0, Number(barRadius === undefined || barRadius === null ? 8 : barRadius) || 0)
    return Math.min(r >= 20 ? 26 : 18, Math.max(4, Math.round(r) + 4))
}

// revealOpacity / revealScale: keep identical to services/Theme.qml revealOpacity / revealScale (same maths, Theme's
// current style). pop: scale 60 % -> 100 % and opacity 0 -> 1 (1.4x, so it is opaque by 70 % open); zoom: scale 110 %
// -> 100 %, same fade; fade: the fade alone; slide (Bouncy too): neither.
function revealOpacity(p, style, reducedMotion) {
    if (reducedMotion || !style || style === "slide") return 1
    return Math.max(0, Math.min(1, (Number(p) || 0) * 1.4))
}

function revealScale(p, style, reducedMotion) {
    if (reducedMotion) return 1
    const v = Number(p) || 0
    if (style === "pop") return 0.6 + 0.4 * v
    if (style === "zoom") return 1.1 - 0.1 * Math.min(1, v)
    return 1
}

// The notch (top/bottom edge) whose span holds x, centred in a bar box starting at bx, bw wide: { cx, w } or null.
function notchAt(list, bx, bw, x) {
    const l = list || []
    for (let i = 0; i < l.length; i++) {
        const n = l[i]
        if (n.edge === "left" || n.edge === "right") continue
        const w = Number(n.width) || 0, pos = Number(n.pos)
        const cx = pos > 1 ? bx + pos : bx + (pos || 0.5) * bw
        if (w > 0 && Math.abs(x - cx) <= w / 2) return notchInfo(n, cx, w)
    }
    return null
}

// a notch as the popout sees it: centre, width, live depth and slope, and the flat bottom between the slopes
function notchInfo(n, cx, w) {
    const slope = Math.max(0, Math.min(w / 2, Number(n.slope) || 12))
    return { cx: cx, w: w, depth: Math.max(0, Number(n.depth) || 0), slope: slope,
             flatX1: cx - w / 2 + slope, flatX2: cx + w / 2 - slope, docked: Array.isArray(n.modules) && n.modules.length > 0 }
}

// Does the panel take over the whole notch (hang centred on it, wide enough to swallow both slopes)? Only when it would
// not fit on the notch's flat bottom beside its own flares, or the module sits on a slope. Otherwise it hangs from the
// flat bottom under the module like any bar edge: a 360 px panel under a 980 px notch is not stretched to 1000 px.
function notchSwallows(nf, moduleX, panelW, flare) {
    if (!nf) return false
    const f = Math.max(0, Number(flare) || 0), pw = Math.max(0, Number(panelW) || 0)
    if (pw + 2 * f + 8 > nf.flatX2 - nf.flatX1) return true
    return !(moduleX >= nf.flatX1 && moduleX <= nf.flatX2)
}

// the panel centre under a module on a notch's flat bottom, kept clear of both slopes (flares included)
function centerOnNotchFlat(nf, moduleX, panelW, flare) {
    const half = Math.max(0, Number(panelW) || 0) / 2 + Math.max(0, Number(flare) || 0) + 2
    const lo = nf.flatX1 + half, hi = nf.flatX2 - half
    return lo > hi ? nf.cx : Math.max(lo, Math.min(hi, Number(moduleX) || 0))
}

// The same on a pill round `cx`: under the module, but clear of the pill's round ends. A pill too short for it: its middle.
function centerOnPill(cx, pillW, pillH, moduleX, panelW, flare) {
    const flat = Math.max(0, (Number(pillW) || 0) - (Number(pillH) || 0)) / 2
    return centerOnNotchFlat({ cx: cx, flatX1: cx - flat, flatX2: cx + flat }, moduleX, panelW, flare)
}

// Hover opens a module's popout, except over a notch bay that holds modules (a dock): the panel would grow out of
// that bay and cover what the pointer is heading for, so those triggers open on click only.
// a module on the prism island opens its island on click only: rolling or flicking the prism must not pop islands open
function inPrism(item) {
    for (let p = item; p; p = p.parent) if (p.isPrismIsland === true) return true
    return false
}

function hoverOpens(notch) {
    return !(notch && notch.docked)
}

// a wide bay (the workspace overview) always joins the notch nearest the bar's centre, wherever its module sits
function centralNotch(list, bx, bw) {
    let best = null, bd = Infinity
    const l = list || []
    for (let i = 0; i < l.length; i++) {
        const n = l[i]
        if (n.edge === "left" || n.edge === "right") continue
        const w = Number(n.width) || 0
        if (w <= 0) continue
        const pos = Number(n.pos), cx = pos > 1 ? bx + pos : bx + (pos || 0.5) * bw
        const d = Math.abs(cx - (bx + bw / 2))
        if (d < bd) { bd = d; best = notchInfo(n, cx, w) }
    }
    return best
}

// One rule for every panel that opens from a notched bar edge (BarPopoutStage's module islands and Bento): a panel
// whose mouth (body + flares) touches a notch hangs from that notch's floor, and the notch widens with the panel
// (notchReach, applied by NotchMotionHost) until the whole mouth sits on its flat floor. A mouth clear of every notch
// hangs from the bar's flat edge. Bays come from the bar's motion list (no popout growth), so the rule never feeds
// back into itself.
function notchRun(n, w, depth) {   // how far a side of the floor is from the notch's end: slope, or the concave curve's run
    const s = Math.max(0, Math.min(w * 0.45, Number(n.slope !== undefined ? n.slope : depth) || 0))
    if (n.curve !== "concave") return s
    return Math.max(s, Math.min(Math.max(0, Number(n.radius) || 0), depth * 2.2, w * 0.45))
}

// the notch (bar frame) whose span the mouth [m1, m2] overlaps most: { i, x0, x1, cx, depth, run, reachRun, m1, m2 } or null
function notchJoin(list, bx, bw, m1, m2) {
    const l = list || []
    let best = null, bestOv = 0
    for (let i = 0; i < l.length; i++) {
        const n = l[i]
        if (!n || n.edge === "left" || n.edge === "right") continue
        const w = Number(n.width) || 0, d = Math.max(0, Number(n.depth) || 0)
        if (w <= 0 || d <= 0) continue
        const pos = Number(n.pos), cx = bx + (pos > 1 ? pos : (isFinite(pos) ? pos : 0.5) * bw)
        const x0 = Math.max(bx, cx - w / 2), x1 = Math.min(bx + bw, cx + w / 2)
        const ov = Math.min(m2, x1) - Math.max(m1, x0)
        if (ov <= 0 || ov <= bestOv) continue
        bestOv = ov
        // once widened the 0.45-width clamp no longer bites, so reach with the notch's own slope / curve run
        best = { i: i, x0: x0, x1: x1, cx: cx, depth: d, run: notchRun(n, x1 - x0, d), reachRun: notchRun(n, 1e6, d), m1: m1, m2: m2 }
        if (n.curve !== "concave" && Number(n.radius) > 0) best.pad = 4 + Number(n.radius) * 0.6      // clear of the notch's own round corner
    }
    return best
}

// notchJoin on a live bar, with T: the notch floor's distance in bar coordinates (top bars: from the top)
// pad: flat floor left beside the mouth (4); 0 for a cut look, where the slope runs straight into the panel's side
function notchJoinFor(bar, m1, m2, pad) {
    if (!bar || bar.shape !== "notch" || bar.pillMode || !bar.chassis || !(m2 > m1)) return null
    const c = bar.chassis, j = notchJoin(bar.motionNotchList || bar.notchList, c.x, c.width, m1, m2)
    if (!j) return null
    const gap = ((bar.isRuler || bar.attach === "flush") ? 0 : (Number(bar.inset) || 0)) + (Number(bar.floatRimY) || 0)
    const edge = gap + (Number(bar.barH) || 0) + j.depth
    j.T = bar.isBottom ? bar.height - edge : edge
    if (pad !== undefined) j.pad = pad
    return j
}

// A panel under a prism wing (BarGeometry.isWings): the wing at rest, as a notch the panel grows out of (grownSpan), and how
// wide it must become to hold the panel between its slants, free of its neighbours. wing: "left" | "center" | "right"
// passing: the panel is on its way from one wing to another (PopoutTravel). Each wing it touches opens as far as the panel is under
// it; none asks where its neighbours end, for they move at the same time.
function wingJoinFor(bar, wing, m1, m2, passing) {
    const at = (bar && bar.wingBoxes || {})[wing], prism = at ? at.prism : null
    if (!prism || !(prism.slant > 0) || !(m2 > m1)) return null
    const w = prism.restW, mid = at.x + at.width / 2, s = prism.slant, box = bar.wingBoxes, free = 12
    if (passing) {
        const x0 = wing === "left" ? 0 : wing === "right" ? bar.width - w : mid - w / 2, under = Math.min(m2, x0 + w) - Math.max(m1, x0)
        const most = wing === "left" ? m2 + s : wing === "right" ? bar.width - m1 + s : 2 * Math.max(mid - m1, m2 - mid) + 2 * s
        const f = Math.max(0, Math.min(1, under / (0.5 * Math.min(w, m2 - m1))))
        return { wing: wing, want: w + Math.max(0, Math.min(most, bar.width / 2) - w) * f }
    }
    if (wing === "left") return { wing: wing, x0: -s, x1: w, cx: w / 2, reachRun: s, pad: 0, want: Math.max(w, Math.min(m2 + s, box.center.x - free)) }
    if (wing === "right") return { wing: wing, x0: bar.width - w, x1: bar.width + s, cx: bar.width - w / 2, reachRun: s, pad: 0, want: Math.max(w, Math.min(bar.width - m1 + s, bar.width - box.center.x - box.center.width - free)) }
    const room = 2 * Math.min(mid - box.left.x - box.left.width, box.right.x - mid) - 2 * free
    return { wing: wing, x0: mid - w / 2, x1: mid + w / 2, cx: mid, reachRun: s, pad: 0, want: Math.max(w, Math.min(2 * Math.max(mid - m1, m2 - mid) + 2 * s, room)) }
}

// How far a notch has widened for a panel that is p open (0..1). slide: the panel's own width follows it, leading its
// height, so it opens out before it drops. Other styles draw the finished panel, scaled or faded: wide enough for that.
function growth(p, style) {
    const v = Math.max(0, Math.min(1, Number(p) || 0))
    return style && style !== "slide" ? Math.min(1, v * 8) * Math.min(1, revealScale(v, style, false)) : 1 - (1 - v) * (1 - v)
}

// The sides a sliding panel is drawn at while it opens. On a notch it starts as wide as the notch's floor and widens
// with it (g = growth(p) drives both, NotchMotionHost and this), so its shoulders sit on the floor at every step; off a
// notch it has its full width from the start. fl: the room its shoulders take on each side.
function grownSpan(j, x0, x1, fl, g) {
    if (!j || g >= 1) return { x0: x0, x1: x1 }
    const room = j.reachRun + (j.pad === undefined ? 4 : j.pad) + Math.max(0, Number(fl) || 0)
    let s0 = Math.max(x0, j.x0 + room), s1 = Math.min(x1, j.x1 - room)
    if (s1 - s0 < 24) { const mid = Math.max(x0 + 12, Math.min(x1 - 12, j.cx)); s0 = mid - 12; s1 = mid + 12 }
    return { x0: Math.round(s0 + (x0 - s0) * g), x1: Math.round(s1 + (x1 - s1) * g) }
}

// the span (bar frame) notch j must widen to so its mouth sits on the flat floor, kept inside [lo, hi]; null: it already does
function notchReach(j, lo, hi, pad) {
    if (!j) return null
    const p = pad !== undefined ? pad : j.pad !== undefined ? j.pad : 4
    const x0 = Math.max(lo, Math.min(j.x0, j.m1 - j.reachRun - p)), x1 = Math.min(hi, Math.max(j.x1, j.m2 + j.reachRun + p))
    // a bar end in the way: no room for the full slope / curve, so it tightens to what fits while the panel is open
    let room = Infinity
    if (x0 <= lo + 0.01 && j.m1 - j.reachRun - p < lo) room = Math.min(room, j.m1 - lo)
    if (x1 >= hi - 0.01 && j.m2 + j.reachRun + p > hi) room = Math.min(room, hi - j.m2)
    const out = { i: j.i, x0: x0, x1: x1 }
    if (room < j.reachRun) out.run = Math.max(0, room)
    return x0 < j.x0 - 0.5 || x1 > j.x1 + 0.5 || out.run !== undefined ? out : null
}
