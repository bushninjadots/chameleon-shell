.pragma library

// BarKeys — which bar holds the keyboard (Ui.barKeys) and where F6 / Shift+F6 send it (chameleon-89x).
// A target is the output name for the top bar, or "<output>/<barId>" for bottom, left and right.
// F6 walks the bars that exist on that output clockwise: top → right → bottom → left. Pure; tools/bar-keys-check.mjs.

var ORDER = ["top", "right", "bottom", "left"]

function target(output, barId) { return String(output || "") + (barId === "top" || !barId ? "" : "/" + barId) }

// a rail takes the keyboard only when it is enabled and holds modules (a notch-only rail has nothing to focus)
function railActive(cfg) {
    if (!cfg || cfg.enabled === false) return false
    return ((cfg.top || []).length + (cfg.center || []).length + (cfg.bottom || []).length) > 0
}

// avail: { top, right, bottom, left } booleans (top defaults to true: `chameleon barKeys` enters there)
function ring(output, avail) {
    var a = avail || {}, out = []
    for (var i = 0; i < ORDER.length; i++) {
        var id = ORDER[i]
        if (id === "top" ? a.top !== false : !!a[id]) out.push(target(output, id))
    }
    return out
}

// next target from current in direction dir (+1 / -1); stays put when there is nowhere else to go
function step(current, list, dir) {
    var n = (list || []).length
    if (n === 0) return current
    var i = list.indexOf(current)
    if (i < 0) return list[0]
    if (n === 1) return current
    return list[((i + (dir < 0 ? -1 : 1)) % n + n) % n]
}
