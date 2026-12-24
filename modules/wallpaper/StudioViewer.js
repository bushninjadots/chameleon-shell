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
