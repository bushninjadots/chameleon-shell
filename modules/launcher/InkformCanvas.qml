pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs.services
import qs.components
import "./InkformEngine.js" as IE

// InkformCanvas — GPU Matugen-tinted Arrival C-ring shader + FBO dynamic particles
// (actual full-color PNG/SVG app icons, typed-letter stroke bursts, Backspace dispersion,
// cubic-bezier tendrils, and soft mouse-pointer spring repulsion).
Item {
    id: root
    property string query: ""
    property int editCursor: 0
    property var activeItem: null
    property bool clipMode: false
    property real ringCx: 220
    property real ringCy: 240
    property real ringR: 155
    property real wordX: 120
    property real wordY: 210
    property real wordH: 48
    property real scrollOffset: 0
    property string wordFontFamily: Theme.fontDisplay
    property int wordFontSize: Theme.sizeXl * 2
    property real iconX: 340
    property real iconY: 234
    property real iconSize: 74
    property var rowYs: []
    property real rowStartX: 520
    property int selectedRowIndex: 0

    property real _time: 0
    property bool formed: false
    property real _glyphStart: 0
    property real _focusY: 0
    property string _prevQuery: ""
    property real _mx: -999
    property real _my: -999
    property real _mvx: 0
    property real _mvy: 0
    property real _mouseStrength: 0
    property var _wordPoints: []
    property var _iconMask: []
    property string _iconAccent: "rgb(" + Math.round(Theme.prismPrimary.r * 255) + "," + Math.round(Theme.prismPrimary.g * 255) + "," + Math.round(Theme.prismPrimary.b * 255) + ")"
    property string _pendingUrl: ""
    property string _pendingBgUrl: ""
    property var _bgGrid: null
    property var _iconCache: ({})
    property var _particles: IE.createParticles(1450, 0x494E4B)
    property var _airborne: _particles.filter(p => p.airborne)
    property var _forming: []
    property var _cursorRef: ({ i: 0 })

    // a hidden PanelWindow keeps its items visible: gate on the window too, or the field runs all session
    readonly property bool shown: root.visible && !!Window.window && Window.window.visible
    readonly property bool liveMotion: root.shown && !Theme.reducedMotion
    readonly property var _inkRgb: [Math.round(Theme.text.r * 255), Math.round(Theme.text.g * 255), Math.round(Theme.text.b * 255)]
    readonly property string _fallbackRgb: "rgb(" + Math.round(Theme.prismPrimary.r * 255) + "," + Math.round(Theme.prismPrimary.g * 255) + "," + Math.round(Theme.prismPrimary.b * 255) + ")"

    function _rgba(c, a) { return "rgba(" + Math.round(c.r * 255) + "," + Math.round(c.g * 255) + "," + Math.round(c.b * 255) + "," + a + ")" }
    function _symbolKey(item) { return "sym:" + IE.symbolForItem(item, root.clipMode) }
    function _iconKey(item) {
        if (!item) return ""
        if (!root.clipMode && item.icon) {
            const ic = String(item.icon)
            if (ic.indexOf("/") === 0 || ic.indexOf("file://") === 0) return "url:" + (ic.indexOf("file://") === 0 ? ic : "file://" + ic)
            const p = Quickshell.iconPath(ic, true); if (p) return "url:" + p
        }
        return _symbolKey(item)
    }
    function _sampleTextPoints(str, xOffset) {
        if (!sampler.available || sampler.width < 2 || sampler.height < 2 || !str) return []
        const s = sampler.getContext("2d"); if (!s) return []
        s.clearRect(0, 0, sampler.width, sampler.height)
        s.font = "500 " + Math.round(root.wordFontSize) + "px " + (root.wordFontFamily || "sans-serif"); s.fillStyle = root._rgba(Theme.text, 1); s.textBaseline = "middle"
        s.fillText(str, -xOffset, sampler.height / 2)
        const bytes = s.getImageData(0, 0, sampler.width, sampler.height).data, pts = [], topY = root.wordY - (sampler.height - root.wordH) / 2
        for (let y = 0; y < sampler.height; y += 2) for (let x = 0; x < sampler.width; x += 2) if (bytes[(y * sampler.width + x) * 4 + 3] > 95) pts.push([root.wordX + x, topY + y])
        return pts
    }
    function _measureX(prefix) {
        if (!sampler.available || !prefix) return 0
        const s = sampler.getContext("2d"); if (!s) return 0
        s.font = "500 " + Math.round(root.wordFontSize) + "px " + (root.wordFontFamily || "sans-serif")
        return s.measureText(prefix).width - root.scrollOffset
    }
    function _sampleSymbolMask(sym) {
        if (!sym || !sampler.available) return { pts: [], accent: root._fallbackRgb }
        const cacheKey = "sym:" + sym; if (_iconCache[cacheKey]) return _iconCache[cacheKey]
        const s = sampler.getContext("2d"); if (!s) return { pts: [], accent: root._fallbackRgb }
        s.clearRect(0, 0, 56, 56); s.font = "bold " + (sym.length > 1 ? 22 : 40) + "px sans-serif"
        s.fillStyle = root._rgba(Theme.text, 1); s.textAlign = "center"; s.textBaseline = "middle"; s.fillText(sym, 28, 28); s.textAlign = "left"
        return (_iconCache[cacheKey] = IE.extractIconMask(s.getImageData(0, 0, 56, 56).data, 56, 56, 1, root._fallbackRgb, root._inkRgb))
    }
    function _resolveActiveMask() {
        const item = root.activeItem; if (!item || !sampler.available) { _iconMask = []; return }
        const key = _iconKey(item); if (_iconCache[key]) { _iconMask = _iconCache[key].pts; _iconAccent = _iconCache[key].accent; return }
        const sym = _sampleSymbolMask(IE.symbolForItem(item, root.clipMode)); _iconMask = sym.pts; _iconAccent = sym.accent
        if (key.indexOf("url:") === 0) { const url = key.slice(4); _pendingUrl = url; if (sampler.isImageLoaded(url)) _captureLoadedUrl(url); else sampler.loadImage(url) }
    }
    function _syncBgSampler(useRaw) {
        const raw = IE.toFileUrl(WallpaperService.current), thumb = !useRaw ? IE.toFileUrl(WallpaperService.thumbFor(WallpaperService.current)) : "", url = thumb || raw
        if (!url || !sampler.available) return
        if (sampler.isImageError(url)) { if (!useRaw && raw && raw !== url) _syncBgSampler(true); return }
        _pendingBgUrl = url; if (sampler.isImageLoaded(url)) _captureBgUrl(url); else sampler.loadImage(url)
    }
    function _captureBgUrl(url) {
        if (!sampler.available || !sampler.isImageLoaded(url)) return
        const s = sampler.getContext("2d"); if (!s) return
        s.clearRect(0, 0, 32, 18); s.drawImage(url, 0, 0, 32, 18); root._bgGrid = s.getImageData(0, 0, 32, 18).data
    }
    function _captureLoadedUrl(url) {
        if (!sampler.available || !sampler.isImageLoaded(url)) return
        const s = sampler.getContext("2d"); if (!s) return
        s.clearRect(0, 0, 56, 56); s.drawImage(url, 0, 0, 56, 56)
        const res = IE.extractIconMask(s.getImageData(0, 0, 56, 56).data, 56, 56, 2, root._fallbackRgb, root._inkRgb)
        _iconCache["url:" + url] = res
        if (url === _pendingUrl && res.pts.length > 0) { _iconMask = res.pts; _iconAccent = res.accent; _remorph() }
    }

    function _remorph() {
        _glyphStart = Date.now()
        const center = { x: root.iconX, y: root.iconY, size: root.iconSize }
        root.formed = IE.computeMorphTargets(root._particles, root._wordPoints, root._iconMask, center, root.ringCx, root.ringCy, root.ringR, root._time)
        fieldCanvas.requestPaint()
    }

    function syncAll() {
        if (!sampler.available || root.width < 10) return
        const prev = root._prevQuery, next = root.query
        root._wordPoints = next.length > 0 ? _sampleTextPoints(next, root.scrollOffset) : []
        if (next !== prev) {
            const diff = IE.diffEdit(prev, next, root.editCursor), now = Date.now()
            root._forming = root._forming.filter(f => now - f.born < IE.STROKE_TIME)
            if (!Theme.reducedMotion && next.length > prev.length && diff.insertedEnd > diff.insertedStart) {
                const lPx = root.wordX + _measureX(next.slice(0, diff.insertedStart))
                const rPx = root.wordX + _measureX(next.slice(0, diff.insertedEnd))
                const dots = root._wordPoints.filter(pt => pt[0] >= lPx - 2 && pt[0] <= rPx + 2)
                const burst = IE.buildFormationDots(dots.slice(0, 180), now, root._airborne, Math.max(1, root.width), Math.max(1, root.height), root.ringCx, root.ringCy, root.ringR, root._time, Theme.reducedMotion, root._cursorRef)
                if (burst.length) root._forming.push({ born: now, revert: false, dots: burst })
            } else if (next.length < prev.length && !Theme.reducedMotion) {
                const oldPts = _sampleTextPoints(prev, root.scrollOffset)
                const sliceX = root.wordX + _measureX(next.slice(0, diff.first))
                const lost = oldPts.filter(pt => pt[0] >= sliceX - 2).slice(0, 90)
                if (lost.length) {
                    const outDots = lost.map((pt, idx) => {
                        const seed = root._airborne[idx % root._airborne.length]
                        const dst = IE.ringHome(seed, root.ringCx, root.ringCy, root.ringR, root._time)
                        return { x: dst[0], y: dst[1], ox: pt[0], oy: pt[1], delay: idx * 1.2, duration: 220, bend: (seed.o - 0.5) * 48, seed: seed }
                    })
                    root._forming.push({ born: now, revert: true, dots: outDots })
                }
            }
            root._prevQuery = next
        }
        _resolveActiveMask()
        _remorph()
    }

    onQueryChanged: Qt.callLater(syncAll)
    onWordXChanged: if (sampler.available && query.length > 0) { root._wordPoints = _sampleTextPoints(query, root.scrollOffset); _remorph() }
    onIconXChanged: _remorph()
    onActiveItemChanged: { _resolveActiveMask(); _remorph() }
    onClipModeChanged: Qt.callLater(syncAll)
    onWidthChanged: Qt.callLater(syncAll)
    onHeightChanged: Qt.callLater(syncAll)
    onRowYsChanged: fieldCanvas.requestPaint()
    onSelectedRowIndexChanged: fieldCanvas.requestPaint()
    onShownChanged: if (shown) { _resolveActiveMask(); _syncBgSampler(); _remorph() } else { _forming = []; _mouseStrength = 0 }
    Connections { target: WallpaperService; function onCurrentChanged() { root._syncBgSampler() } }

    HoverHandler { id: ptrHover; enabled: root.liveMotion; blocking: false }

    FrameAnimation {
        running: root.liveMotion
        onTriggered: {
            root._time += Math.min(0.05, frameTime)
            if (ptrHover.hovered) {
                const px = ptrHover.point.position.x, py = ptrHover.point.position.y
                root._mvx = root._mx > -500 ? (px - root._mx) * 0.65 : 0; root._mvy = root._my > -500 ? (py - root._my) * 0.65 : 0
                root._mx = px; root._my = py; root._mouseStrength = Math.min(1, root._mouseStrength + 0.16)
            } else {
                root._mvx *= 0.7; root._mvy *= 0.7; root._mouseStrength = Math.max(0, root._mouseStrength - 0.08)
            }
            const targetY = (root.rowYs && root.rowYs.length > root.selectedRowIndex) ? root.rowYs[root.selectedRowIndex] : root.ringCy
            root._focusY = root._focusY <= 0 ? targetY : root._focusY + (targetY - root._focusY) * 0.24
            fieldCanvas.requestPaint()
        }
    }

    WallpaperTex { id: wallTex }

    ShaderEffect {
        id: ringShader
        property real ringAlpha: root.formed ? 0.56 : 1.0
        anchors.fill: parent
        visible: root.visible && width > 0 && height > 0
        fragmentShader: Qt.resolvedUrl("../../components/shaders/inkform-ring.frag.qsb")
        readonly property vector2d res: Qt.vector2d(Math.max(1, width), Math.max(1, height))
        readonly property vector2d ringCenter: Qt.vector2d(root.ringCx, root.ringCy)
        readonly property real ringRadius: root.ringR
        readonly property real time: root._time
        readonly property real mouseStrength: root._mouseStrength
        readonly property vector2d mousePos: Qt.vector2d(root._mx, root._my)
        readonly property color baseColor: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, Math.max(0.22, Math.min(0.46, Theme.glassFloor * 0.55)))
        readonly property color inkColor: Theme.text
        readonly property color primaryColor: Theme.prismPrimary
        readonly property color secondaryColor: Theme.prismSecondary
        readonly property color tertiaryColor: Theme.prismTertiary
        readonly property real hasBgTex: wallTex.ready ? 1.0 : 0.0
        readonly property var bgTex: wallTex
        Behavior on ringAlpha { NumberAnimation { duration: Theme.animMs(300); easing.type: Easing.OutCubic } }
    }

    Canvas {
        id: sampler
        visible: false; width: 480; height: 96; renderTarget: Canvas.Image
        onAvailableChanged: if (available) Qt.callLater(() => { root._syncBgSampler(); root.syncAll() })
        onImageLoaded: {
            if (root._pendingUrl && isImageLoaded(root._pendingUrl)) root._captureLoadedUrl(root._pendingUrl)
            if (root._pendingBgUrl && isImageLoaded(root._pendingBgUrl)) root._captureBgUrl(root._pendingBgUrl)
            else if (root._pendingBgUrl && isImageError(root._pendingBgUrl)) root._syncBgSampler(true)
        }
    }

    Canvas {
        id: fieldCanvas
        anchors.fill: parent
        renderTarget: Canvas.FramebufferObject
        renderStrategy: Canvas.Cooperative
        onPaint: {
            const c = getContext("2d")
            if (!c || width < 4 || height < 4) return
            c.clearRect(0, 0, width, height)
            const now = Date.now(), t = root.liveMotion ? root._time : 0
            const repulseActive = ptrHover.hovered && root.liveMotion
            const arcFade = root.formed ? 0.45 : 1.0
            for (let k = 0; k < 64; k++) {
                const seed = root._particles[k], l = seed.lane, a0 = 0.24 + ((seed.a + t * (0.003 + seed.s * 0.004)) % 1.0) * 4.95, len = 0.24 + seed.o * 1.25
                c.beginPath()
                for (let j = 0; j <= 16; j++) {
                    const a = Math.min(6.10, a0 + len * j / 16)
                    const rr = root.ringR * (IE.contour(a, l, t) + l * (0.09 + 0.05 * Math.sin(a * 3 + 1)) + 0.008 * Math.sin(19 * a + k))
                    let xx = root.ringCx + Math.cos(a) * rr, yy = root.ringCy + Math.sin(a) * rr * 0.94
                    if (root._mouseStrength > 0.01) {
                        const dx = xx - root._mx, dy = yy - root._my, d = Math.hypot(dx, dy)
                        if (d < 118 && d > 0.5) { const w = Math.pow(1 - d / 118, 2) * 30 * root._mouseStrength; xx += dx / d * w; yy += dy / d * w }
                    }
                    if (j === 0) c.moveTo(xx, yy); else c.lineTo(xx, yy)
                }
                c.lineWidth = 0.4 + seed.s * 0.85
                c.strokeStyle = k % 5 === 0 ? root._rgba(Theme.prismPrimary, (0.14 + seed.o * 0.20) * arcFade)
                              : k % 7 === 0 ? root._rgba(Theme.prismTertiary, (0.12 + seed.o * 0.16) * arcFade)
                              : root._rgba(Theme.text, (0.08 + seed.o * 0.18) * arcFade)
                c.stroke()
            }
            const ys = root.rowYs || []
            const focusY = root.liveMotion && root._focusY > 0 ? root._focusY : (ys[root.selectedRowIndex] || root.ringCy)
            const hasIcon = root._iconMask && root._iconMask.length > 0
            const sx = (root.formed || hasIcon) ? (root.iconX + root.iconSize * 0.44) : (root.ringCx + root.ringR * 0.84)
            const sy = (root.formed || hasIcon) ? root.iconY : (root.ringCy + root.ringR * 0.12)
            const curves = IE.streamCurves(sx, sy, ys, root.rowStartX, root.selectedRowIndex, focusY, root.ringR, t)
            for (let i = 0; i < curves.length; i++) {
                const cv = curves[i]; c.beginPath(); c.moveTo(cv.sx, cv.sy); c.bezierCurveTo(cv.c1x, cv.c1y, cv.c2x, cv.c2y, cv.ex, cv.ey)
                c.lineWidth = cv.primary ? 1.0 : 0.48; c.strokeStyle = cv.active ? (cv.primary ? root._iconAccent : root._rgba(Theme.prismSecondary, 0.28)) : root._rgba(Theme.textSecondary, 0.22); c.stroke()
                if (cv.active && root.liveMotion) {
                    const pt = IE.bezierPoint(cv, (t * (0.38 + (i % 4) * 0.07) + i * 0.19) % 1)
                    c.fillStyle = cv.primary ? root._iconAccent : root._rgba(Theme.prismSecondary, 0.58)
                    c.fillRect(pt[0] - 1, pt[1] - 1, cv.primary ? 2.4 : 1.7, cv.primary ? 2.4 : 1.7)
                }
            }
            const elapsed = Math.max(0, now - root._glyphStart)
            for (let i = 0; i < root._particles.length; i++) {
                const p = root._particles[i]
                if (p.airborne) {
                    if (!root.liveMotion || now < p.borrowedUntil) continue
                    const dp = IE.pullFromBackground(p, width, height, root.ringCx, root.ringCy, root.ringR, t); p.x = dp[0]; p.y = dp[1]
                    IE.stepRepulsion(p, root._mx, root._my, root._mvx, root._mvy, repulseActive, 118, 20)
                    const col = IE.sampleBgGridColor(root._bgGrid, 32, 18, p.x, p.y, width, height, p.o > 0.72 ? root._fallbackRgb : root._rgba(Theme.text, 0.34), root._inkRgb)
                    c.globalAlpha = dp[4] * (0.42 + 0.42 * p.o); c.fillStyle = col; c.strokeStyle = col
                    const px = p.x + p.rx, py = p.y + p.ry, dx = px - (dp[2] + p.rx), dy = py - (dp[3] + p.ry)
                    if (Math.hypot(dx, dy) > 0.6 && Math.hypot(dx, dy) <= 14) { c.lineWidth = 0.95; c.beginPath(); c.moveTo(dp[2] + p.rx, dp[3] + p.ry); c.lineTo(px, py); c.stroke() }
                    const sz = 0.95 + p.s * 1.10; c.fillRect(px, py, sz, sz); c.globalAlpha = 1; continue
                }
                if (!root.formed && !p.icon && p.o < 0.42) continue
                const dur = (root.formed && !p.icon) ? IE.LETTER_MS : IE.GLYPH_MS
                const u = Theme.reducedMotion ? 1 : Math.min(1, elapsed / dur), ease = 1 - Math.pow(1 - u, 3)
                let tx, ty
                if (p.icon || root.formed) { tx = p.dx; ty = p.dy }
                else { const rh = IE.ringHome(p, root.ringCx, root.ringCy, root.ringR, t); tx = rh[0]; ty = rh[1] }
                if (p.icon && root.liveMotion) { tx += Math.cos(t * (0.42 + p.s * 0.32) + p.a * 6.283) * 0.38; ty += Math.sin(t * (0.38 + p.o * 0.30) + p.s * 6.283) * 0.38 }
                if (root.formed && !p.icon && p.o > 0.965 && root.liveMotion) {
                    const ph = t * (0.65 + p.s) + p.a * Math.PI * 2, sp = 3 + 14 * p.s
                    tx += Math.cos(ph) * sp; ty += Math.sin(ph) * sp * 0.65 - sp * 0.45
                }
                const dist = Math.min(root.ringR, Math.hypot(tx - p.ox, ty - p.oy))
                const bend = Math.sin(Math.PI * u) * (p.a - 0.5) * dist * 0.24
                p.x = p.ox + (tx - p.ox) * ease + bend; p.y = p.oy + (ty - p.oy) * ease - bend * 0.6
                IE.stepRepulsion(p, root._mx, root._my, root._mvx, root._mvy, repulseActive, 118, 20)
                if (root.formed && !p.icon && p.o <= 0.93 && u >= 0.95) continue
                c.fillStyle = p.icon && p.color ? p.color
                            : (root.formed && !p.icon) ? root._rgba(Theme.text, 0.22 + 0.34 * p.o)
                            : (p.o > 0.84 ? root._rgba(Theme.prismPrimary, 0.35 + 0.35 * p.o) : root._rgba(Theme.text, 0.18 + 0.38 * p.o))
                const ps = p.icon ? 1.85 : (root.formed ? 1.1 : (0.75 + p.s * 1.1))
                c.fillRect(p.x + p.rx, p.y + p.ry, ps, ps)
            }
            root._forming = root._forming.filter(f => now - f.born < IE.STROKE_TIME)
            for (let fi = 0; fi < root._forming.length; fi++) {
                const f = root._forming[fi]
                for (let di = 0; di < f.dots.length; di++) {
                    const d = f.dots[di], u = Math.min(1, (now - f.born - d.delay) / d.duration)
                    if (u < 0) continue
                    const v = u * u * (3 - 2 * u), dx = d.x - d.ox, dy = d.y - d.oy, ln = Math.hypot(dx, dy) || 1
                    const curl = Math.sin(Math.PI * u) * d.bend
                    c.fillStyle = (!f.revert && u < 0.65 && root._bgGrid)
                        ? IE.sampleBgGridColor(root._bgGrid, 32, 18, d.ox, d.oy, width, height, root._fallbackRgb, root._inkRgb)
                        : root._rgba(Theme.text, f.revert ? (0.75 * (1 - u)) : (0.28 + 0.70 * v))
                    c.fillRect(d.ox + dx * v - dy / ln * curl, d.oy + dy * v + dx / ln * curl, 1.4, 1.4)
                }
            }
        }
    }
}
