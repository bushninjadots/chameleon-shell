.pragma library

// Columns are weeks, rows are successive days. Keep dates in source order for hover lookup.
function point(mode, index, count, level, width, height) {
    var weeks = Math.max(1, Math.ceil(count / 7))
    var week = Math.floor(index / 7), day = index % 7
    var u = (week + 0.5) / weeks, v = (day + 0.5) / 7
    var strength = Math.min(1, Math.max(0, Number(level) || 0) / 4)
    var x = u, y = v, size = Math.min(width / weeks, height / 7)
    if (mode === "circular" || mode === "radial" || mode === "fingerprint") {
        var print = mode === "fingerprint"
        var angle = print ? Math.PI * (0.62 + 1.76 * u) : Math.PI * (2 * u - 0.5)
        var r = 0.15 + 0.32 * v
        if (mode === "radial") r += 0.021 * strength
        // round in any frame: a wide widget gets a circle in the middle, never an ellipse (the print may stretch a little)
        var d = Math.min(width, height), dx = Math.min(width, d * (print ? 1.7 : 1)) / Math.max(1, width), dy = d / Math.max(1, height)
        x = 0.5 + r * Math.cos(angle) * dx
        y = 0.5 + r * Math.sin(angle) * dy
        if (print) x += 0.035 * dx * Math.sin(7 * y)
        size = Math.min(width, height) * 0.043
    } else if (mode === "landscape") {
        x = (index + 0.5) / count
        y = 0.5
        size = width / count
    } else if (mode === "contours") {
        y = 0.13 + 0.79 * v + 0.044 * Math.sin(u * 9) - 0.055 * strength   // the swell stays inside the frame
        size *= 0.65
    } else if (mode === "constellation") {
        x += 0.21 * Math.sin(index * 17) / weeks
        y += 0.03 * Math.cos(index * 11)
        size *= 0.72
    }
    return { x: x * width, y: y * height, size: size, strength: strength }
}
