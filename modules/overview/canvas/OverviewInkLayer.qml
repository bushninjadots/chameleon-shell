pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "OverviewInkEngine.js" as OE
import "OverviewInkMarks.js" as M

// OverviewInkLayer — Shared 32ms living-ink particle, tendril, morph & drag-tether coordinator.
// Draws back halo + spine tendrils behind cards; feeds the front marks above cards for drag/search/close morphs.
Item {
    id: root

    required property var host      // the CanvasOverview; not by its type, which needs this file
    property OverviewInkMarks front: null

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

    property var _particles: OE.createParticles(host.overviewInkMode === "subtle" ? 230 : 460, 0x4F56494B)
    property var _spineSpan: null
    property var _tendrils: []
    property var _tethers: []
    property var _bgGrid: null
    // the wallpaper grid's 32x18 colours, built once per wallpaper/theme
    readonly property var _bgInks: {
        const g = _bgGrid; if (!g || !g.length) return null
        const out = []
        for (let i = 0; i < 32 * 18; i++) out.push(OE.sampleBgGridColor(g, 32, 18, (i % 32) + 0.5, Math.floor(i / 32) + 0.5, 32, 18, "", _text).match(/\d+/g).map(Number))
        return out
    }
    // full tick rate only while something moves (a flight, a drag, opening/closing, the pointer). After that the drift slows
    // down over REST ms and rests: nothing is computed or drawn until something moves again. With music it goes on, slowly.
    readonly property int restMs: 2400
    property real _busyUntil: 0
    property bool _resting: false
    property real _pace: 1
    function wake(ms) { _busyUntil = Math.max(_busyUntil, Date.now() + ms); _resting = false }
    // whatever moves or fades the cards and the spine under the ink
    readonly property string _scene: [host.activeId, host.camX, host.camY, host.effZoom, host.hudP, host.spineIn, host.folded, host.editMode, width, height, (host.wsList || []).map(w => w.id + (w.isNew ? "n" : ""))].join(" ")
    on_SceneChanged: wake(600)
    readonly property bool _music: MprisService.playing
    on_MusicChanged: wake(600)
    on_PaletteChanged: wake(100)
    on_BgInksChanged: wake(100)
    property string _pendingBgUrl: ""
    property real _closeRippleStart: 0

    readonly property var _signal: _rgb(Theme.signal)
    readonly property var _text: _rgb(Theme.text)
    readonly property var _primary: _rgb(Theme.prismPrimary)
    readonly property var _secondary: _rgb(Theme.prismSecondary)
    // text + prism only: wallpaper swatches and the tertiary (often chartreuse = nominal) made the halo read as noise
    readonly property var _palette: [_text, _primary, _secondary]

    function _rgb(c) { return [Math.round(c.r * 255), Math.round(c.g * 255), Math.round(c.b * 255)] }
    function _particleColor(p) {
        if (p.color) return p.color
        if (p.role === "halo") return root._signal   // the active card's halo is the selection: one colour
        if (root._bgInks && (p.role === "ambient" || (p.a > 0.62 && p.role === "spine"))) {
            const gx = OE.clamp(Math.floor((p.x / Math.max(1, root.width)) * 32), 0, 31), gy = OE.clamp(Math.floor((p.y / Math.max(1, root.height)) * 18), 0, 17)
            return root._bgInks[gy * 32 + gx]
        }
        const pal = root._palette
        return p.o < 0.38 ? root._signal : (p.o < 0.68 ? root._text : pal[Math.floor(p.a * pal.length) % pal.length])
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
        wake(600)
        const origin = fromSpine ? [root.width * 0.5, root.height * 0.5] : null
        OE.assignHaloTargets(_particles, r, Date.now(), fromSpine ? 420 : 300, origin, Theme.reducedMotion)
    }
    function _syncMorph(fromSpine) {
        if (!host.inkActive) return
        wake(600)
        const now = Date.now()
        const origin = fromSpine ? [root.width * 0.5, root.height * 0.5] : null
        if (morphMode === "dropSlot") {
            const slotR = host.dropSlotScreenRect(host.dropWs)
            if (slotR) OE.assignMorphTargets(_particles, "dropSlot", { rect: slotR, color: _signal, originPt: origin }, now, 180, Theme.reducedMotion)
        } else if (morphMode === "plus") {
            const nr = host.newCardScreenRect()
            if (nr) OE.assignMorphTargets(_particles, "plus", { rect: nr, originPt: origin }, now, 280, Theme.reducedMotion)
        } else {
            const r = host.cardScreenRect(focusWsId)
            OE.assignMorphTargets(_particles, "orbit", { rect: r, cx: root.width * 0.5, cy: root.height * 0.5, originPt: origin }, now, 280, Theme.reducedMotion)
        }
    }
    function _addCurves(sheet, curves, lineW, alphaBase) {
        for (let i = 0; i < curves.length; i++) {
            const cv = curves[i], lit = cv.focus || cv.primary
            const alpha = cv.focus === undefined ? alphaBase : Math.min(1, alphaBase * (cv.focus ? 1.45 : cv.active ? 0.76 : 0.55))
            M.curve(sheet, cv, cv.primary ? lineW * (cv.focus ? 1.2 : 1) : Math.max(0.7, lineW * 0.62), lit ? _signal : _secondary, lit ? alpha : alpha * 0.58)
            for (let d = 0; d < (cv.droplets || []).length; d++)
                M.dot(sheet, cv.droplets[d][0], cv.droplets[d][1], cv.primary ? 2.4 : 1.6, _signal, Math.min(1, alpha * 1.45))
        }
    }
    function _drawFront() {
        if (!front || !front.begin()) return
        const subtle = host.overviewInkMode === "subtle", mul = subtle ? 0.65 : 0.95, sheet = front.sheet
        if (dragMoving) _addCurves(sheet, _tethers, subtle ? 1.1 : 1.5, subtle ? 0.42 : 0.72)
        if (morphMode !== "orbit") for (let i = 0; i < _particles.length; i++) {
            const p = _particles[i]
            if (p.role === "morph" && isFinite(p.x) && isFinite(p.y)) M.dot(sheet, p.x + p.rx, p.y + p.ry, p.size, _particleColor(p), p.alpha * mul)
        }
        front.end()
    }
    function _drawBack() {
        if (!back.begin()) return
        const subtle = host.overviewInkMode === "subtle", cardMul = subtle ? 0.58 : 1.0, sheet = back.sheet
        const haloSettle = host.phase === "opening" ? OE.clamp((host.prog - 0.55) / 0.45, 0, 1) : 1.0, hudDim = host.hudOpen ? 0.16 : 1.0, sp = _spineSpan
        if (sp) {
            const dx = sp.x1 - sp.x0, dy = sp.y1 - sp.y0, len = Math.max(1, Math.hypot(dx, dy)), nx = -dy / len, ny = dx / len
            for (let f = -1; f <= 1; f += 2) {
                const wv = Math.sin(inkTime * 1.9 + f) * 7 * f
                M.curve(sheet, { sx: sp.x0, sy: sp.y0, c1x: sp.x0 + dx * 0.33 + nx * wv, c1y: sp.y0 + dy * 0.33 + ny * wv,
                    c2x: sp.x0 + dx * 0.66 - nx * wv, c2y: sp.y0 + dy * 0.66 - ny * wv, ex: sp.x1, ey: sp.y1 },
                    subtle ? 1.0 : 1.3, _signal, (subtle ? 0.22 : 0.42) * Math.max(0.2, host.prog))
            }
        }
        _addCurves(sheet, _tendrils, subtle ? 0.95 : 1.25, (subtle ? 0.24 : 0.44) * Math.max(0.15, host.prog) * (host.hudOpen ? 0.25 : 1.0))
        for (let i = 0; i < _particles.length; i++) {
            const p = _particles[i]
            if (p.role === "morph" && morphMode !== "orbit") continue
            if (!isFinite(p.x) || !isFinite(p.y)) continue
            const roleMul = p.role === "spine" ? (cardMul * (host.hudOpen ? 0.92 : 1.0))
                          : p.role === "ambient" ? (cardMul * (host.hudOpen ? 0.5 : 1.0) * (p.fade || 1))
                          : (p.role === "morph" ? (cardMul * haloSettle * hudDim * 0.38) : (cardMul * haloSettle * hudDim))
            let dx = 0, dy = 0
            if ((p.role === "spine" || p.role === "ambient") && isFinite(p.px) && isFinite(p.py)) {
                dx = p.x - p.px; dy = p.y - p.py
                const l2 = dx * dx + dy * dy
                if (l2 <= 0.36 || l2 > (p.role === "spine" ? 324 : 144)) { dx = 0; dy = 0 }
            }
            M.dot(sheet, p.x + p.rx, p.y + p.ry, p.size, _particleColor(p), p.alpha * roleMul, dx, dy)
        }
        back.end()
    }
    // the ring that leaves the picked card while the overview closes
    function ripple() {
        const tr = host.phase === "closing" && _closeRippleStart > 0 ? host.cardScreenRect(targetWsId) : null
        const rp = OE.clamp((Date.now() - _closeRippleStart) / 240, 0, 1)
        return tr && rp < 1 ? { rect: tr, pad: 4 + rp * 22, alpha: (1 - rp) * 0.85, line: 2 * (1 - rp * 0.5) } : null
    }

    onFocusWsIdChanged: Qt.callLater(() => { _syncHalo(false); if (morphMode === "plus" || morphMode === "orbit") _syncMorph(false) })
    onMorphModeChanged: Qt.callLater(() => _syncMorph(false))
    Connections {
        target: host
        function onOverviewInkModeChanged() {
            // _particles is rebuilt by its own binding on overviewInkMode; only re-target it here
            Qt.callLater(() => { root._syncHalo(false); root._syncMorph(false) })
        }
        function onPhaseChanged() {
            if (host.phase === "opening") { Qt.callLater(() => { root._syncHalo(true); root._syncMorph(true) }) }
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

    // on the canvas root, not this full-size overlay: a HoverHandler stacked above the chrome starves its hover on Qt 6.12
    HoverHandler {
        id: ptrHover; parent: root.parent; enabled: root.liveMotion; blocking: false
        property point at
        onPointChanged: {       // a still pointer: Qt repeats its point with every new frame
            const p = point.position
            if (!hovered || Math.abs(p.x - at.x) + Math.abs(p.y - at.y) < 0.5) return
            at = p; root.wake(600)
        }
        onHoveredChanged: root.wake(600)
    }
    Canvas {
        id: bgSampler; visible: false; width: 32; height: 18; renderTarget: Canvas.Image
        onAvailableChanged: if (available) root._syncBgSampler()
        onImageLoaded: if (root._pendingBgUrl && isImageLoaded(root._pendingBgUrl)) root._captureBgUrl(root._pendingBgUrl)
    }

    Timer {
        id: inkTick
        interval: 32; repeat: true; running: root.liveMotion && !root._resting
        onRunningChanged: if (running) root.wake(800)
        onTriggered: root._step(interval / 1000)
    }
    // music and nothing else: every second picture the music makes anyway (AudioService's levels come 30 times a second)
    Connections {
        target: AudioService
        enabled: inkTick.running && root._music && !root._busy
        function onSpectrumChanged() {
            const gap = Date.now() - root._stepped
            if (gap < 50) return
            inkTick.restart(); root._step(Math.min(100, gap) / 1000)
        }
    }
    property bool _busy: true
    property real _stepped: 0
    function _step(dt) {
        const now = Date.now()
        root._stepped = now
        const left = root.dragMoving || root._music || root.host.phase !== "canvas" ? 1 : (root._busyUntil + root.restMs - now) / 900
        root._pace += (Math.max(0, Math.min(1, left)) - root._pace) * 0.25
        root.inkTime += dt * root._pace
        if (left <= 0 && root._pace < 0.02) root._resting = true      // this one is still drawn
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
        // one pass over the cards and one over the spine nodes per tick (was a scan + mapToItem per workspace)
        const rects = root.host.cardScreenRects(), nodes = root.host.spineNodePositions()
        const haloRect = rects[root.focusWsId] || null
        let newId = -1
        const wl = root.host.wsList || []
        for (let i = 0; i < wl.length; i++) if (wl[i].isNew) newId = wl[i].id
        root._spineSpan = root.host.spineSpanScreenRect()
        root._tendrils = OE.spineTendrils(nodes, rects, root.focusWsId, root.host.activeId, root.inkTime)
        const peelCurves = []
        for (let i = 0; i < root._tendrils.length; i++) if (root._tendrils[i].focus) peelCurves.push(root._tendrils[i])
        root._tethers = root.dragMoving
            ? OE.dragTetherCurves({ x: root.host.drag.x0, y: root.host.drag.y0 }, { x: root.host.dragX, y: root.host.dragY },
                root.host.dropWs > 0 ? (rects[root.host.dropWs] || null) : null, root.inkTime) : []
        const plusRect = root.morphMode === "plus" ? (rects[newId] || null) : null
        const dropSlotRect = root.morphMode === "dropSlot" ? root.host.dropSlotScreenRect(root.host.dropWs) : null

        OE.stepParticles(root._particles, now, root.inkTime, {
            w: root.width, h: root.height, cx: root.width * 0.5, cy: root.height * 0.5,
            haloRect: haloRect, morphMode: root.morphMode, plusRect: plusRect, dropSlotRect: dropSlotRect,
            spineSpan: root._spineSpan, peelCurves: peelCurves, snapping: root.host.phase === "closing"
        }, { x: root._mx, y: root._my, vx: root._mvx, vy: root._mvy, active: root.mouseStrength > 0.05 }, root._audioEnergy(), Theme.reducedMotion)

        root._drawBack()
        if (root.hasFrontWork) root._drawFront()
        // idle: ~15 fps ambient drift, like the Silk backdrop's idle clock
        root._busy = root.dragMoving || root.host.phase !== "canvas" || now < root._busyUntil
        inkTick.interval = root._busy ? 32 : root._music ? 90 : 66      // 90: only when the music's levels stop coming
    }

    OverviewInkMarks {
        id: back
        anchors.fill: parent
        visible: root.liveMotion
        opacity: OE.clamp((root.host.prog - 0.15) / 0.65, 0, 1) * (1 - OE.clamp(root.host.closeP / 0.65, 0, 1))
    }
}
