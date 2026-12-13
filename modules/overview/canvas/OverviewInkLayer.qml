pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "OverviewInkEngine.js" as OE

// OverviewInkLayer — Shared 32ms living-ink particle, tendril, morph & drag-tether coordinator.
// Draws back halo + spine tendrils behind cards; feeds frontInkCanvas above cards for drag/search/close morphs.
Item {
    id: root

    required property CanvasOverview host
    property Canvas frontCanvas: null

    readonly property bool liveMotion: host.inkActive && root.width > 0 && root.height > 0
    readonly property int targetWsId: host.targetId > 0 ? host.targetId : host.activeId
    readonly property int focusWsId: {
        if (host.dropWs > 0) return host.dropWs
        if (host.highlightedMatchWsId > 0) return host.highlightedMatchWsId
        if (host.hoverId > 0) return host.hoverId
        if (host.wsList && host.wsList.length > 0) {
            const idx = Math.max(0, Math.min(host.selectedIdx, host.wsList.length - 1))
            if (host.wsList[idx]) return host.wsList[idx].id
        }
        return host.activeId
    }
    readonly property bool dragMoving: Boolean(host.drag && host.dragAddr !== "")
    readonly property var activeMatch: (host.searchActive && host.matches && host.matches.length > 0)
        ? host.matches[Math.max(0, Math.min(host.selIdx, host.matches.length - 1))] : null
    readonly property string morphMode: {
        if (dragMoving && host.dropWs > 0) return "dropSlot"
        if (!host.searchActive && !host.editMode && !host.hudOpen && !host.folded && host.overviewInkMode === "full") return "plus"
        return "orbit"
    }
    readonly property bool hasFrontWork: dragMoving || morphMode === "plus" || host.phase === "closing"

    // Exposed shader properties
    property real inkTime: 0
    property real _mx: -999
    property real _my: -999
    property real _mvx: 0
    property real _mvy: 0
    property real mouseStrength: 0
    readonly property vector2d mousePos: Qt.vector2d(_mx, _my)
    property real _fx: width * 0.5
    property real _fy: height * 0.5
    readonly property vector2d focusPos: Qt.vector2d(_fx, _fy)
    readonly property real focusAlpha: host.inkActive ? (host.hudOpen ? 0.35 : 0.95) : 0.0

    property var _particles: OE.createParticles(host.overviewInkMode === "subtle" ? 230 : 460, 0x4F56494B)
    property var _spineSpan: null
    property var _tendrils: []
    property var _tethers: []
    property var _bgGrid: null
    property string _pendingBgUrl: ""
    property real _closeRippleStart: 0

    readonly property string _signalCss: _rgba(Theme.signal, 1)
    readonly property string _textCss: _rgba(Theme.text, 1)
    readonly property string _priCss: _rgba(Theme.prismPrimary, 1)
    readonly property string _secCss: _rgba(Theme.prismSecondary, 1)
    readonly property string _terCss: _rgba(Theme.prismTertiary, 1)
    readonly property var _inkRgb: [Math.round(Theme.text.r * 255), Math.round(Theme.text.g * 255), Math.round(Theme.text.b * 255)]
    readonly property var _palette: {
        // text + prism only: wallpaper swatches and the tertiary (often chartreuse = nominal) made the halo read as noise
        return [_textCss, _priCss, _secCss]
    }

    function _rgba(c, a) { return "rgba(" + Math.round(c.r * 255) + "," + Math.round(c.g * 255) + "," + Math.round(c.b * 255) + "," + a + ")" }
    function _particleColor(p) {
        if (p.color) return p.color
        if (p.role === "halo") return root._signalCss   // the active card's halo is the selection: one colour
        if (root._bgGrid && (p.role === "ambient" || (p.a > 0.62 && p.role === "spine")))
            return OE.sampleBgGridColor(root._bgGrid, 32, 18, p.x, p.y, root.width, root.height, root._priCss, root._inkRgb)
        const pal = root._palette
        return p.o < 0.38 ? root._signalCss : (p.o < 0.68 ? root._textCss : pal[Math.floor(p.a * pal.length) % pal.length])
    }
    function _syncBgSampler() {
        const url = OE.toFileUrl(WallpaperService.thumbFor(WallpaperService.current) || WallpaperService.current)
        if (!url || !bgSampler.available) return
        _pendingBgUrl = url; if (bgSampler.isImageLoaded(url)) _captureBgUrl(url); else bgSampler.loadImage(url)
    }
    function _captureBgUrl(url) {
        if (!bgSampler.available || !bgSampler.isImageLoaded(url)) return
        const s = bgSampler.getContext("2d"); if (!s) return
        s.clearRect(0, 0, 32, 18); s.drawImage(url, 0, 0, 32, 18); root._bgGrid = s.getImageData(0, 0, 32, 18).data
    }
    function _audioEnergy() {
        const sp = AudioService.spectrum; if (!MprisService.hasPlayer || !sp || !sp.length) return 0
        let sum = 0; const n = Math.min(4, sp.length)
        for (let i = 0; i < n; i++) sum += Number(sp[i]) || 0
        return Math.min(1, sum / Math.max(1, n))
    }
    function _retintPalette() { for (let i = 0; i < _particles.length; i++) _particles[i].color = "" }

    function _syncHalo(fromSpine) {
        if (!host.inkActive) return
        const r = host.cardScreenRect(focusWsId)
        if (!r) return
        const origin = fromSpine ? [root.width * 0.5, root.height * 0.5] : null
        OE.assignHaloTargets(_particles, r, Date.now(), fromSpine ? 420 : 300, origin, Theme.reducedMotion)
    }
    function _syncMorph(fromSpine) {
        if (!host.inkActive) return
        const now = Date.now()
        const origin = fromSpine ? [root.width * 0.5, root.height * 0.5] : null
        if (morphMode === "dropSlot") {
            const slotR = host.dropSlotScreenRect(host.dropWs)
            if (slotR) OE.assignMorphTargets(_particles, "dropSlot", { rect: slotR, color: _signalCss, originPt: origin }, now, 180, Theme.reducedMotion)
        } else if (morphMode === "plus") {
            const nr = host.newCardScreenRect()
            if (nr) OE.assignMorphTargets(_particles, "plus", { rect: nr, originPt: origin }, now, 280, Theme.reducedMotion)
        } else {
            const r = host.cardScreenRect(focusWsId)
            OE.assignMorphTargets(_particles, "orbit", { rect: r, cx: root.width * 0.5, cy: root.height * 0.5, originPt: origin }, now, 280, Theme.reducedMotion)
        }
    }
    function _paintCurveList(ctx, curves, lineW, alphaBase) {
        for (let i = 0; i < curves.length; i++) {
            const cv = curves[i]
            ctx.beginPath(); ctx.moveTo(cv.sx, cv.sy); ctx.bezierCurveTo(cv.c1x, cv.c1y, cv.c2x, cv.c2y, cv.ex, cv.ey)
            const alpha = cv.focus === undefined ? alphaBase : Math.min(1, alphaBase * (cv.focus ? 1.45 : cv.active ? 0.76 : 0.55))
            ctx.lineWidth = cv.primary ? lineW * (cv.focus ? 1.2 : 1) : Math.max(0.7, lineW * 0.62)
            ctx.strokeStyle = cv.focus || cv.primary ? _rgba(Theme.signal, alpha) : _rgba(Theme.prismSecondary, alpha * 0.58)
            ctx.stroke()
            if (cv.droplets) {
                for (let d = 0; d < cv.droplets.length; d++) {
                    ctx.beginPath(); ctx.arc(cv.droplets[d][0], cv.droplets[d][1], cv.primary ? 2.4 : 1.6, 0, Math.PI * 2)
                    ctx.fillStyle = _rgba(Theme.signal, Math.min(1, alpha * 1.45)); ctx.fill()
                }
            }
        }
    }
    function paintFront(ctx, w, h) {
        ctx.clearRect(0, 0, w, h)
        if (!host.inkActive) return
        const subtle = host.overviewInkMode === "subtle"
        if (dragMoving && _tethers.length) _paintCurveList(ctx, _tethers, subtle ? 1.1 : 1.5, subtle ? 0.42 : 0.72)
        if (morphMode !== "orbit") {
            for (let i = 0; i < _particles.length; i++) {
                const p = _particles[i]
                if (p.role !== "morph" || !isFinite(p.x) || !isFinite(p.y)) continue
                ctx.globalAlpha = p.alpha * (subtle ? 0.65 : 0.95)
                ctx.fillStyle = _particleColor(p)
                ctx.beginPath(); ctx.arc(p.x + p.rx, p.y + p.ry, p.size, 0, Math.PI * 2); ctx.fill()
            }
            ctx.globalAlpha = 1
        }
        if (host.phase === "closing" && _closeRippleStart > 0) {
            const tr = host.cardScreenRect(targetWsId)
            const rp = OE.clamp((Date.now() - _closeRippleStart) / 240, 0, 1)
            if (tr && rp < 1) {
                const pad = 4 + rp * 22
                ctx.strokeStyle = _rgba(Theme.signal, (1 - rp) * 0.85); ctx.lineWidth = 2 * (1 - rp * 0.5)
                ctx.strokeRect(tr.x - pad, tr.y - pad, tr.w + pad * 2, tr.h + pad * 2)
            }
        }
    }

    onFocusWsIdChanged: Qt.callLater(() => { _syncHalo(false); if (morphMode === "plus" || morphMode === "orbit") _syncMorph(false) })
    onMorphModeChanged: Qt.callLater(() => _syncMorph(false))
    Connections {
        target: host
        function onOverviewInkModeChanged() {
            root._particles = OE.createParticles(host.overviewInkMode === "subtle" ? 230 : 460, 0x4F56494B)
            Qt.callLater(() => { root._syncHalo(false); root._syncMorph(false) })
        }
        function onPhaseChanged() {
            if (host.phase === "opening") { root._fx = root.width * 0.5; root._fy = root.height * 0.5; Qt.callLater(() => { root._syncHalo(true); root._syncMorph(true) }) }
            else if (host.phase === "canvas") Qt.callLater(() => { root._syncHalo(false); root._syncMorph(false) })
            else if (host.phase === "closing") {
                root._closeRippleStart = Date.now()
                const tr = host.cardScreenRect(root.targetWsId); if (tr) OE.triggerCloseSnap(root._particles, tr, root._closeRippleStart)
            } else if (host.phase === "idle") { root._tendrils = []; root._tethers = []; root.mouseStrength = 0 }
        }
        function onDragModeChanged() { if (root.morphMode === "dropSlot") Qt.callLater(() => root._syncMorph(false)) }
        function onDropWsChanged() { if (root.morphMode === "dropSlot") Qt.callLater(() => root._syncMorph(false)) }
        function onEditModeChanged() { Qt.callLater(() => { root._syncHalo(false); root._syncMorph(false) }) }
    }
    Connections {
        target: Theme
        function onPrismPrimaryChanged() { root._retintPalette() }
    }
    Connections {
        target: WallpaperService
        function onCurrentChanged() { root._syncBgSampler() }
    }

    HoverHandler { id: ptrHover; enabled: root.liveMotion; blocking: false }
    Canvas {
        id: bgSampler; visible: false; width: 32; height: 18; renderTarget: Canvas.Image
        onAvailableChanged: if (available) root._syncBgSampler()
        onImageLoaded: if (root._pendingBgUrl && isImageLoaded(root._pendingBgUrl)) root._captureBgUrl(root._pendingBgUrl)
    }

    Timer {
        interval: 32; repeat: true; running: root.liveMotion
        onTriggered: {
            const now = Date.now()
            root.inkTime += 0.032
            if (root.dragMoving) {
                root._mvx = root._mx > -500 ? (root.host.dragX - root._mx) * 0.6 : 0
                root._mvy = root._my > -500 ? (root.host.dragY - root._my) * 0.6 : 0
                root._mx = root.host.dragX; root._my = root.host.dragY
                root.mouseStrength = 1.0
            } else if (ptrHover.hovered) {
                const px = ptrHover.point.position.x, py = ptrHover.point.position.y
                root._mvx = root._mx > -500 ? (px - root._mx) * 0.6 : 0; root._mvy = root._my > -500 ? (py - root._my) * 0.6 : 0
                root._mx = px; root._my = py; root.mouseStrength = Math.min(1, root.mouseStrength + 0.16)
            } else {
                root._mvx *= 0.7; root._mvy *= 0.7; root.mouseStrength = Math.max(0, root.mouseStrength - 0.08)
            }
            const haloRect = root.host.cardScreenRect(root.focusWsId)
            const fcx = haloRect ? (haloRect.x + haloRect.w * 0.5) : (root.width * 0.5)
            const fcy = haloRect ? (haloRect.y + haloRect.h * 0.5) : (root.height * 0.5)
            if (root._fx <= 1 && root._fy <= 1) { root._fx = fcx; root._fy = fcy }
            else { root._fx += (fcx - root._fx) * 0.18; root._fy += (fcy - root._fy) * 0.18 }

            const rects = {}, nodes = {}, wl = root.host.wsList || []
            for (let i = 0; i < wl.length; i++) {
                const id = wl[i].id, cr = root.host.cardScreenRect(id), sp = root.host.spineNodePos(id)
                if (cr) rects[id] = cr; if (sp) nodes[id] = sp
            }
            root._spineSpan = root.host.spineSpanScreenRect()
            root._tendrils = OE.spineTendrils(nodes, rects, root.focusWsId, root.host.activeId, root.inkTime)
            const peelCurves = []
            for (let i = 0; i < root._tendrils.length; i++) if (root._tendrils[i].focus) peelCurves.push(root._tendrils[i])
            root._tethers = root.dragMoving
                ? OE.dragTetherCurves({ x: root.host.drag.x0, y: root.host.drag.y0 }, { x: root.host.dragX, y: root.host.dragY },
                    root.host.dropWs > 0 ? root.host.cardScreenRect(root.host.dropWs) : null, root.inkTime) : []
            const plusRect = root.morphMode === "plus" ? root.host.newCardScreenRect() : null
            const dropSlotRect = root.morphMode === "dropSlot" ? root.host.dropSlotScreenRect(root.host.dropWs) : null

            OE.stepParticles(root._particles, now, root.inkTime, {
                w: root.width, h: root.height, cx: root.width * 0.5, cy: root.height * 0.5,
                haloRect: haloRect, morphMode: root.morphMode, plusRect: plusRect, dropSlotRect: dropSlotRect,
                spineSpan: root._spineSpan, peelCurves: peelCurves, snapping: root.host.phase === "closing"
            }, { x: root._mx, y: root._my, vx: root._mvx, vy: root._mvy, active: root.mouseStrength > 0.05 }, root._audioEnergy(), Theme.reducedMotion)

            backCanvas.requestPaint()
            if (root.frontCanvas && root.hasFrontWork) root.frontCanvas.requestPaint()
        }
    }

    Canvas {
        id: backCanvas
        anchors.fill: parent; visible: root.liveMotion; renderTarget: Canvas.FramebufferObject
        opacity: OE.clamp((root.host.prog - 0.15) / 0.65, 0, 1) * (1 - OE.clamp(root.host.closeP / 0.65, 0, 1))
        onPaint: {
            const ctx = getContext("2d"); if (!ctx) return
            ctx.clearRect(0, 0, width, height)
            const subtle = root.host.overviewInkMode === "subtle", cardMul = subtle ? 0.58 : 1.0
            const haloSettle = root.host.phase === "opening" ? OE.clamp((root.host.prog - 0.55) / 0.45, 0, 1) : 1.0, hudDim = root.host.hudOpen ? 0.16 : 1.0, sp = root._spineSpan
            if (sp) {
                const dx = sp.x1 - sp.x0, dy = sp.y1 - sp.y0, len = Math.max(1, Math.hypot(dx, dy)), nx = -dy / len, ny = dx / len
                ctx.lineWidth = subtle ? 1.0 : 1.3; ctx.strokeStyle = root._rgba(Theme.signal, (subtle ? 0.22 : 0.42) * Math.max(0.2, root.host.prog))
                for (let f = -1; f <= 1; f += 2) {
                    const wv = Math.sin(root.inkTime * 1.9 + f) * 7 * f
                    ctx.beginPath(); ctx.moveTo(sp.x0, sp.y0)
                    ctx.bezierCurveTo(sp.x0 + dx * 0.33 + nx * wv, sp.y0 + dy * 0.33 + ny * wv, sp.x0 + dx * 0.66 - nx * wv, sp.y0 + dy * 0.66 - ny * wv, sp.x1, sp.y1); ctx.stroke()
                }
            }
            if (root._tendrils.length) root._paintCurveList(ctx, root._tendrils, subtle ? 0.95 : 1.25, (subtle ? 0.24 : 0.44) * Math.max(0.15, root.host.prog) * (root.host.hudOpen ? 0.25 : 1.0))
            for (let i = 0; i < root._particles.length; i++) {
                const p = root._particles[i]
                if (p.role === "morph" && root.morphMode !== "orbit") continue
                if (!isFinite(p.x) || !isFinite(p.y)) continue
                const roleMul = p.role === "spine" ? (cardMul * (root.host.hudOpen ? 0.92 : 1.0))
                              : p.role === "ambient" ? (cardMul * (root.host.hudOpen ? 0.5 : 1.0) * (p.fade || 1))
                              : (p.role === "morph" ? (cardMul * haloSettle * hudDim * 0.38) : (cardMul * haloSettle * hudDim))
                if (roleMul <= 0.01) continue
                const col = root._particleColor(p), px = p.x + p.rx, py = p.y + p.ry
                ctx.globalAlpha = p.alpha * roleMul; ctx.fillStyle = col; ctx.strokeStyle = col
                if ((p.role === "spine" || p.role === "ambient") && isFinite(p.px) && isFinite(p.py)) {
                    const sx = p.px + p.rx, sy = p.py + p.ry, slen = Math.hypot(px - sx, py - sy), cap = p.role === "spine" ? 18 : 12
                    if (slen > 0.6 && slen <= cap) { ctx.lineWidth = Math.max(0.75, p.size * 0.70); ctx.beginPath(); ctx.moveTo(sx, sy); ctx.lineTo(px, py); ctx.stroke() }
                }
                ctx.beginPath(); ctx.arc(px, py, p.size, 0, Math.PI * 2); ctx.fill()
            }
            ctx.globalAlpha = 1
        }
    }
}
