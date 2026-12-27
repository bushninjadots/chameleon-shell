pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs.services
import qs.components
import "../../launcher/InkformEngine.js" as IE
import "../../../components/FileUrl.js" as FileUrl

// CanvasSearchInk — Compact Inkform living-ink C-ring orb, active-match icon morph,
// typed-letter stroke bursts, and result-row tendrils integrated inside CanvasSearchBar.
Item {
    id: root

    required property Item host
    property string query: ""
    property int editCursor: 0
    property var activeMatch: null
    property real orbCx: 34
    property real orbCy: 48
    property real orbR: 20
    property real wordX: 66
    property real wordY: 32
    property real wordH: 34
    property real wordFontSize: Math.round(Theme.sizeXl * 1.35)
    property real selectedRowY: -1
    property real rowStartX: 28
    // opt-in extras (the deck sets them; the overview leaves them off and looks exactly as before)
    property bool tendrilFade: false      // the tendril dims with its length
    property bool noMatch: false          // a search that matches nothing: one small ink splash when it turns true
    property var _splash: []
    // deck only: the tendril's tip glides to a newly selected row instead of snapping (same 120ms as the list's plate)
    property real _tipY: selectedRowY
    Behavior on _tipY {
        enabled: root.tendrilFade && !Theme.reducedMotion && root._tipY > 0 && root.selectedRowY > 0
        NumberAnimation { duration: Theme.animMs(140); easing.type: Easing.OutCubic }
    }

    property real _time: 0
    property string _prevQuery: ""
    property real _glyphStart: 0
    property real _mx: -999
    property real _my: -999
    property real _mvx: 0
    property real _mvy: 0
    property real _mouseStrength: 0
    property var _iconMask: []
    property string _iconAccent: _rgba(Theme.prismPrimary, 1)
    property string _pendingUrl: ""
    property var _iconCache: ({})
    property var _particles: IE.createParticles(520, 0x494E4B2)
    property var _airborne: _particles.filter(p => p.airborne)
    property var _forming: []
    property var _cursorRef: ({ i: 0 })

    readonly property real _tendrilAlpha: tendrilFade ? Math.max(0.3, Math.min(1, 1 - (_tipY - orbCy - 140) / 520)) : 1
    readonly property bool liveMotion: visible && host.inkActive && !Theme.reducedMotion
    // the frame clock runs only while something moves: typing strokes, a glyph morph, a burst, or the pointer over the ink
    property real _awakeUntil: 0
    property bool _awake: false
    function _wake(ms) { _awakeUntil = Math.max(_awakeUntil, Date.now() + ms); _awake = true }
    readonly property bool hasIcon: _iconMask && _iconMask.length > 0
    readonly property string _fallbackCss: _rgba(Theme.prismPrimary, 1)
    readonly property var _inkRgb: [Math.round(Theme.text.r * 255), Math.round(Theme.text.g * 255), Math.round(Theme.text.b * 255)]

    function _rgba(c, a) { return "rgba(" + Math.round(c.r * 255) + "," + Math.round(c.g * 255) + "," + Math.round(c.b * 255) + "," + a + ")" }
    function _matchSymbol(m) {
        if (!m) return "*"
        return (m.kind === "cmd" ? String(m.cmdId || "CMD").slice(0, 2).toUpperCase()
            : String(m.primary || m.badge || "*").trim().charAt(0).toUpperCase()) || "*"
    }
    function _matchKey(m) {
        if (!m) return ""
        if (m.icon) {
            const ic = String(m.icon)
            if (ic.indexOf("/") === 0 || ic.indexOf("file://") === 0) return "url:" + FileUrl.of(ic)
            const p = Quickshell.iconPath(ic, true); if (p) return "url:" + p
        }
        if (m.cls) { const p = Quickshell.iconPath(String(m.cls).toLowerCase(), true); if (p) return "url:" + p }
        return "sym:" + _matchSymbol(m)
    }

    function _sampleText(str) {
        const s = sampler.getContext("2d"); if (!s || sampler.width < 2 || sampler.height < 2 || !str) return []
        s.clearRect(0, 0, sampler.width, sampler.height)
        s.font = Math.round(root.wordFontSize) + "px sans-serif"
        s.fillStyle = _rgba(Theme.text, 1); s.textBaseline = "middle"
        s.fillText(str, 0, sampler.height / 2)
        const bytes = s.getImageData(0, 0, sampler.width, sampler.height).data
        const pts = [], topY = root.wordY - (sampler.height - root.wordH) * 0.5
        for (let y = 0; y < sampler.height; y += 2) for (let x = 0; x < sampler.width; x += 2)
            if (bytes[(y * sampler.width + x) * 4 + 3] > 95) pts.push([root.wordX + x, topY + y])
        return pts
    }
    function _sampleSym(sym) {
        if (!sampler.available) return { pts: [], accent: root._fallbackCss }
        const key = "sym:" + sym; if (_iconCache[key]) return _iconCache[key]
        const s = sampler.getContext("2d"); if (!s) return { pts: [], accent: root._fallbackCss }
        s.clearRect(0, 0, 56, 56); s.font = "bold " + (sym.length > 1 ? 22 : 36) + "px sans-serif"
        s.fillStyle = _rgba(Theme.text, 1); s.textAlign = "center"; s.textBaseline = "middle"; s.fillText(sym, 28, 28); s.textAlign = "left"
        return (_iconCache[key] = IE.extractIconMask(s.getImageData(0, 0, 56, 56).data, 56, 56, 1, root._fallbackCss, root._inkRgb))
    }
    function _captureUrl(url) {
        const s = sampler.getContext("2d"); if (!s) return
        s.clearRect(0, 0, 56, 56); s.drawImage(url, 0, 0, 56, 56)
        const res = IE.extractIconMask(s.getImageData(0, 0, 56, 56).data, 56, 56, 1, root._fallbackCss, root._inkRgb)
        _iconCache["url:" + url] = res; _pendingUrl = ""
        if (activeMatch && _matchKey(activeMatch) === "url:" + url) { _iconMask = res.pts; _iconAccent = res.accent; _remorph() }
    }
    function _resolveMatchIcon() {
        _pendingUrl = ""
        const m = root.activeMatch; if (!m || !sampler.available) { _iconMask = []; _iconAccent = root._fallbackCss; return }
        const key = _matchKey(m); if (_iconCache[key]) { _iconMask = _iconCache[key].pts; _iconAccent = _iconCache[key].accent; return }
        const fb = _sampleSym(_matchSymbol(m)); _iconMask = fb.pts; _iconAccent = fb.accent
        if (key.indexOf("url:") === 0) { const url = key.slice(4); _pendingUrl = url; if (sampler.isImageLoaded(url)) _captureUrl(url); else sampler.loadImage(url) }
    }
    function _remorph() {
        _glyphStart = Date.now()
        _wake(IE.GLYPH_MS + 40)
        const sz = root.orbR * 1.9
        IE.computeMorphTargets(root._particles, [], root._iconMask, { x: root.orbCx, y: root.orbCy, size: sz }, root.orbCx, root.orbCy, root.orbR, root._time)
        if (root.hasIcon) {
            for (let i = 0; i < root._particles.length; i++) {
                const p = root._particles[i]
                if (p.airborne || p.icon || p.o >= 0.72) continue
                const q = root._iconMask[Math.floor(p.s * root._iconMask.length)]
                p.icon = true; p.dx = root.orbCx + (q[0] - 0.5) * sz; p.dy = root.orbCy + (q[1] - 0.5) * sz; p.color = q[2] || ""
            }
        }
        fieldCanvas.requestPaint()
    }
    function _spawnDiff(prev, next) {
        if (!sampler.available || !root.liveMotion) return      // ink off / hidden / reduced motion: no pixel scan per keystroke
        const diff = IE.diffEdit(prev, next, root.editCursor), now = Date.now()
        const revert = diff.delta < 0 && diff.insertedEnd === diff.insertedStart
        if (diff.insertedEnd > diff.insertedStart && !revert) {
            const dots = _sampleText(next.slice(0, diff.insertedEnd)).filter(pt => pt[0] >= root.wordX)
            if (dots.length) _forming.push({ born: now, revert: false, dots: IE.buildFormationDots(dots.slice(0, 140), now, root._airborne, Math.max(200, width), Math.max(80, height), root.orbCx, root.orbCy, root.orbR, root._time, false, root._cursorRef) })
        } else if (revert) {
            const dots = _sampleText(prev)
            if (dots.length) _forming.push({ born: now, revert: true, dots: IE.buildFormationDots(dots.slice(0, 110), now, root._airborne, Math.max(200, width), Math.max(80, height), root.orbCx, root.orbCy, root.orbR, root._time, false, root._cursorRef) })
        }
    }

    // burst("dim") = a no-match splash of plain ink; burst("prism") = a brighter pulse (e.g. on run). No-op under reduced motion.
    function burst(kind) {
        if (!root.liveMotion) return
        const n = kind === "prism" ? 56 : 34, dots = []
        for (let i = 0; i < n; i++) dots.push({ a: (i / n) * Math.PI * 2 + (i % 3) * 0.11, v: 0.55 + ((i * 37) % 10) / 10 })
        _splash.push({ born: Date.now(), prism: kind === "prism", dots: dots })
        _wake(720)
        fieldCanvas.requestPaint()
    }
    onNoMatchChanged: if (noMatch) burst("dim")
    onQueryChanged: { _spawnDiff(_prevQuery, query); _prevQuery = query; _wake(IE.STROKE_TIME + 40); fieldCanvas.requestPaint() }
    onSelectedRowYChanged: fieldCanvas.requestPaint()
    on_TipYChanged: fieldCanvas.requestPaint()
    onActiveMatchChanged: { _resolveMatchIcon(); _remorph() }
    // cached glyph/icon masks carry the theme's ink and accent colours: drop them when the theme changes
    function _retheme() { _iconCache = ({}); _resolveMatchIcon(); _remorph() }
    Connections {
        target: Theme
        function onTextChanged() { Qt.callLater(root._retheme) }
        function onPrismPrimaryChanged() { Qt.callLater(root._retheme) }
    }
    onVisibleChanged: if (visible) { _resolveMatchIcon(); _remorph() } else { _forming = []; _splash = []; _mouseStrength = 0 }

    // on the host bar, not this overlay: a HoverHandler stacked above the bar's controls starves their hover on Qt 6.12
    HoverHandler {
        id: ptrHover; parent: root.parent; enabled: root.liveMotion; blocking: false
        property point at
        onPointChanged: {       // a still pointer: Qt repeats its point with every new frame
            const p = point.position
            if (!hovered || Math.abs(p.x - at.x) + Math.abs(p.y - at.y) < 0.5) return
            at = p; root._wake(600)
        }
        onHoveredChanged: root._wake(600)
    }

    FrameAnimation {
        running: root.liveMotion && root._awake
        onTriggered: {
            root._time += Math.min(0.05, frameTime)
            if (ptrHover.hovered) {
                const px = ptrHover.point.position.x, py = ptrHover.point.position.y
                root._mvx = root._mx > -500 ? (px - root._mx) * 0.6 : 0; root._mvy = root._my > -500 ? (py - root._my) * 0.6 : 0
                root._mx = px; root._my = py; root._mouseStrength = Math.min(1, root._mouseStrength + 0.16)
            } else { root._mvx *= 0.7; root._mvy *= 0.7; root._mouseStrength = Math.max(0, root._mouseStrength - 0.08) }
            fieldCanvas.requestPaint()
            // a still pointer lets the clock sleep; moving it (onPointChanged) wakes it again
            if (!ptrHover.hovered && root._mouseStrength > 0) root._wake(0)
            else if (Date.now() > root._awakeUntil && !root._forming.length && !root._splash.length) root._awake = false
        }
    }

    WallpaperTex { id: wallTex }

    ArrivalRing {
        id: ringShader
        noResults: root.noMatch; haloFloor: 0   // as InkOrb: no grey box behind so small a ring
        x: Math.round(root.orbCx - 48); y: Math.round(root.orbCy - 48); width: 96; height: 96
        scale: root.orbR / 36.0
        visible: root.host.inkActive && root.visible && root.width > 0 && root.height > 0
        readonly property vector2d res: Qt.vector2d(width, height)
        ringCenter: Qt.vector2d(48, 48)
        readonly property vector2d mouseVel: Qt.vector2d(root._mvx / Math.max(0.2, scale), root._mvy / Math.max(0.2, scale))
        ringRadius: 36.0
        sourceTime: root._time
        readonly property real ringAlpha: root.hasIcon ? 0.56 : 0.95
        readonly property real mouseStrength: root._mouseStrength
        readonly property vector2d mousePos: Qt.vector2d(48 + (root._mx - root.orbCx) / Math.max(0.2, scale), 48 + (root._my - root.orbCy) / Math.max(0.2, scale))
        readonly property color baseColor: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.0)
        readonly property color inkColor: Theme.text
        readonly property color primaryColor: Theme.prismPrimary
        readonly property color secondaryColor: Theme.prismSecondary
        readonly property color tertiaryColor: Theme.prismTertiary
        readonly property real hasBgTex: wallTex.ready ? 1.0 : 0.0
        readonly property var bgTex: wallTex
    }

    Canvas {
        id: sampler; visible: false; width: 420; height: 64; renderTarget: Canvas.Image
        onAvailableChanged: if (available && root.activeMatch) { root._resolveMatchIcon(); root._remorph() }
        onImageLoaded: if (root._pendingUrl && isImageLoaded(root._pendingUrl)) root._captureUrl(root._pendingUrl)
    }

    Canvas {
        id: fieldCanvas
        anchors.fill: parent; visible: root.host.inkActive; renderTarget: Canvas.FramebufferObject
        onPaint: {
            const c = getContext("2d"); if (!c || width < 4 || height < 4) return
            c.clearRect(0, 0, width, height)
            const now = Date.now(), t = root.liveMotion ? root._time : 0, rep = ptrHover.hovered && root.liveMotion
            if (root.hasIcon) {
                const grad = c.createRadialGradient(root.orbCx, root.orbCy, 2, root.orbCx, root.orbCy, root.orbR * 1.35)
                grad.addColorStop(0, root._rgba(Theme.prismPrimary, 0.22)); grad.addColorStop(1, root._rgba(Theme.prismPrimary, 0))
                c.fillStyle = grad; c.beginPath(); c.arc(root.orbCx, root.orbCy, root.orbR * 1.35, 0, Math.PI * 2); c.fill()
            }
            const tipY = root.tendrilFade ? root._tipY : root.selectedRowY
            if (root.selectedRowY > 0) {
                const cv = { sx: root.orbCx, sy: root.orbCy + root.orbR * 0.78, c1x: root.orbCx - 8, c1y: tipY - 10, c2x: root.rowStartX - 18, c2y: tipY, ex: root.rowStartX, ey: tipY }
                c.beginPath(); c.moveTo(cv.sx, cv.sy); c.bezierCurveTo(cv.c1x, cv.c1y, cv.c2x, cv.c2y, cv.ex, cv.ey)
                c.globalAlpha = root._tendrilAlpha
                c.lineWidth = 1.1; c.strokeStyle = root._iconAccent; c.stroke()
                const pt = IE.bezierPoint(cv, (t * 0.52) % 1); c.fillStyle = root._iconAccent; c.fillRect(pt[0] - 1.4, pt[1] - 1.4, 2.8, 2.8)
                c.globalAlpha = 1
            }
            const elapsed = Math.max(0, now - root._glyphStart)
            for (let i = 0; i < root._particles.length; i++) {
                const p = root._particles[i]
                if (p.airborne) {
                    if (!root.liveMotion || now < p.borrowedUntil) continue
                    const dp = IE.pullFromBackground(p, width, height, root.orbCx, root.orbCy, root.orbR, t); p.x = dp[0]; p.y = dp[1]
                    IE.stepRepulsion(p, root._mx, root._my, root._mvx, root._mvy, rep, 76, 14)
                    const px = p.x + p.rx, py = p.y + p.ry, col = p.o > 0.65 ? root._rgba(Theme.prismPrimary, 0.30 * dp[4]) : root._rgba(Theme.text, 0.24 * dp[4])
                    c.fillStyle = col; c.strokeStyle = col
                    if (Math.hypot(px - (dp[2] + p.rx), py - (dp[3] + p.ry)) <= 12) { c.lineWidth = 0.75; c.beginPath(); c.moveTo(dp[2] + p.rx, dp[3] + p.ry); c.lineTo(px, py); c.stroke() }
                    const sz = 0.75 + p.s * 0.85; c.fillRect(px, py, sz, sz); continue
                }
                if (!p.icon && p.o < 0.56) continue
                const u = Theme.reducedMotion ? 1 : Math.min(1, elapsed / IE.GLYPH_MS), ease = 1 - Math.pow(1 - u, 3)
                let tx, ty
                if (p.icon) { tx = p.dx; ty = p.dy; if (root.liveMotion) { tx += Math.cos(t * (0.7 + p.s * 0.45) + p.a * 6.28) * 0.45; ty += Math.sin(t * (0.6 + p.o * 0.45) + p.s * 6.28) * 0.45 } }
                else { const rh = IE.ringHome(p, root.orbCx, root.orbCy, root.orbR, t); tx = rh[0]; ty = rh[1] }
                const dist = Math.min(root.orbR * 1.4, Math.hypot(tx - p.ox, ty - p.oy)), bend = Math.sin(Math.PI * u) * (p.a - 0.5) * dist * 0.22
                p.x = p.ox + (tx - p.ox) * ease + bend; p.y = p.oy + (ty - p.oy) * ease - bend * 0.6
                IE.stepRepulsion(p, root._mx, root._my, root._mvx, root._mvy, rep, 76, 14)
                c.fillStyle = p.icon && p.color ? p.color : (p.o > 0.82 ? root._rgba(Theme.prismPrimary, 0.35 + 0.35 * p.o) : root._rgba(Theme.text, 0.22 + 0.36 * p.o))
                const ps = p.icon ? 1.55 : (0.75 + p.s * 0.90); c.fillRect(p.x + p.rx, p.y + p.ry, ps, ps)
            }
            root._splash = root._splash.filter(sp => now - sp.born < 700)
            for (let si = 0; si < root._splash.length; si++) {
                const sp = root._splash[si], u = (now - sp.born) / 700, e = 1 - Math.pow(1 - u, 3)
                c.fillStyle = root._rgba(sp.prism ? Theme.prismPrimary : Theme.text, (1 - u) * 0.9)
                c.strokeStyle = root._rgba(sp.prism ? Theme.prismPrimary : Theme.text, (1 - u) * 0.4); c.lineWidth = 1
                c.beginPath(); c.arc(root.orbCx, root.orbCy, root.orbR * (0.9 + 1.5 * e), 0, Math.PI * 2); c.stroke()
                for (let di = 0; di < sp.dots.length; di++) {
                    const d = sp.dots[di], r = root.orbR * 0.85 + d.v * e * root.orbR * 1.7
                    c.fillRect(root.orbCx + Math.cos(d.a) * r, root.orbCy + Math.sin(d.a) * r, 2.2, 2.2)
                }
            }
            root._forming = root._forming.filter(f => now - f.born < IE.STROKE_TIME)
            for (let fi = 0; fi < root._forming.length; fi++) {
                const f = root._forming[fi]
                for (let di = 0; di < f.dots.length; di++) {
                    const d = f.dots[di], u = Math.min(1, (now - f.born - d.delay) / d.duration); if (u < 0) continue
                    const v = u * u * (3 - 2 * u), dx = d.x - d.ox, dy = d.y - d.oy, ln = Math.hypot(dx, dy) || 1, curl = Math.sin(Math.PI * u) * d.bend
                    c.fillStyle = root._rgba(Theme.text, f.revert ? (0.72 * (1 - u)) : (0.28 + 0.68 * v))
                    c.fillRect(d.ox + dx * v - dy / ln * curl, d.oy + dy * v + dx / ln * curl, 1.35, 1.35)
                }
            }
        }
    }
}
