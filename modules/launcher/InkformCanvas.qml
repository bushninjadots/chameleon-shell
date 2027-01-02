pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs.services
import qs.components
import "./InkformEngine.js" as IE
import "../../components/FileUrl.js" as FileUrl
import "./InkformField.js" as IF
import "./InkformGpu.js" as IG
import "./InkformIcon.js" as II

// InkformCanvas — the Inkform launcher's field: the Matugen-tinted Arrival C-ring shader under InkformGpuField, which
// draws the arcs, tendrils, dust and morphing grains (full-colour app icons, typed words) on the GPU at the panel's
// refresh with a pointer push and a slower wake; only the typed-letter bursts (and Backspace dispersion) are a Canvas,
// painted while one is in flight. This item owns the state: sampling words / icons / wallpaper, morph targets, the pointer.
Item {
    id: root
    property bool advancing: true
    property color ink: Theme.text
    property bool clear: false   // nothing but ink: no haze behind the ring, which is cut off as a grey box on a wallpaper or a plain panel
    required property var ground // InkformGround: what the ink is drawn from
    property bool gathering: false   // the grains are on their way in from the whole screen
    property bool _scatter: false; property double _gatherEnd: 0
    // the screen's own colours, the theme's where it has none
    function hue(i) { const c = root.ground.colours; return c.length ? Qt.rgba(c[i % c.length].r, c[i % c.length].g, c[i % c.length].b, 1) : [Theme.prismPrimary, Theme.prismSecondary, Theme.prismTertiary][i] }
    signal motionRequested()
    property string query: ""
    property int editCursor: 0
    property var activeItem: null
    property bool clipMode: false
    property real ringCx: 220; property real ringCy: 240
    property real ringR: 155
    property real wordX: 120
    property real wordReach: 0   // half the width of the word and its icon, measured from the ring centre
    property real wordY: 210
    property real wordH: 48
    property real scrollOffset: 0
    property string wordFontFamily: Theme.fontDisplay
    property int wordFontSize: Theme.sizeXl * 2
    property real iconX: 340; property real iconY: 234
    property real iconSize: 74
    property var rowYs: []
    property real rowStartX: 520
    property int selectedRowIndex: 0

    property real _time: 0
    property bool formed: false
    property real _glyphStart: 0
    property real _focusY: 0
    property string _prevQuery: ""
    property real _now: 0                   // Date.now() at the last frame
    property real _mx: -999; property real _my: -999
    property real _mvx: 0                   // pointer velocity, px per 1/60 s
    property real _mvy: 0
    property real _mouseStrength: 0
    property real _wx: -999                 // the wake: a slower follower of the pointer
    property real _wy: -999
    property real _wakeStrength: 0
    property bool _ptrIn: false             // the pointer was over the field last frame (re-entry must not read as a fling)
    property var _wordPoints: []
    property var _iconMask: []
    property string _iconAccent: "rgb(" + Math.round(Theme.prismPrimary.r * 255) + "," + Math.round(Theme.prismPrimary.g * 255) + "," + Math.round(Theme.prismPrimary.b * 255) + ")"
    property string _pendingUrl: ""; property string _pendingBgUrl: ""
    property var _bgGrid: null
    property var _iconCache: ({})
    property var _particles: IG.quantize(IE.createParticles(1450, 0x494E4B))
    property var _airborne: _particles.filter(p => p.airborne)
    property var _forming: []
    property var _cursorRef: ({ i: 0 })
    property bool _alive: true
    Component.onDestruction: _alive = false
    readonly property bool lowPower: BatteryWatch.discharging || InkLevel.light
    // alpha ramps (index = alpha × 100) and per-cell wallpaper colours: built when the theme/wallpaper changes, not per dot per frame
    readonly property var _textRamp: _ramp(root.ink)
    readonly property var _bgCols: IE.bgGridColors(root.ground.px || root._bgGrid, 32, 18, root._inkRgb)

    // a hidden PanelWindow keeps its items visible: gate on the window too, or the field runs all session
    readonly property bool shown: root.visible && !!Window.window && Window.window.visible
    readonly property bool liveMotion: root.shown && !InkLevel.plain
    readonly property var _inkRgb: [Math.round(root.ink.r * 255), Math.round(root.ink.g * 255), Math.round(root.ink.b * 255)]
    readonly property string _fallbackRgb: "rgb(" + Math.round(Theme.prismPrimary.r * 255) + "," + Math.round(Theme.prismPrimary.g * 255) + "," + Math.round(Theme.prismPrimary.b * 255) + ")"

    function _ramp(c) { const pre = _rgba(c, ""), out = []; for (let i = 0; i <= 100; i++) out.push(pre.slice(0, -1) + (i / 100) + ")"); return out }
    function _rgba(c, a) { return "rgba(" + Math.round(c.r * 255) + "," + Math.round(c.g * 255) + "," + Math.round(c.b * 255) + "," + a + ")" }
    function _symbolKey(item) { return "sym:" + IE.symbolForItem(item, root.clipMode) }
    function _iconKey(item) {
        if (!item) return ""
        if (!root.clipMode && item.icon) {
            const ic = String(item.icon)
            if (ic.indexOf("/") === 0 || ic.indexOf("file://") === 0) return "url:" + FileUrl.of(ic)
            const p = Quickshell.iconPath(ic, true); if (p) return "url:" + p
        }
        return _symbolKey(item)
    }
    function _sampleTextPoints(str, xOffset) {
        if (!sampler.available || sampler.width < 2 || sampler.height < 2 || !str) return []
        const s = sampler.getContext("2d"); if (!s) return []
        s.clearRect(0, 0, sampler.width, sampler.height)
        s.font = "500 " + Math.round(root.wordFontSize) + "px " + (root.wordFontFamily || "sans-serif"); s.fillStyle = root._rgba(root.ink, 1); s.textBaseline = "middle"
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
        s.fillStyle = root._rgba(root.ink, 1); s.textAlign = "center"; s.textBaseline = "middle"; s.fillText(sym, 28, 28); s.textAlign = "left"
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
        const res = IE.extractIconMask(II.stripPlate(s.getImageData(0, 0, 56, 56).data, 56, 56, 1), 56, 56, 1, root._fallbackRgb, root._inkRgb)
        _iconCache["url:" + url] = res
        if (url === _pendingUrl && res.pts.length > 0) { _iconMask = res.pts; _iconAccent = res.accent; _soon(false) }
    }

    // the next morph starts where every grain is drawn now (the shader's formula, InkformGpu.posAt); its targets cover
    // the word / icon evenly (IE.computeMorphTargets: stratified points, seeded sub-pixel jitter)
    function _remorph() {
        if (!root._alive || !gpu) return
        if (root.liveMotion) root.motionRequested()
        const now = root._now || Date.now(), st = { formed: gpu.formed > 0.5, hasIcon: gpu.hasIcon > 0.5, start: gpu.glyphStart, slow: root.gathering }
        if (root._scatter) IG.scatter(root._particles, root.width, root.height)
        else IG.settle(root._particles, st, now, root._time, root.ringCx, root.ringCy, root.ringR)
        root._scatter = false; root.gathering = now < root._gatherEnd && root.query === ""
        _glyphStart = now
        const center = { x: root.iconX, y: root.iconY, size: root.iconSize }
        root.formed = IE.computeMorphTargets(root._particles, root._wordPoints, root._iconMask, center, root.ringCx, root.ringCy, root.ringR, root._time)
        gpu.commit(root._particles, root.formed, root._iconMask.length > 0, Date.now())
    }

    // Opening and every typed letter move the word, the icon and the selection one after the other: one morph answers them
    // all, before the next frame (all: the query's points are read again too), and none while the launcher is still unseen
    property bool _readAll: false; property bool held: false; onHeldChanged: if (!held) _soon(true)
    function _soon(all) { if (all) root._readAll = true; Qt.callLater(root._settle) }
    function _settle() { if (root._alive && !root.held && (!root._readAll || !syncAll())) _remorph() }

    // as the launcher opens: the grains start all over the screen, in its colours, and gather into the ring
    function gather() {
        if (!root.liveMotion || InkLevel.light || root.query !== "") return
        root._scatter = true; root._gatherEnd = Date.now() + 1100
        _soon(false)
    }

    function syncAll() {   // false: not yet
        root._readAll = false
        if (!root._alive || !sampler || !sampler.available || root.width < 10) return false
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
        return true
    }

    onQueryChanged: _soon(true)
    onWordXChanged: if (query.length > 0) _soon(true); onIconXChanged: _soon(false)
    onActiveItemChanged: { _resolveActiveMask(); _soon(false) }
    onClipModeChanged: _soon(true); onWidthChanged: _soon(true); onHeightChanged: _soon(true)
    onShownChanged: if (shown) { _resolveActiveMask(); _syncBgSampler(); _soon(false) } else { _forming = []; _mouseStrength = 0; _wakeStrength = 0; _ptrIn = false }
    Connections { target: WallpaperService; function onCurrentChanged() { root._syncBgSampler() } }

    HoverHandler { id: ptrHover; enabled: root.liveMotion; blocking: false }

    // every frame: the field is uniforms on the GPU; the pointer, its wake and the focus row move here, scaled by dt
    FrameAnimation {
        running: root.liveMotion && root.advancing
        onTriggered: {
            const dt = Math.min(0.05, frameTime), k = dt * 60
            root._time += dt
            root._now = Date.now()
            // pointer: exponential approach everywhere (frame-rate independent, no linear-ramp kinks). Velocity is
            // low-passed over ~3 frames so 125 Hz mouse events on a 60/144 Hz panel don't alternate 0 / 2x shoves (jitter)
            if (ptrHover.hovered) {
                const px = ptrHover.point.position.x, py = ptrHover.point.position.y
                if (!root._ptrIn) {   // (re-)entry: start at the pointer, no velocity spike from where it left
                    root._mx = px; root._my = py; root._mvx = 0; root._mvy = 0
                    if (root._wakeStrength < 0.05) { root._wx = px; root._wy = py }
                }
                const vx = (px - root._mx) * 0.65 / Math.max(0.25, k), vy = (py - root._my) * 0.65 / Math.max(0.25, k)
                const sm = 1 - Math.pow(0.72, k)
                root._mvx += (vx - root._mvx) * sm; root._mvy += (vy - root._mvy) * sm
                root._mx = px; root._my = py
                root._mouseStrength += (1 - root._mouseStrength) * (1 - Math.pow(0.8, k))
            } else {
                const dk = Math.pow(0.78, k)
                root._mvx *= dk; root._mvy *= dk
                root._mouseStrength = root._mouseStrength < 0.004 ? 0 : root._mouseStrength * Math.pow(0.87, k)
            }
            root._ptrIn = ptrHover.hovered
            // the wake trails ~110 ms behind and fades ~160 ms after the push: a parting that closes, never a lag
            if (root._wx < -500) { root._wx = root._mx; root._wy = root._my }
            else { const wk = 1 - Math.pow(0.86, k); root._wx += (root._mx - root._wx) * wk; root._wy += (root._my - root._wy) * wk }
            root._wakeStrength += (root._mouseStrength - root._wakeStrength) * (1 - Math.pow(0.9, k))
            if (root._wakeStrength < 0.004 && root._mouseStrength === 0) root._wakeStrength = 0
            const targetY = (root.rowYs && root.rowYs.length > root.selectedRowIndex) ? root.rowYs[root.selectedRowIndex] : root.ringCy
            root._focusY = root._focusY <= 0 ? targetY : root._focusY + (targetY - root._focusY) * (1 - Math.pow(0.76, k))
            if (root._forming.length || burstCanvas.dirty) burstCanvas.requestPaint()
        }
    }

    Loader {
        active: root.shown && (root.GraphicsInfo.api === GraphicsInfo.Software || ringShader.status === ShaderEffect.Error)
        x: root.ringCx - root.ringR; y: root.ringCy - root.ringR
        sourceComponent: InkformEmptyRing { radius: root.ringR; fallbackOnly: true }
    }

    ArrivalRing {
        id: ringShader
        wheelPreview: true
        onPreviewChanged: root.motionRequested()
        noResults: root.query.trim().length > 0 && !root.activeItem
        coveredCenter: true   // the ink keeps to the rim, so the word sits in a clear middle
        // a query wider than that middle would cross the rim: the ink steps back behind it
        property real ringAlpha: !root.formed ? 1.0 : root.wordReach > root.ringR * 0.8 ? 0.16 : root.ground.real ? 0.84 : 0.56
        anchors.fill: parent
        visible: root.visible && width > 0 && height > 0
        readonly property vector2d res: Qt.vector2d(Math.max(1, width), Math.max(1, height))
        ringCenter: Qt.vector2d(root.ringCx, root.ringCy)
        readonly property vector2d mouseVel: Qt.vector2d(root._mvx, root._mvy)
        ringRadius: root.ringR
        sourceTime: root._time
        readonly property real mouseStrength: root._mouseStrength
        readonly property vector2d mousePos: Qt.vector2d(root._mx, root._my)
        haloFloor: root.clear ? 0 : 0.16
        readonly property vector4d baseColor: Qt.vector4d(Theme.base.r, Theme.base.g, Theme.base.b, root.clear ? 0 : Math.max(0.22, Math.min(0.46, Theme.glassFloor * 0.55)))   // not a color: see SilkField.qml
        readonly property color inkColor: root.ink
        readonly property color primaryColor: root.hue(0)
        readonly property color secondaryColor: root.hue(1)
        readonly property color tertiaryColor: root.hue(2)
        readonly property real hasBgTex: root.ground.ready ? 1.0 : 0.0
        readonly property var bgTex: root.ground.fieldTexture
        soak: root.ground.real ? 1 : 0
        Behavior on ringAlpha { NumberAnimation { duration: Theme.animSlow; easing.type: Easing.OutCubic } }
    }

    Canvas {
        id: sampler
        visible: false; width: 480; height: 96; renderTarget: Canvas.Image
        onAvailableChanged: if (available) Qt.callLater(() => { if (!root._alive) return; root._syncBgSampler(); root._resolveActiveMask(); root._soon(true) })
        onImageLoaded: {
            if (root._pendingUrl && isImageLoaded(root._pendingUrl)) root._captureLoadedUrl(root._pendingUrl)
            if (root._pendingBgUrl && isImageLoaded(root._pendingBgUrl)) root._captureBgUrl(root._pendingBgUrl)
            else if (root._pendingBgUrl && isImageError(root._pendingBgUrl)) root._syncBgSampler(true)
        }
    }

    InkformGpuField {
        id: gpu
        anchors.fill: parent
        host: root
        ground: root.ground
        visible: root.visible && width > 0 && height > 0
    }

    // the typed-letter bursts: painted only while one is in flight, then cleared once
    Canvas {
        id: burstCanvas
        property bool dirty: false
        anchors.fill: parent
        renderTarget: Canvas.FramebufferObject
        renderStrategy: Canvas.Cooperative
        onPaint: {
            const c = getContext("2d")
            if (!c || width < 4 || height < 4) return
            c.clearRect(0, 0, width, height)
            dirty = root._forming.length > 0
            if (!dirty) return
            const keep = IF.paintBursts(c, { now: Date.now(), W: width, H: height, textR: root._textRamp, bgCols: root._bgCols, fallback: root._fallbackRgb, forming: root._forming })
            if (keep.length !== root._forming.length) root._forming = keep
        }
    }
}
