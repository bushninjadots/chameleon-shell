pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "../launcher/InkformEngine.js" as IE

// InkplateBgPull — samples the live desktop wallpaper and draws calm background pigment grains
// & inward streamlines into Inkplate's darkroom frame and C-ring aura.
Item {
    id: root

    property bool active: true
    property real ringCx: width * 0.42
    property real ringCy: height * 0.46
    property real ringR: 260
    property real time: 0

    property var _bgGrid: null
    property string _pendingBgUrl: ""
    readonly property bool liveMotion: visible && active && !Theme.reducedMotion
    readonly property var _particles: IE.createParticles(180, 0x494E504B)
    readonly property var _inkRgb: [Math.round(Theme.text.r * 255), Math.round(Theme.text.g * 255), Math.round(Theme.text.b * 255)]
    readonly property string _fallbackRgb: "rgb(" + Math.round(Theme.prismPrimary.r * 255) + "," + Math.round(Theme.prismPrimary.g * 255) + "," + Math.round(Theme.prismPrimary.b * 255) + ")"

    function _syncBg(useRaw) {
        const raw = IE.toFileUrl(WallpaperService.current)
        const thumb = !useRaw ? IE.toFileUrl(WallpaperService.thumbFor(WallpaperService.current)) : ""
        const url = thumb || raw
        if (!url || !sampler.available) return
        if (sampler.isImageError(url)) { if (!useRaw && raw && raw !== url) _syncBg(true); return }
        _pendingBgUrl = url
        if (sampler.isImageLoaded(url)) _captureBg(url); else sampler.loadImage(url)
    }
    function _captureBg(url) {
        if (!sampler.available || !sampler.isImageLoaded(url)) return
        const s = sampler.getContext("2d"); if (!s) return
        s.clearRect(0, 0, 32, 18); s.drawImage(url, 0, 0, 32, 18)
        root._bgGrid = s.getImageData(0, 0, 32, 18).data
    }

    onVisibleChanged: if (visible) _syncBg()
    Connections { target: WallpaperService; function onCurrentChanged() { root._syncBg() } }

    Canvas {
        id: sampler; visible: false; width: 32; height: 18; renderTarget: Canvas.Image
        onAvailableChanged: if (available) root._syncBg()
        onImageLoaded: {
            if (root._pendingBgUrl && isImageLoaded(root._pendingBgUrl)) root._captureBg(root._pendingBgUrl)
            else if (root._pendingBgUrl && isImageError(root._pendingBgUrl)) root._syncBg(true)
        }
    }

    Timer {
        interval: 33; repeat: true
        running: root.liveMotion && WallpaperService.shaderJob === null
        onTriggered: inkCanvas.requestPaint()
    }

    Canvas {
        id: inkCanvas
        anchors.fill: parent
        visible: root.liveMotion
        renderTarget: Canvas.FramebufferObject
        renderStrategy: Canvas.Cooperative
        onPaint: {
            const c = getContext("2d"); if (!c || width < 8 || height < 8) return
            c.clearRect(0, 0, width, height)
            const t = root.time
            for (let i = 0; i < root._particles.length; i++) {
                const p = root._particles[i]
                const dp = IE.pullFromBackground(p, width, height, root.ringCx, root.ringCy, root.ringR, t)
                const col = IE.sampleBgGridColor(root._bgGrid, 32, 18, dp[0], dp[1], width, height, root._fallbackRgb, root._inkRgb)
                c.globalAlpha = dp[4] * (0.32 + 0.36 * p.o); c.fillStyle = col; c.strokeStyle = col
                const dist = Math.hypot(dp[0] - dp[2], dp[1] - dp[3])
                if (dist > 0.6 && dist <= 14) { c.lineWidth = 0.9; c.beginPath(); c.moveTo(dp[2], dp[3]); c.lineTo(dp[0], dp[1]); c.stroke() }
                const sz = 0.9 + p.s * 1.05; c.fillRect(dp[0], dp[1], sz, sz)
            }
            c.globalAlpha = 1
        }
    }
}
