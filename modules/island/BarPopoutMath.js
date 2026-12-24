.pragma library
.import "../../components/ContinuousCorner.js" as CC

// BarPopoutMath — pure geometry, timing, and hover-intent math for BarPopoutStage (chameleon-x3l).
// Adapted from quickshell-dots Popouts.qml + Bar.qml, generalized for top + bottom Chameleon bars.

function revealDuration(open, panelHeight, speed, reducedMotion) {
    if (reducedMotion || !(speed > 0)) return 0
    const h = Math.max(0, Number(panelHeight) || 0)
    const base = open ? (240 + 0.45 * h) : (230 + 0.4 * h)
    return Math.round(base * speed)
}

function clampedCenterX(drawnCenter, panelW, rootW, flare, pad) {
    const p = pad === undefined ? 6 : pad
    const f = Math.max(0, Number(flare) || 0)
    const w = Math.max(0, Number(panelW) || 0)
    const rw = Math.max(0, Number(rootW) || 0)
    const lo = f + p
    const hi = Math.max(lo, rw - w - f - p)
    return Math.round(Math.max(lo, Math.min(hi, (Number(drawnCenter) || 0) - w / 2)))
}

function flareRadius(flare, panelY, panelH, corner, edgeY, isBottom) {
    const f = Math.max(0, Number(flare) || 0)
    const y = Number(panelY) || 0
    const h = Math.max(0, Number(panelH) || 0)
    const c = Math.max(0, Number(corner) || 0)
    const ey = Number(edgeY) || 0
    const span = isBottom ? (ey - (y + c)) : (y + h - c - ey)
    return Math.max(0, Math.min(f, span))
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

function sideFlares(flare, panelX, panelW, hostX1, hostX2, continuous, maxR, hostCorner) {
    const r = Math.min(Math.max(0, Number(flare) || 0), Math.max(0, Number(maxR) || 0))
    const none = { left: 0, right: 0, leftShoulder: null, rightShoulder: null, leftFlush: 0, rightFlush: 0 }
    if (r <= 0) return none
    if (continuous) return { left: r, right: r, leftShoulder: null, rightShoulder: null, leftFlush: 0, rightFlush: 0 }
    const x0 = Number(panelX) || 0
    const x1 = x0 + (Number(panelW) || 0)
    const hx1 = Number(hostX1)
    const hx2 = Number(hostX2)
    // Floating islands only flare along edges where the host island extends past the panel shoulder;
    // where the panel overhangs a narrower host, its top steps out from the host wall (concave join + rounded corner)
    const leftFit = isFinite(hx1) ? Math.max(0, x0 - hx1) : r
    const rightFit = isFinite(hx2) ? Math.max(0, hx2 - x1) : r
    const leftOver = isFinite(hx1) ? hx1 - x0 : 0
    const rightOver = isFinite(hx2) ? x1 - hx2 : 0
    const ls = leftOver > 2 ? Math.min(r, leftOver / 2) : 0
    const rs = rightOver > 2 ? Math.min(r, rightOver / 2) : 0
    const cr = Math.min(Math.max(0, Number(hostCorner) || 0), 20)
    const lFlush = ls === 0 && isFinite(hx1) && Math.abs(x0 - hx1) <= 2 ? cr : 0
    const rFlush = rs === 0 && isFinite(hx2) && Math.abs(x1 - hx2) <= 2 ? cr : 0
    return {
        left: lFlush > 0 ? 0 : Math.min(r, leftFit),
        right: rFlush > 0 ? 0 : Math.min(r, rightFit),
        leftShoulder: ls > 0 ? { hx: hx1, s: ls, rise: Math.max(ls, cr) } : null,
        rightShoulder: rs > 0 ? { hx: hx2, s: rs, rise: Math.max(rs, cr) } : null,
        leftFlush: lFlush,
        rightFlush: rFlush
    }
}

// Outline of a popout panel hanging off a bar edge: { fill (closed under the bar), stroke (open, along the panel) }.
// Built for a top bar and mirrored about barEdge for bottom bars. shoulders: sideFlares() result (optional).
function panelSvg(panelX, panelY, panelW, panelH, barEdge, overlap, rL, rR, corner, isBottom, shoulders, chamfered) {
    if (!(panelW > 0 && panelH > 0)) return { fill: "", stroke: "" }
    const e = Number(barEdge) || 0
    const x0 = panelX, x1 = panelX + panelW
    const c = Math.max(0, chamfered ? Math.min(corner, panelW * 0.45, panelH * 0.45) : Math.min(corner, panelW / 2, panelH / 2))
    const f = v => Number(v).toFixed(2)
    const fy = v => isBottom ? 2 * e - v : v                  // top-bar coordinates -> real
    const near = isBottom ? 2 * e - (panelY + panelH) : panelY   // panel edge nearest the bar, in top-bar coordinates
    const far = near + panelH
    const sweep = v => isBottom ? 1 - v : v                     // mirroring flips arc direction
    let pen = [0, 0]                                            // current point, top-bar coordinates
    const P = (x, y) => { pen = [x, y]; return f(x) + "," + f(fy(y)) }
    // round corners: a continuous (squircle) corner between the arc's end points (components/ContinuousCorner.js)
    const A = (r, s, x, y) => { const p0 = pen; pen = [x, y]; return CC.arc(p0[0], fy(p0[1]), x, fy(y), sweep(s), f) }
    const J = (r, s, x, y) => chamfered ? " L" + P(x, y) : A(r, s, x, y)   // shoulders: straight diagonals on chamfered bars
    if (shoulders && shoulders.detached) {
        const path = "M" + P(x0 + c, near) + J(c, 0, x0, near + c)
            + " L" + P(x0, far - c) + J(c, 0, x0 + c, far)
            + " L" + P(x1 - c, far) + J(c, 0, x1, far - c)
            + " L" + P(x1, near + c) + J(c, 0, x1 - c, near) + " Z"
        return { fill: path, stroke: path }
    }
    const ls = shoulders && shoulders.leftShoulder, rs = shoulders && shoulders.rightShoulder
    const lFlush = !ls && shoulders && shoulders.leftFlush > 0 ? shoulders.leftFlush : 0
    const rFlush = !rs && shoulders && shoulders.rightFlush > 0 ? shoulders.rightFlush : 0
    let start, arch
    if (ls) {
        const lRise = Math.max(ls.s, Number(ls.rise) || 0)
        const tr = Math.max(0, Math.min(c, ls.hx - x0 - ls.s))
        start = [ls.hx, e - lRise]
        pen = start
        arch = (lRise > ls.s + 0.5 ? " L" + P(ls.hx, e - ls.s) : "") + J(ls.s, 1, ls.hx - ls.s, e) + " L" + P(x0 + tr, e) + (tr > 0.5 ? J(tr, 0, x0, e + tr) : "")
    } else if (lFlush > 0) {
        start = [x0, e - lFlush]
        pen = start
        arch = " L" + P(x0, e)
    } else {
        start = [x0 - rL, e]
        pen = start
        arch = rL > 0.5 ? J(rL, 1, x0, e + rL) : ""
    }
    const cut = (x, y) => c > 0.5 ? (chamfered ? " L" + P(x, y) : A(c, 0, x, y)) : ""   // far corners: arc or chamfer like the bar
    arch += " L" + P(x0, far - c) + cut(x0 + c, far)
        + " L" + P(x1 - c, far) + cut(x1, far - c)
    let end
    if (rs) {
        const rRise = Math.max(rs.s, Number(rs.rise) || 0)
        const tr = Math.max(0, Math.min(c, x1 - rs.hx - rs.s))
        arch += " L" + P(x1, e + tr) + (tr > 0.5 ? J(tr, 0, x1 - tr, e) : "") + " L" + P(rs.hx + rs.s, e) + J(rs.s, 1, rs.hx, e - rs.s)
            + (rRise > rs.s + 0.5 ? " L" + P(rs.hx, e - rRise) : "")
        end = [rs.hx, e - rRise]
    } else if (rFlush > 0) {
        arch += " L" + P(x1, e - rFlush)
        end = [x1, e - rFlush]
    } else {
        arch += " L" + P(x1, e + rR) + (rR > 0.5 ? J(rR, 1, x1 + rR, e) : "")
        end = [x1 + rR, e]
    }
    // close under the bar: the overlap band (or a 1.5px seam strip) so no wallpaper shows at the join
    // stepped shoulders (a panel wider than its floating island): rise to the shoulder tops behind the island, so its
    // cut-away lower corners show the panel, not the wallpaper
    const rise = shoulderRise(shoulders)
    // whole pixels: the island's own fill stops on this row (BarPopoutSeam fillTop), and a half-covered row reads as a line
    const lift = Math.min(near, e) - Math.max(overlap > 0 ? overlap : 1.5, rise), cap = rise > 0 && !isBottom ? Math.floor(lift) : lift
    const stroke = "M" + P(start[0], start[1]) + arch
    const fill = stroke + " L" + P(end[0], Math.min(end[1], cap)) + " L" + P(end[0], cap)
        + " L" + P(start[0], cap) + " L" + P(start[0], Math.min(start[1], cap)) + " Z"
    return { fill: fill, stroke: stroke }
}

// Unpinned hover moving to a trigger far from the open panel closes it instead of gliding across the bar;
// neighbours (e.g. Player next to Clock) glide
function isFarSwitch(open, pinned, sameName, itemCenterX, currentCenterX, rootW) {
    if (!open || pinned || sameName) return false
    const dist = Math.abs((Number(itemCenterX) || 0) - (Number(currentCenterX) || 0))
    return dist > Math.max(240, (Number(rootW) || 0) * 0.35)
}

function withinTrigger(itemLeft, itemWidth, pointerX, pad) {
    const p = pad === undefined ? 4 : pad
    const w = Number(itemWidth) || 0
    if (w <= 0) return false
    const left = (Number(itemLeft) || 0) - p
    return pointerX >= left && pointerX <= left + w + p * 2
}

function closeDelayMs(name) {
    return name === "player" ? 700 : 280
}

function shouldQueueShow(open, reveal, targetX, drawnCenter) {
    return !open && (Number(reveal) || 0) > 0 && Math.abs((Number(targetX) || 0) - (Number(drawnCenter) || 0)) > 40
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
    }
    return best
}

