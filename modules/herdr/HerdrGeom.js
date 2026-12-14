.pragma library
.import "../../components/ContinuousCorner.js" as CC
// HerdrGeom — drawer outline that grows out of the host (bar / island / notch tab) with the host's corner language.
// All coordinates are popup-local, top-bar orientation (bottom bars mirror the Shape). T = host bottom edge.
// Traversal: left junction → down the left side → bottom → up the right side → right junction (counter-clockwise on
// screen, so convex arcs use sweep 0 and concave shoulders sweep 1). The stroke path is left OPEN at the top so no line
// is ever drawn across the join; the fill path closes 1.5px above T to paint over the host's own bottom hairline.

function corner(style, r, cp, to, sweep) {
    if (style === "square" || r <= 0) return " L" + cp[0] + " " + cp[1] + " L" + to[0] + " " + to[1]
    if (style === "round") return CC.at(cp[0], cp[1], to[0], to[1], sweep)   // continuous (squircle) corner
    return " L" + to[0] + " " + to[1]   // chamfer / notch slope
}

// o: { hx1, hx2, dx1, dx2, T, d, s, sh, hr, br, bst, tr }
//   hx*: host span · dx*: drawer span · d: drawer depth below T · s/sh: shoulder size/style ("round"|"chamfer"|"square")
//   hr: host bottom corner size (squared off on a flush side) · br/bst: drawer bottom corners · tr: drawer top corners
function paths(o) {
    const T = o.T, yb = o.T + o.d, s = o.s, br = o.br, tr = o.tr !== undefined ? o.tr : o.br, sh = o.sh, bst = o.bst
    const left = o.dx1 > o.hx1 + 0.5 ? "host" : (o.dx1 < o.hx1 - 0.5 ? "drawer" : "flush")
    const right = o.dx2 < o.hx2 - 0.5 ? "host" : (o.dx2 > o.hx2 + 0.5 ? "drawer" : "flush")
    let start, p
    if (left === "host") {
        start = [o.dx1 - s, T]
        p = corner(sh, s, [o.dx1, T], [o.dx1, T + s], 1)
    } else if (left === "drawer") {
        start = [o.hx1, T - s]
        p = corner(sh, s, [o.hx1, T], [o.hx1 - s, T], 1) + " H" + (o.dx1 + tr) + corner(bst, tr, [o.dx1, T], [o.dx1, T + tr], 0)
    } else {
        start = [o.dx1, T - o.hr]
        p = ""
    }
    p += " V" + (yb - br) + corner(bst, br, [o.dx1, yb], [o.dx1 + br, yb], 0)
       + " H" + (o.dx2 - br) + corner(bst, br, [o.dx2, yb], [o.dx2, yb - br], 0)
    let end
    if (right === "host") {
        p += " V" + (T + s) + corner(sh, s, [o.dx2, T], [o.dx2 + s, T], 1)
        end = [o.dx2 + s, T]
    } else if (right === "drawer") {
        p += " V" + (T + tr) + corner(bst, tr, [o.dx2, T], [o.dx2 - tr, T], 0) + " H" + (o.hx2 + s)
           + corner(sh, s, [o.hx2, T], [o.hx2, T - s], 1)
        end = [o.hx2, T - s]
    } else {
        p += " V" + (T - o.hr)
        end = [o.dx2, T - o.hr]
    }
    const stroke = "M" + start[0] + " " + start[1] + p
    // close along the host walls so stepped shoulders behind rounded host corners stay solid with zero wallpaper wedges
    const seam = Math.min(T - 1.5, start[1], end[1])
    const fill = stroke + " L" + end[0] + " " + Math.min(end[1], seam) + " L" + end[0] + " " + seam
               + " L" + start[0] + " " + seam + " L" + start[0] + " " + Math.min(start[1], seam) + " Z"
    return { stroke: stroke, fill: fill }
}

// Closed panel for frameless bars (no host to grow from): chamfered box, connector drawn separately.
function panel(x, y, w, h, c) {
    return "M" + (x + c) + " " + y + " H" + (x + w - c) + " L" + (x + w) + " " + (y + c) + " V" + (y + h - c)
         + " L" + (x + w - c) + " " + (y + h) + " H" + (x + c) + " L" + x + " " + (y + h - c) + " V" + (y + c) + " Z"
}

// Join style for a bar shape (Figma 08 §04).
function style(kind, hostRadius, hostChamfer, bezelChamfer) {
    switch (kind) {
    case "notch":  return { s: 12, sh: "chamfer", br: 6, bst: "chamfer", hr: 0 }
    case "pill":   return { s: 10, sh: "round", br: 4, bst: "round", hr: 0 }
    case "square": return { s: 0, sh: "square", br: 0, bst: "square", hr: 0 }
    case "ruler":  return { s: 6, sh: "chamfer", br: 6, bst: "chamfer", hr: 0 }
    case "bezel": {
        const c = bezelChamfer > 0 ? Math.min(8, bezelChamfer) : 0
        const r = Math.min(6, hostRadius || 6)
        return c > 0 ? { s: 6, sh: "chamfer", br: c, bst: "chamfer", hr: 0 }
                     : { s: r, sh: "round", br: r, bst: "round", hr: 0 }
    }
    default:
        if (hostChamfer > 0) {
            const cut = Math.min(8, hostChamfer)
            return { s: cut, sh: "chamfer", br: cut, bst: "chamfer", hr: cut }
        }
        const hr = hostRadius > 0 ? Math.min(14, hostRadius) : 0
        const shR = hr > 0 ? Math.min(14, Math.max(hr, 10)) : 0
        const br = hr > 0 ? Math.min(14, Math.max(6, hr + 4)) : 0
        return { s: shR, sh: hr > 0 ? "round" : "square", br: br, bst: hr > 0 ? "round" : "square", hr: hr }
    }
}
