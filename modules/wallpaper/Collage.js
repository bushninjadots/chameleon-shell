.pragma library

// Collage.js — the arithmetic of the collage preview (points and sizes in fractions of the wallpaper) and the small
// drawings of its layouts.

function inside(points, x, y) {
    let hit = false
    for (let i = 0, j = points.length - 1; i < points.length; j = i++) {
        const a = points[i], b = points[j]
        if ((a[1] > y) !== (b[1] > y) && x < (b[0] - a[0]) * (y - a[1]) / (b[1] - a[1]) + a[0]) hit = !hit
    }
    return hit
}
function panelAt(panels, x, y) {             // the topmost one
    for (let i = panels.length - 1; i >= 0; i--) if (inside(panels[i].points, x, y)) return i
    return -1
}
function box(points) {
    const xs = points.map(p => p[0]), ys = points.map(p => p[1]), x = Math.min(...xs), y = Math.min(...ys)
    return { x: x, y: y, w: Math.max(...xs) - x, h: Math.max(...ys) - y }
}
// how a picture lies after it was dragged by dx, dy and enlarged by `by`; it always fills its panel
function shift(panel, dx, dy, by) {
    const zoom = Math.max(1, Math.min(6, panel.zoom * (by || 1))), grown = zoom / panel.zoom, b = box(panel.points)
    const across = panel.across * grown, down = panel.down * grown
    const keep = (v, share) => share >= 1 ? 0.5 : Math.max(share / 2, Math.min(1 - share / 2, v))
    return Object.assign({}, panel, { zoom: zoom, across: across, down: down, x: keep(panel.x - dx / across, b.w / across), y: keep(panel.y - dy / down, b.h / down) })
}
// where the whole picture lies, so that its spot x, y is in the middle of the panel
function spread(panel) {
    const b = box(panel.points)
    return { x: b.x + b.w / 2 - panel.x * panel.across, y: b.y + b.h / 2 - panel.y * panel.down, w: panel.across, h: panel.down }
}

// 32 x 18 drawings; `behind` is the picture under the others
const R = (x, y, w, h) => [[x, y], [x + w, y], [x + w, y + h], [x, y + h]]
const D = (x, y, r) => [[x, y - r], [x + r, y], [x, y + r], [x - r, y]]
const S = (a, b, lean) => [[a + lean, 0], [b + lean, 0], [b - lean, 18], [a - lean, 18]]
const drawings = {
    mosaic: { parts: [R(0, 0, 18, 10), R(19, 0, 13, 10), R(0, 11, 9, 7), R(10, 11, 13, 7), R(24, 11, 8, 7)] },
    feature: { parts: [R(0, 0, 20, 18), R(21, 0, 11, 5.4), R(21, 6.3, 11, 5.4), R(21, 12.6, 11, 5.4)] },
    strips: { parts: [R(0, 0, 10, 18), R(11, 0, 10, 18), R(22, 0, 10, 18)] },
    shards: { parts: [[[0, 0], [12, 0], [8, 18], [0, 18]], S(11, 21, 2), [[24, 0], [32, 0], [32, 18], [20, 18]]] },
    slice: { parts: [R(1, 1, 9, 14), R(11.5, 3, 9, 14), R(22, 1, 9, 14)] },
    portal: { behind: true, parts: [R(5, 2.5, 7, 13), R(12.7, 2.5, 7, 13), R(20.4, 2.5, 7, 13)] },
    rails: { parts: [R(4, 4, 7, 11), R(12.5, 3, 7, 11), R(21, 4, 7, 11), R(4, 1.5, 7, 1.5), R(12.5, 15, 7, 1.5), R(21, 1.5, 7, 1.5)] },
    glitch: { parts: [[[3, 2], [11, 2], [11, 6], [12.5, 6], [12.5, 10], [11, 10], [11, 15], [3, 15], [3, 11], [4.5, 11], [4.5, 7], [3, 7]],
        [[12.3, 3], [20, 3], [20, 8], [21.5, 8], [21.5, 12], [20, 12], [20, 16], [12.3, 16], [12.3, 11.2], [13.8, 11.2], [13.8, 5], [12.3, 5]],
        [[21.3, 2], [29, 2], [29, 5], [27.5, 5], [27.5, 9], [29, 9], [29, 15], [21.3, 15], [21.3, 13], [22.8, 13], [22.8, 6.8], [21.3, 6.8]]] },
    editorial: { parts: [S(4, 10, -1.6), S(13, 19, -1.6), S(22, 28, -1.6)] },
    diamond: { behind: true, parts: [D(9.6, 6.2, 5.6), D(16, 12, 5.6), D(22.4, 6.2, 5.6)] },
    prism: { parts: [[[3, 1], [22, 1], [20, 5.6], [1, 5.6]], [[8, 6.7], [27, 6.7], [25, 11.3], [6, 11.3]], [[13, 12.4], [31, 12.4], [29, 17], [11, 17]]] }
}
