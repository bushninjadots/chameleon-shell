.pragma library
// The image viewer's arithmetic: scales are screen pixels per image pixel, positions are measured from the centre of the view.
// Checked by tools/studio-viewer-check.mjs.

const MAX_SCALE = 16

// how large the picture is drawn to be seen whole; a small one grows to twice its size and no more, so it stays clear
// (a vector drawing is clear at any size: endless)
function fitScale(w, h, turned, viewW, viewH, dpr, endless) {
    if (!(w > 0 && h > 0 && viewW > 0 && viewH > 0)) return 1
    const a = turned ? h : w, b = turned ? w : h
    return Math.min(viewW / a, viewH / b, endless ? Infinity : 2 / dpr)
}
function clampScale(scale, fit) { return Math.max(Math.min(fit, 0.05), Math.min(MAX_SCALE, scale)) }

// a picture smaller than the view stays centred, a larger one never leaves a gap at the edge
function clampPan(pan, drawn, view) {
    const room = Math.max(0, (drawn - view) / 2)
    return Math.max(-room, Math.min(room, pan))
}
// keep the spot under the pointer where it is
function panForZoom(pan, at, from, to) { return at - (at - pan) * to / from }

// one notch of a mouse wheel is a fifth; a touchpad scrolls smoothly
function wheelFactor(angle, pixels) { return pixels ? Math.exp(pixels * 0.004) : Math.pow(1.2, angle / 120) }

function sizeText(bytes) {
    if (!(bytes > 0)) return ""
    return bytes < 1024 * 1024 ? Math.max(1, Math.round(bytes / 1024)) + " KB" : (bytes / 1024 / 1024).toFixed(1) + " MB"
}
// what to install when Qt cannot read a format by itself ("" = the file is the problem)
function pluginFor(name) {
    const ext = String(name).toLowerCase().split(".").pop()
    if (["webp", "tif", "tiff"].includes(ext)) return "qt6-imageformats"
    if (["avif", "heic", "heif", "jxl"].includes(ext)) return "kimageformats"
    return ext === "svg" || ext === "svgz" ? "qt6-svg" : ""
}

// ── crop: areas are [x, y, width, height] in fractions of the picture; ratio is width / height in those fractions, 0 = free ──
const MIN_CROP = 0.02
function moveCrop(area, dx, dy) {
    return [Math.max(0, Math.min(1 - area[2], area[0] + dx)), Math.max(0, Math.min(1 - area[3], area[1] + dy)), area[2], area[3]]
}
// the largest area of that shape inside the old one's middle, grown to what fits the picture
function shapeCrop(area, ratio) {
    const cx = area[0] + area[2] / 2, cy = area[1] + area[3] / 2
    let w = Math.max(area[2], area[3] * ratio), h = w / ratio
    const shrink = Math.min(1, 1 / w, 1 / h)
    w *= shrink; h *= shrink
    return moveCrop([cx - w / 2, cy - h / 2, w, h], 0, 0)
}
// pull one corner (right, bottom: 0 or 1) to x, y; the opposite corner stays
function pullCrop(area, right, bottom, x, y, ratio) {
    const ax = right ? area[0] : area[0] + area[2], ay = bottom ? area[1] : area[1] + area[3]
    const roomW = right ? 1 - ax : ax, roomH = bottom ? 1 - ay : ay
    let w = Math.max(MIN_CROP, Math.min(roomW, right ? x - ax : ax - x)), h = Math.max(MIN_CROP, Math.min(roomH, bottom ? y - ay : ay - y))
    if (ratio > 0) {
        w = Math.min(Math.max(w, h * ratio), roomW, roomH * ratio)
        h = w / ratio
    }
    return [right ? ax : ax - w, bottom ? ay : ay - h, w, h]
}

function fraction(text) { const p = String(text).split("/").map(Number); return p.length === 2 ? p[0] / p[1] : p[0] }
// rows for the details panel; what a picture does not say is left out
function details(path, entry, w, h, camera) {
    const c = camera || {}, rows = [], add = (label, value) => { if (value) rows.push({ label: label, value: value }) }
    add("Name", path.split("/").pop())
    add("Folder", path.slice(0, path.lastIndexOf("/")) || "/")
    add("Size", w > 0 ? Math.round(w) + " × " + Math.round(h) + (w * h >= 1e6 ? "  ·  " + (w * h / 1e6).toFixed(1) + " megapixels" : "") + (entry && entry.size ? "  ·  " + sizeText(entry.size) : "") : "")
    add("Format", c.format)
    const model = c.camera || "", make = c.make || ""
    add("Camera", make && !model.toLowerCase().startsWith(make.toLowerCase().split(" ")[0]) ? make + " " + model : model)
    add("Lens", c.lens)
    const t = fraction(c.exposure), f = fraction(c.aperture), mm = fraction(c.focal)
    add("Exposure", [t > 0 ? (t < 1 ? "1/" + Math.round(1 / t) : t.toFixed(1)) + " s" : "", f > 0 ? "f/" + f.toFixed(1) : "", c.iso ? "ISO " + c.iso : "", mm > 0 ? Math.round(mm) + " mm" : ""].filter(x => x).join("  ·  "))
    add("Taken", (c.taken || "").replace(/^(\d{4}):(\d\d):(\d\d)/, "$1-$2-$3"))
    return rows
}
