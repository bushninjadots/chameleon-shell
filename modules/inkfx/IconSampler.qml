import QtQuick
import Quickshell
import qs.services

// IconSampler — an app's icon as ink dots for the Inkform window effect (WindowInk): the icon drawn at 32×32 on a
// hidden canvas, every other opaque pixel kept as [nx, ny, r, g, b] (nx, ny in 0..1, the icon's bounding box filling 0..1).
// One sample per window class, cached for the session. cache[cls]: undefined = never asked, null = loading,
// [] = no usable icon (the effect keeps the orb), else the dots.
Canvas {
    id: root
    visible: false; width: 32; height: 32; renderTarget: Canvas.Image
    property var cache: Object.create(null)
    property var boxes: Object.create(null)              // cls → [centre x, centre y, span] of the icon's opaque pixels, in its 32 px image
    property var _pending: Object.create(null)           // icon url → [classes waiting for it]

    function urlFor(cls) {
        return AppCatalog.iconForEntry(AppCatalog.entryForClass(cls)) || Quickshell.iconPath(String(cls).toLowerCase(), true) || ""
    }
    function request(cls) {
        cls = String(cls || "")
        if (!cls || root.cache[cls] !== undefined || !root.available) return
        const url = root.urlFor(cls)
        if (!url) { root.cache[cls] = []; return }
        root.cache[cls] = null
        root._pending[url] = (root._pending[url] || []).concat([cls])
        if (root.isImageLoaded(url)) root.capture(url)
        else if (root.isImageError(url)) root.settle(url, [])
        else if (root._pending[url].length === 1) root.loadImage(url)
    }
    function settle(url, pts, box) {
        for (const cls of (root._pending[url] || [])) { root.cache[cls] = pts; if (box) root.boxes[cls] = box }
        delete root._pending[url]
        root.unloadImage(url)
    }
    function capture(url) {
        const s = root.getContext("2d"); if (!s) { root.settle(url, []); return }
        s.clearRect(0, 0, 32, 32); s.drawImage(url, 0, 0, 32, 32)
        const b = s.getImageData(0, 0, 32, 32).data, raw = []
        let x0 = 32, x1 = 0, y0 = 32, y1 = 0
        for (let y = 0; y < 32; y += 2) for (let x = 0; x < 32; x += 2) {   // every other pixel: <= 256 dots
            const i = (y * 32 + x) * 4
            if (b[i + 3] <= 100) continue
            raw.push([x, y, b[i], b[i + 1], b[i + 2]])
            x0 = Math.min(x0, x); x1 = Math.max(x1, x); y0 = Math.min(y0, y); y1 = Math.max(y1, y)
        }
        const span = Math.max(1, x1 - x0, y1 - y0), mx = (x0 + x1) / 2, my = (y0 + y1) / 2
        root.settle(url, raw.length < 6 ? [] : raw.map(p => [0.5 + (p[0] - mx) / span, 0.5 + (p[1] - my) / span, p[2], p[3], p[4]]), [mx, my, span])
    }
    onImageLoaded: {
        for (const url in root._pending) {
            if (root.isImageLoaded(url)) root.capture(url)
            else if (root.isImageError(url)) root.settle(url, [])
        }
    }
}
