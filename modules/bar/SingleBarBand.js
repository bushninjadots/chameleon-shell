.pragma library

// Where a one-piece bar (cutout, full, pill) is on the screen and which stretches of it are taken, for the desk pet's walk
// (pet/PetPerchHost.qml): { x0, x1, y, h, spans: [[x0, x1], …] } in screen px, null while there is no such bar.
function of(win, box, items) {
    if (!win.single || !win.visible || !box.visible) return null
    var ox = win.screenOriginX || 0, at = box.mapToItem(null, 0, 0)
    var spans = items.filter(function (it) { return it && it.visible && it.width > 0 }).map(function (it) {
        var x = ox + it.mapToItem(null, 0, 0).x
        return [x, x + it.width]
    })
    return { x0: ox + at.x, x1: ox + at.x + box.width, y: (win.screenOriginY || 0) + at.y, h: win.barH || 32, spans: spans }
}