// notchJoin on a live bar, with T: the notch floor's distance in bar coordinates (top bars: from the top)
function notchJoinFor(bar, m1, m2) {
    if (!bar || bar.shape !== "notch" || bar.pillMode || !bar.chassis || !(m2 > m1)) return null
    const c = bar.chassis, j = notchJoin(bar.motionNotchList || bar.notchList, c.x, c.width, m1, m2)
    if (!j) return null
    const gap = ((bar.isRuler || bar.attach === "flush") ? 0 : (Number(bar.inset) || 0)) + (Number(bar.floatRimY) || 0)
    const edge = gap + (Number(bar.barH) || 0) + j.depth
    j.T = bar.isBottom ? bar.height - edge : edge
    return j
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
    const room = j.reachRun + 4 + Math.max(0, Number(fl) || 0)
    let s0 = Math.max(x0, j.x0 + room), s1 = Math.min(x1, j.x1 - room)
    if (s1 - s0 < 24) { const mid = Math.max(x0 + 12, Math.min(x1 - 12, j.cx)); s0 = mid - 12; s1 = mid + 12 }
    return { x0: Math.round(s0 + (x0 - s0) * g), x1: Math.round(s1 + (x1 - s1) * g) }
}

// the span (bar frame) notch j must widen to so its mouth sits on the flat floor, kept inside [lo, hi]; null: it already does
function notchReach(j, lo, hi, pad) {
    if (!j) return null
    const p = pad === undefined ? 4 : pad
    const x0 = Math.max(lo, Math.min(j.x0, j.m1 - j.reachRun - p)), x1 = Math.min(hi, Math.max(j.x1, j.m2 + j.reachRun + p))
    // a bar end in the way: no room for the full slope / curve, so it tightens to what fits while the panel is open
    let room = Infinity
    if (x0 <= lo + 0.01 && j.m1 - j.reachRun - p < lo) room = Math.min(room, j.m1 - lo)
    if (x1 >= hi - 0.01 && j.m2 + j.reachRun + p > hi) room = Math.min(room, hi - j.m2)
    const out = { i: j.i, x0: x0, x1: x1 }
    if (room < j.reachRun) out.run = Math.max(0, room)
    return x0 < j.x0 - 0.5 || x1 > j.x1 + 0.5 || out.run !== undefined ? out : null
}
