pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs.services

// PanelShadows — the shadows of the bars and panels of one window: one for every ShadowCaster in it, behind everything else, so
// that none falls on another piece of the same bar. Lay it over the whole window, as a direct child of it.
// Hyprland frosts what lies behind a glass window, a shadow too; services/Shadows.qml (frostFrom) keeps the two apart.
Item {
    id: root
    anchors { fill: parent; topMargin: nearTop; bottomMargin: nearBottom }
    property string part: "panels"      // which part of the desktop this window is (ShadowLook.PANELS)
    property real nearTop: 0             // the bar a panel hangs from ends here: none above it
    property real nearBottom: 0          // the same over a bar at the bottom
    clip: nearTop > 0 || nearBottom > 0
    z: -10
    readonly property var here: Shadows.panelsOn ? Shadows.casters.filter(c => c && root.shows(c)) : []
    // is it in this window, and to be seen? Apart from place(): the list must not be made again whenever a panel moves
    function shows(item) {
        if (!item.casts) return false
        for (let p = item; p; p = p.parent) {
            if (p === root.parent) return true
            if (!p.visible && p !== item) return false
        }
        return false
    }
    // where an item is in this window, and how much of it shows; null when it is in another window or hidden.
    // Read property by property, so that the shadow follows whatever moves, grows or fades on the way up
    function place(item) {
        if (!item || !item.casts) return null
        let x = 0, y = 0, k = 1, shown = 1
        for (let p = item; p; p = p.parent) {
            if (p === root.parent) return { x: x, y: y, w: item.width * k, h: item.height * k, k: k, shown: shown }
            if (!p.visible && p !== item) return null
            const s = p.scale
            x = p.x + (p.width * (1 - s)) / 2 + x * s; y = p.y + (p.height * (1 - s)) / 2 + y * s
            k *= s; shown *= p.opacity
            for (const t of root.moves.get(p) || []) {
                if (t.xScale !== undefined) { x = t.origin.x + (x - t.origin.x) * t.xScale; y = t.origin.y + (y - t.origin.y) * t.yScale; k *= t.yScale }
                else if (t.x !== undefined && t.angle === undefined) { x += t.x; y += t.y }
            }
        }
        return null
    }
    // an item's `transform` list tells nobody when it changes, so the lists on the way up are looked up once; what is in them does
    property var moves: new Map()
    function _collect() {
        const found = new Map()
        for (const c of here) for (let p = c; p && p !== parent; p = p.parent) if (p.transform.length) found.set(p, Array.from(p.transform))
        // a new map for the same lists would place every shadow anew
        const same = found.size === moves.size && Array.from(found.keys()).every(p => { const old = moves.get(p), list = found.get(p); return old && old.length === list.length && list.every((t, i) => t === old[i]) })
        if (!same) moves = found
    }
    onHereChanged: Qt.callLater(_collect)
    Repeater {
        id: all
        model: ScriptModel { values: root.here }
        SoftShadow {
            id: shade
            required property var modelData
            readonly property var at: root.place(modelData)
            spec: at ? Shadows.panels[modelData.part || root.part] ?? null : null
            of: at ? Qt.rect(at.x, at.y - root.nearTop, at.w, at.h) : Qt.rect(0, 0, 0, 0)
            radius: at ? Math.min(modelData.radius * at.k, at.w / 2, at.h / 2) : 0
            chamfer: at ? modelData.chamfer * at.k : 0
            slant: at ? Qt.vector2d(modelData.slantLeft * at.k, modelData.slantRight * at.k) : Qt.vector2d(0, 0)
            opacity: at ? at.shown : 0
            // the other pieces it would show through, the nearest four
            readonly property var same: ({ list: [] })
            readonly property var others: {
                const out = []
                for (let i = 0; at && i < all.count; i++) {
                    const s = all.itemAt(i), c = s?.modelData, o = s === shade ? null : s?.at
                    if (o && c && o.x < at.x + at.w + room && o.x + o.w > at.x - room && o.y < at.y + at.h + room && o.y + o.h > at.y - room)
                        out.push({ r: Math.min(c.radius * o.k, o.w / 2, o.h / 2), x: o.x - shade.x, y: o.y - root.nearTop - shade.y, w: o.w, h: o.h, far: Math.hypot(o.x + o.w / 2 - at.x - at.w / 2, o.y + o.h / 2 - at.y - at.h / 2) })
                }
                out.sort((a, b) => a.far - b.far).splice(4)
                // the same list as before is the same one: a panel on the move would work out the shadows of the whole bar in every frame
                const old = same.list
                if (old.length !== out.length || out.some((o, i) => o.x !== old[i].x || o.y !== old[i].y || o.w !== old[i].w || o.h !== old[i].h || o.r !== old[i].r)) same.list = out
                return same.list
            }
            function other(i, key) { return others[i] ? others[i][key] : 0 }
            // each column is one of them (Qt's matrices are given row by row)
            keep: Qt.matrix4x4(other(0, "x"), other(1, "x"), other(2, "x"), other(3, "x"), other(0, "y"), other(1, "y"), other(2, "y"), other(3, "y"),
                               other(0, "w"), other(1, "w"), other(2, "w"), other(3, "w"), other(0, "h"), other(1, "h"), other(2, "h"), other(3, "h"))
            keepRound: Qt.vector4d(other(0, "r"), other(1, "r"), other(2, "r"), other(3, "r"))
        }
    }
}
