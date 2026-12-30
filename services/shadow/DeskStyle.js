.pragma library

// DeskStyle — the three ways a whole desktop can look (services/Shadows.qml, Settings › Home › Desktop style): "shadows" = no
// lines and no boxes behind widgets, "boxes" = widgets in boxes with a shadow, "borders" = boxes and lines. Pure.
var STYLES = ["shadows", "boxes", "borders"]

function bare(w) { return w.fill === "frameless" }

// The widgets of one display in a style. A widget that loses its box remembers it (fillWas) and gets the same one back.
function dress(list, style) {
    var all = (list || []).filter(function (w) { return Boolean(w) })
    var known = all.some(function (w) { return !bare(w) || w.fillWas !== undefined })
    return all.map(function (w) {
        var next = Object.assign({}, w)
        if (style === "shadows") { if (!bare(w)) { next.fillWas = w.fill || "tinted"; next.fill = "frameless" } }
        else {
            if (bare(w) && w.fillWas !== undefined) next.fill = w.fillWas
            else if (bare(w) && !known) next.fill = "tinted"     // none of them ever had a box: they all get one
            delete next.fillWas
        }
        if (style !== "borders" && next.shadow === "off") delete next.shadow
        return next
    })
}
// the style a desktop has now; without widgets it is the one last picked
function current(lineless, lists, picked) {
    if (!lineless) return "borders"
    var all = [].concat.apply([], lists || []).filter(function (w) { return Boolean(w) })
    if (!all.length) return picked === "boxes" ? "boxes" : "shadows"
    return all.every(bare) ? "shadows" : "boxes"
}
