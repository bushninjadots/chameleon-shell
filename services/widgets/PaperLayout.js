.pragma library

// PaperLayout — where everything stands on the Front page widget (modules/widgets/PaperWidget.qml), from its size alone. The page
// is set like a newspaper: name, picture, what is said, the big headline, the small ones, and a last line. What is too much for
// the size is left out from the bottom. Pure: tools/front-page-check.mjs. All in px inside the widget.

function clamp(x, a, b) { return Math.max(a, Math.min(b, x)) }

// what the letters are set in, before the height of the headline is known. o: { meta: the theme's small size }
function type(style, w, h, o) {
    var strip = style === "strip"
    return {
        name: Math.round(clamp(w * 0.056, o.meta + 2, 34)),
        big: Math.round(strip ? clamp(h * 0.19, o.meta + 2, 34) : clamp(Math.min(w * (w < 280 ? 0.088 : 0.074), h * 0.058), o.meta + 3, 58)),
        small: Math.round(o.meta + (w > 520 ? 2 : 1)),
        lines: strip ? 2 : w < 280 ? 4 : 3,
        pic: strip ? Math.round(Math.min(h * 1.6, w * 0.36)) : w          // the width of the picture
    }
}

// lead: px of the big headline as it is set. n: how many other stories there are
function plan(style, w, h, o, lead, n) {
    var t = type(style, w, h, o), line = Math.ceil(o.meta * 1.36), p = { line: line, mast: null, foot: null, rows: [], more: 0 }
    if (style === "strip") {
        var x = t.pic + 14, W = Math.max(60, w - x), cap = h - lead - 6 >= line * 2 ? 2 : h - lead - 6 >= line ? 1 : 0
        var top = Math.max(0, Math.round((h - lead - (cap ? cap * line + 6 : 0)) / 2))
        p.pic = { x: 0, y: 0, w: t.pic, h: h }
        p.lead = { x: x, y: top, w: W, h: Math.min(lead, h - top) }
        p.cap = { x: x, y: top + lead + 6, w: W, h: cap * line }
        return p
    }
    var words = line * 2, by = line + 4, need = words + 6 + lead + by + 8, name = Math.round(t.name * 1.32 + 8)
    // short: first the picture goes, then the name, the last line and the words. The headline stays
    var foot = h >= need + 32 ? 32 : 0, mast = h >= Math.max(250, need + foot + name + 9)
    if (h < need) { need -= words; words = 0 }
    var y = 0, bottom = h - foot
    if (mast) { p.mast = { x: 0, y: 0, w: w, h: name }; y = name + 9 }
    if (foot) p.foot = { x: 0, y: h - 28, w: w, h: 28 }
    var left = Math.max(0, bottom - y - need)
    var least = Math.min(w * 0.4, Math.max(48, left * 0.45)), most = w * 0.62
    var cols = style === "column" || w < 300 ? 1 : w >= 760 ? 3 : 2, row = Math.ceil(t.small * 1.25) * (cols === 1 ? 2 : 3) + line + 23
    var rows = Math.max(0, Math.min(Math.ceil(n / cols), Math.floor((left - least) / row)))
    var pic = Math.max(0, Math.min(most, left - rows * row))
    if (pic < 44) pic = 0                                  // too small to see anything
    p.more = Math.max(0, Math.min(8, Math.floor((left - rows * row - pic) / line)))      // room to spare is filled with the story itself
    p.pic = { x: 0, y: y, w: w, h: Math.floor(pic) }
    y += p.pic.h + (words ? 6 : 0)
    p.cap = { x: 0, y: y, w: w, h: words + p.more * line }
    y += p.cap.h
    p.lead = { x: 0, y: Math.min(y + 2, Math.max(0, h - lead - by)), w: w, h: Math.min(lead + by, h) }
    y = Math.max(y + 2 + lead + by + 6, bottom - rows * row)
    var gap = 14, cw = (w - gap * (cols - 1)) / cols
    for (var i = 0; i < Math.min(n, rows * cols); i++) {
        var r = Math.floor(i / cols), last = i === n - 1 && i % cols === 0        // alone in its row it takes the whole width
        p.rows.push({ x: Math.round((i % cols) * (cw + gap)), y: Math.round(y + r * row), w: Math.round(last ? w : cw), h: row })
    }
    return p
}
