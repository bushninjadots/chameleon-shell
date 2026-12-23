.pragma library

// a tile: the picture's height, the room around it, the whole cell, how many across, and the rows shown before it scrolls
var TILE = { picture: 76, pad: 6, cell: 104, across: 3, rows: 3 }

// Local output coordinates. Keep the layer-shell surface available to drags from other windows.
function position(edge, module, screenWidth, screenHeight, width, height, inset) {
    const gap = 6
    let x = module.x + (module.width - width) / 2
    let y = module.edgeY ?? (edge === "bottom" ? module.y : module.y + module.height)

    if (edge === "left" || edge === "right") {
        x = edge === "left" ? module.x + module.width + gap : module.x - width - gap
        y = module.y + (module.height - height) / 2
    } else {
        y += edge === "bottom" ? -height - gap : gap
    }

    const clamp = (value, limit, extent) => Math.round(Math.max(inset, Math.min(value, limit - extent - inset)))
    return { x: clamp(x, screenWidth, width), y: clamp(y, screenHeight, height) }
}

// what a stashed thing's picture shows (StashFace)
function faceKind(e) {
    if (!e) return ""
    if (e.kind === "text" || e.kind === "link" || e.kind === "folder") return e.kind
    const mime = String(e.mime || ""), name = String(e.name || "")
    if (mime.startsWith("image/")) return "image"
    if (mime.startsWith("audio/")) return "audio"
    if (/\.(zip|gz|xz|zst|7z|rar|tar|bz2)$/i.test(name)) return "archive"
    return "file"
}
function faceText(e) {
    if (!e) return ""
    if (e.kind === "text") return String(e.value || e.name || "").trim().slice(0, 240)
    if (e.kind === "folder") return ""
    if (e.kind === "link") return String(e.value || "").replace(/^(https?:\/\/(www\.)?|mailto:)/i, "").replace(/[/?#].*$/, "")
    const dot = String(e.name || "").match(/\.([A-Za-z0-9]{1,5})$/)
    return dot ? dot[1].toUpperCase() : ""
}
// a file on disk as a face; every part of the path is escaped, so names with spaces or # load
function fileFace(path) {
    const clean = String(path || ""), name = clean.replace(/^.*\//, ""), end = (name.match(/\.(png|jpe?g|webp|gif)$/i) || [])[1]
    return { kind: "file", name: name, value: "file://" + clean.split("/").map(encodeURIComponent).join("/"), mime: end ? "image/" + end.toLowerCase().replace("jpg", "jpeg") : "" }
}
// the biggest box of the picture's shape inside `box`
function fit(w, h, box) {
    if (!(w > 0) || !(h > 0)) return box
    const k = Math.min(box.width / w, box.height / h)
    return Qt.rect(box.x + (box.width - w * k) / 2, box.y + (box.height - h * k) / 2, w * k, h * k)
}
// "x,y wxh" (slurp, hyprctl) in the whole layout → { screen, rect } on the screen that holds its middle; null when none does
function onScreen(text, screens) {
    const m = String(text || "").match(/^(-?\d+),(-?\d+) (\d+)x(\d+)$/)
    if (!m) return null
    const [x, y, w, h] = m.slice(1).map(Number), cx = x + w / 2, cy = y + h / 2
    const s = Array.from(screens).find(v => cx >= v.x && cx < v.x + v.width && cy >= v.y && cy < v.y + v.height)
    return s && w > 0 && h > 0 ? { screen: s.name, rect: Qt.rect(x - s.x, y - s.y, w, h) } : null
}
// the picture of tile i, in a grid at (x, y) that is `width` wide, `height` tall and scrolled by `scroll`; null when out of sight
function tileRect(i, x, y, width, height, scroll) {
    const w = Math.floor(width / TILE.across), top = Math.floor(i / TILE.across) * TILE.cell - scroll
    if (i < 0 || top < -1 || top + TILE.cell > height + 1) return null
    return Qt.rect(x + (i % TILE.across) * w + TILE.pad, y + top + TILE.pad, w - 2 * TILE.pad, TILE.picture)
}
