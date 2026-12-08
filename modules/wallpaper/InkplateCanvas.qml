pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "./InkplateEngine.js" as IE

// InkplateCanvas — native crisp Wallpaper preview paired with Fill/Fit-aligned edge-directed
// ink stipple grains, cursor spring repulsion, 3-8px contour wave at rest, and perimeter apply ripple.
Item {
    id: root
    clip: true

    property string sourceUrl: ""
    property string sampleUrl: ""
    property string fitMode: "Fill"
    property string speedMode: "Normal"
    property int direction: 0
    property bool active: true
    property var sampledPalette: []
    readonly property string dimensionsText: photo.implicitWidth > 0 && photo.implicitHeight > 0
        ? (photo.implicitWidth + " × " + photo.implicitHeight) : "—"

    property var _model: null
    property real _startMs: 0
    property bool _settled: false
    property real _photoReveal: 1.0
    property real _printScale: 1.0
    property string _targetSample: ""
    property bool _pendingRestart: false
    property bool _photoFallback: false
    property bool _sampleFallback: false
    property real _applyRipple: 0
    property real _mx: -999
    property real _my: -999
    property real _mvx: 0
    property real _mvy: 0
    property real _mouseStrength: 0
    readonly property bool liveMotion: root.active && root.visible && !Theme.reducedMotion
    readonly property string _boneCss: "rgb(" + Math.round(Theme.text.r * 255) + "," + Math.round(Theme.text.g * 255) + "," + Math.round(Theme.text.b * 255) + ")"

    function replay() {
        if (!root.sourceUrl || Theme.reducedMotion) return
        _triggerSettleScale()
        _beginPrint(true)
    }

    function triggerApplyRipple() {
        if (Theme.reducedMotion) return
        rippleAnim.restart()
    }

    function _triggerSettleScale() {
        if (Theme.reducedMotion) { _printScale = 1.0; return }
        _printScale = 1.028
        _printScale = 1.0
    }

    function _effectiveSample() { return (!root._sampleFallback && root.sampleUrl) ? root.sampleUrl : root.sourceUrl }

    function _finishImmediate() {
        revealFailsafe.stop()
        root._settled = true
        root._photoReveal = 1.0
        inkField.requestPaint()
    }

    function _beginPrint(restart) {
        const tgt = _effectiveSample()
        if (!tgt || Theme.reducedMotion) { _finishImmediate(); return }
        root._targetSample = tgt
        root._pendingRestart = restart
        if (!sampler.available) return
        if (sampler.isImageError(tgt)) {
            if (!root._sampleFallback && root.sourceUrl && tgt !== root.sourceUrl) {
                root._sampleFallback = true
                _beginPrint(restart)
            } else {
                _finishImmediate()
            }
            return
        }
        if (sampler.isImageLoaded(tgt)) _buildGrains(restart, tgt)
        else sampler.loadImage(tgt)
    }

    function _buildGrains(restart, url) {
        const s = sampler.getContext("2d")
        if (!s || !url || !sampler.isImageLoaded(url)) return
        revealFailsafe.stop()
        const sw = sampler.width, sh = sampler.height
        s.clearRect(0, 0, sw, sh)
        s.drawImage(url, 0, 0, sw, sh)
        const bytes = s.getImageData(0, 0, sw, sh).data
        const prev = (!restart && root._model) ? root._model.grains : null
        const out = IE.extractEdgeAndGrains(bytes, sw, sh, prev, root.direction, restart, 950, Date.now() & 0xfffffff)
        root._model = out
        root.sampledPalette = out.palette || []
        root._startMs = Date.now()
        root._settled = false
        root._photoReveal = 0.16
        root._pendingRestart = false
        inkField.requestPaint()
    }

    onSourceUrlChanged: {
        root._photoFallback = false
        root._sampleFallback = false
        if (!root.sourceUrl) { _finishImmediate(); return }
        root._settled = Theme.reducedMotion
        root._photoReveal = Theme.reducedMotion ? 1.0 : 0.18
        _triggerSettleScale()
        if (root.liveMotion) { sampleDebounce.restart(); revealFailsafe.restart() }
        else _finishImmediate()
    }
    onFitModeChanged: if (root.sourceUrl && root.liveMotion) sampleDebounce.restart()
    onVisibleChanged: if (visible && root.sourceUrl) sampleDebounce.restart()

    Behavior on _printScale { NumberAnimation { duration: Theme.animMs(300); easing.type: Easing.OutCubic } }

    Timer { id: sampleDebounce; interval: 90; onTriggered: root._beginPrint(false) }
    Timer { id: revealFailsafe; interval: 900; onTriggered: if (!root._settled && root._photoReveal < 0.99) root._finishImmediate() }

    Image {
        id: photo
        anchors.fill: parent
        source: (root._photoFallback && root.sampleUrl) ? root.sampleUrl : root.sourceUrl
        fillMode: root.fitMode === "Fit" ? Image.PreserveAspectFit : Image.PreserveAspectCrop
        sourceSize: Qt.size(Math.max(1280, Math.min(2560, Math.round(root.width * 2))), Math.max(720, Math.min(1440, Math.round(root.height * 2))))
        smooth: true
        asynchronous: true
        cache: false
        scale: Theme.reducedMotion ? 1.0 : root._printScale
        opacity: Theme.reducedMotion ? 1.0 : root._photoReveal
        Behavior on opacity { NumberAnimation { duration: Theme.animMs(180); easing.type: Easing.OutCubic } }
        onStatusChanged: if (status === Image.Error && !root._photoFallback && root.sampleUrl && root.sampleUrl !== root.sourceUrl) root._photoFallback = true
    }

    Canvas {
        id: sampler
        visible: false; width: 160; height: 90; renderTarget: Canvas.Image
        onAvailableChanged: if (available && root.liveMotion) sampleDebounce.restart()
        onImageLoaded: {
            const tgt = root._targetSample || root._effectiveSample()
            if (!tgt) return
            if (isImageLoaded(tgt) && !Theme.reducedMotion) root._buildGrains(root._pendingRestart, tgt)
            else if (isImageError(tgt)) {
                if (!root._sampleFallback && root.sourceUrl && tgt !== root.sourceUrl) { root._sampleFallback = true; root._beginPrint(root._pendingRestart) }
                else root._finishImmediate()
            }
        }
    }

    HoverHandler { id: ptrHover; enabled: root.liveMotion; blocking: false }
    NumberAnimation { id: rippleAnim; target: root; property: "_applyRipple"; from: 0.01; to: 1.0; duration: Theme.animMs(420); easing.type: Easing.OutCubic; onFinished: root._applyRipple = 0 }

    FrameAnimation {
        running: root.liveMotion && ((root._model !== null && !root._settled) || ptrHover.hovered || root._mouseStrength > 0.01 || root._applyRipple > 0)
        onTriggered: {
            if (ptrHover.hovered) {
                const px = ptrHover.point.position.x, py = ptrHover.point.position.y
                root._mvx = root._mx > -500 ? (px - root._mx) * 0.65 : 0; root._mvy = root._my > -500 ? (py - root._my) * 0.65 : 0
                root._mx = px; root._my = py; root._mouseStrength = Math.min(1, root._mouseStrength + 0.16)
            } else {
                root._mvx *= 0.7; root._mvy *= 0.7; root._mouseStrength = Math.max(0, root._mouseStrength - 0.08)
            }
            inkField.requestPaint()
        }
    }

    Canvas {
        id: inkField
        anchors.fill: parent
        renderTarget: Canvas.FramebufferObject
        renderStrategy: Canvas.Cooperative
        function _drawRipple(c) {
            if (root._applyRipple <= 0 || root._applyRipple >= 1) return
            const u = root._applyRipple
            c.strokeStyle = "rgba(" + Math.round(Theme.signal.r * 255) + "," + Math.round(Theme.signal.g * 255) + "," + Math.round(Theme.signal.b * 255) + "," + ((1 - u) * 0.92).toFixed(2) + ")"
            c.lineWidth = 2.0
            const inset = 2 + u * 8
            c.strokeRect(inset, inset, Math.max(2, width - inset * 2), Math.max(2, height - inset * 2))
        }
        onPaint: {
            const c = getContext("2d")
            if (!c || width < 4 || height < 4) return
            c.clearRect(0, 0, width, height)
            if (Theme.reducedMotion) { _drawRipple(c); return }
            const m = root._model
            if (!m || !m.grains || !m.grains.length) { _drawRipple(c); return }

            const pW = photo.paintedWidth > 0 ? photo.paintedWidth : width
            const pH = photo.paintedHeight > 0 ? photo.paintedHeight : height
            const pX = (width - pW) * 0.5, pY = (height - pH) * 0.5
            const sx = pW / Math.max(1, m.w), sy = pH / Math.max(1, m.h)
            const now = Date.now(), dur = Math.max(120, Theme.animMs(IE.SPEED_MS[root.speedMode] || IE.SPEED_MS.Normal))
            const repOn = ptrHover.hovered && root.liveMotion

            if (!root._settled) {
                const t = Math.max(0, (now - root._startMs) / dur)
                const st = IE.stepFormation(m.grains, t)
                root._photoReveal = Math.min(1.0, Math.max(0.18, (st.progress - 0.04) / 0.65))
                for (let i = 0; i < m.grains.length; i++) {
                    const g = m.grains[i]
                    if (g.done && root._photoReveal > 0.85) continue
                    const gx = pX + g.cx * sx, gy = pY + g.cy * sy
                    if (gx < -4 || gx > width + 4 || gy < -4 || gy > height + 4) continue
                    const u = Math.max(0, Math.min(1, (t - g.delay) / 0.58)), ease = u * u * (3 - 2 * u)
                    IE.stepRepulsion(g, gx, gy, root._mx, root._my, root._mvx, root._mvy, repOn, 96, 18)
                    const sz = g.isEdge ? (1.8 + 1.4 * ease) : (1.5 + 2.2 * ease)
                    c.fillStyle = (g.isEdge && u < 0.28) || (!g.isEdge && u < 0.12) ? root._boneCss : g.color
                    c.fillRect(gx + g.rx, gy + g.ry, sz, sz)
                }
                if (st.allDone && t >= 1) { root._settled = true; root._photoReveal = 1.0 }
            } else if (ptrHover.hovered || root._mouseStrength > 0.01) {
                const waveDur = IE.WAVE_MS[root.speedMode] || IE.WAVE_MS.Normal
                const clock = (now - root._startMs - dur) / waveDur, cg = m.contourGrains || []
                for (let i = 0; i < cg.length; i++) {
                    const g = cg[i], wv = IE.sampleWaveOffset(g, clock, m.w, m.h)
                    const gx = pX + g.x * sx + wv.dx, gy = pY + g.y * sy + wv.dy
                    if (gx < -6 || gx > width + 6 || gy < -6 || gy > height + 6) continue
                    IE.stepRepulsion(g, gx, gy, root._mx, root._my, root._mvx, root._mvy, repOn, 96, 18)
                    if (!wv.active && Math.abs(g.rx) < 0.2 && Math.abs(g.ry) < 0.2) continue
                    const px = gx + g.rx, py = gy + g.ry, sz = 1.8 + wv.lift * 1.4
                    c.fillStyle = g.color; c.fillRect(px, py, sz, sz)
                    c.fillStyle = "rgba(" + Math.round(Theme.text.r * 255) + "," + Math.round(Theme.text.g * 255) + "," + Math.round(Theme.text.b * 255) + "," + (0.28 + wv.lift * 0.55).toFixed(2) + ")"
                    c.fillRect(px, py, sz * 0.55, sz * 0.45)
                }
            }
            _drawRipple(c)
        }
    }
}
