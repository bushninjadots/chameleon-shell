.pragma library

// ContinueLayout — where everything stands in the Continue playing widget (modules/widgets/GamesWidget.qml), from its size
// alone. Pure: tools/continue-check.mjs. All rectangles are { x, y, w, h } inside the widget.

function clamp(v, lo, hi) { return Math.max(lo, Math.min(hi, v)) }
function rect(x, y, w, h) { return { x: Math.round(x), y: Math.round(y), w: Math.round(w), h: Math.round(h) } }

// how many covers of width w fit in `room`, the "all games" tile taking the last place; -1: not even that one
function fits(room, w, gap, count) { return Math.min(count, Math.floor((room + gap) / (w + gap)) - 1) }

// look: cover | picture | strip · count: how many games want to stand beside the first · row: whether there is a row at all
// -> { big, small: [], all: rect | null, text: { x, w, px, meta, lines, second }, at: "top" | "bottom" | "middle", base, button }
//    text.wrap: a name too long for its one line may take a second, in place of the last line of words
//    shade: how far down (0-1) the wide picture's shade is full: where the words begin
//    base: where the words end (bottom) or the button must end (top) · button: { x, y, w, h }, w 0 = as wide as its words, h 0 = no room for it
//    (the picture itself plays too)
function plan(look, W, H, count, row, metaPx) {
    var out = { big: rect(0, 0, 1, 1), small: [], all: null, text: { x: 0, w: 1, px: 16, meta: metaPx, lines: 1, second: true, wrap: false }, shade: 0.55, at: "top", base: H, button: { x: 0, y: 0, w: 0, h: 32 } }
    if (!(W > 0 && H > 0)) return out
    if (look === "picture") _picture(out, W, H, count, row, metaPx)
    else if (look === "strip") _strip(out, W, H, count, row, metaPx)
    else _cover(out, W, H, count, row, metaPx)
    return out
}

function _shelf(out, x, y, sh, n) {
    var sw = Math.round(sh * 2 / 3), gap = sh > 70 ? 10 : 8
    for (var i = 0; i < n; i++) out.small.push(rect(x + i * (sw + gap), y, sw, sh))
    out.all = rect(x + n * (sw + gap), y, sw, sh)
}

function _cover(out, W, H, count, row, metaPx) {
    var cw = Math.min(H * 2 / 3, W * 0.4), ch = cw * 1.5, top = (H - ch) / 2, gap = clamp(W * 0.032, 12, 28), x = cw + gap, room = W - x
    var px = clamp(Math.min(room * 0.095, ch * 0.135), 16, 64), meta = Math.max(metaPx, px * 0.42), bh = clamp(ch * 0.14, 28, 44)
    var sh = Math.round(clamp(ch * 0.37, 48, 220)), sw = Math.round(sh * 2 / 3), n = fits(room, sw, sh > 70 ? 10 : 8, count)
    var words = meta * 2.9 + bh + 16
    var shelf = row && n >= 0 && ch >= words + px * 1.2 + sh + 10
    var free = ch - words - (shelf ? sh + 10 : 0)
    out.big = rect(0, top, cw, ch)
    out.text = { x: Math.round(x), w: Math.max(1, Math.round(room)), px: Math.round(px), meta: Math.round(meta), lines: free >= px * 2.3 ? 2 : 1, second: free >= px * 1.2 }
    out.at = shelf ? "top" : "middle"
    out.top = Math.round(top)
    out.base = Math.round(top + ch - (shelf ? sh + 10 : 0))
    out.button = { x: Math.round(x), y: 0, w: 0, h: Math.round(bh) }
    if (ch < px * 1.2 + meta * 1.4 + 10 + bh) out.button.h = 0
    if (shelf) _shelf(out, x, top + ch - sh, sh, n)
}

function _picture(out, W, H, count, row, metaPx) {
    var pad = clamp(H * 0.08, 6, 14), bh = clamp(H * 0.12, 30, 44), sh = Math.round(clamp(H * 0.33, 48, 220)), sw = Math.round(sh * 2 / 3), gap = sh > 70 ? 10 : 8
    var n = row && H >= sh + 2 * pad ? fits(W * 0.5 - pad, sw, gap, count) : -1, shelfW = n >= 0 ? (n + 1) * sw + n * gap : 0
    var px = clamp(Math.min(W * 0.055, H * 0.2), 16, 72), meta = Math.max(metaPx, px * 0.4)
    if (H < 2 * pad + px * 1.2 + meta * 1.4 + 10 + bh) bh = 0
    var free = H - 2 * pad - (bh ? bh + 10 : 0) - meta * 2.9
    out.big = rect(0, 0, W, H)
    out.text = { x: pad, w: Math.max(1, Math.round(W - 2 * pad - (n >= 0 ? shelfW + 16 : 0))), px: Math.round(px), meta: Math.round(meta), lines: free >= px * 2.3 ? 2 : 1, second: free >= px * 1.2 }
    out.at = "bottom"
    out.base = Math.round(H - pad - (bh ? bh + 10 : 0))
    out.shade = clamp((out.base - px * 1.2 * out.text.lines - meta * (out.text.second ? 2.9 : 1.4)) / H, 0.02, 0.55)
    out.button = { x: pad, y: Math.round(H - pad - bh), w: 0, h: Math.round(bh) }
    if (n >= 0) _shelf(out, W - pad - shelfW, H - pad - sh, sh, n)
}

function _strip(out, W, H, count, row, metaPx) {
    var cw = Math.min(H * 2 / 3, W * 0.2), ch = cw * 1.5, top = (H - ch) / 2, narrow = W < 420, bw = narrow ? 40 : 112, bh = clamp(H * 0.44, 28, 44)
    var x = cw + 14, tw = narrow ? W - x - bw - 10 : Math.min(320, W * 0.34), px = clamp(Math.min(tw * 0.11, H * 0.27), 15, 40), meta = Math.max(metaPx, px * 0.42)
    var sh = Math.round(ch), sw = Math.round(sh * 2 / 3), gap = sh > 70 ? 10 : 8, bx = x + tw + 10, n = row ? fits(W - bx - bw - 20, sw, gap, count) : -1
    out.big = rect(0, top, cw, ch)
    out.text = { x: Math.round(x), w: Math.max(1, Math.round(tw)), px: Math.round(px), meta: Math.round(meta), lines: 1, second: H >= px * 1.2 + meta * 2.9, wrap: H >= px * 2.4 + meta * 1.5 }
    out.at = "middle"
    out.top = 0
    out.base = H
    out.button = { x: Math.round(bx), y: Math.round((H - bh) / 2), w: bw, h: Math.round(bh) }
    if (n >= 0) _shelf(out, W - (n + 1) * sw - n * gap, top, sh, n)
}
