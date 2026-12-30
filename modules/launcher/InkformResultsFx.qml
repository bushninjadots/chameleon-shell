pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components

// InkformResultsFx — Reactive Inkform results housing: glass backdrop, PrismRim chrome border with pointer
// light tracking & glint sweep, gliding active-row tendril landing glow, and FBO living-ink perimeter shimmer.
Item {
    id: root

    property real activeRowY: 48
    property bool activeRowVisible: false
    property color accentColor: Theme.prismPrimary
    property string pulseKey: ""

    property bool advancing: true
    property real _time: 0
    property real _rippleStart: 0
    property real _paintAcc: 0
    readonly property bool liveMotion: visible && !!Window.window && Window.window.visible && !Theme.reducedMotion
    readonly property var _grains: {
        const out = []
        for (let i = 0; i < 68; i++) out.push({ u: (i * 0.6180339887) % 1, s: ((i * 37) % 100) / 100, j: (((i * 19) % 21) - 10) / 10 })
        return out
    }

    function _rgba(c, a) { return "rgba(" + Math.round(c.r * 255) + "," + Math.round(c.g * 255) + "," + Math.round(c.b * 255) + "," + a + ")" }
    function _perimPt(u, pad) {
        const w = Math.max(20, root.width + pad * 2), h = Math.max(20, root.height + pad * 2)
        let d = (u % 1) * 2 * (w + h)
        if (d < w) return [d - pad, -pad]
        d -= w
        if (d < h) return [w - pad, d - pad]
        d -= h
        if (d < w) return [w - d - pad, h - pad]
        d -= w
        return [-pad, h - d - pad]
    }

    onPulseKeyChanged: if (liveMotion) { _rippleStart = Date.now(); rim.triggerPress() }

    SoftShadow { spec: Shadows.panels.launcher; of: Qt.rect(0, 0, root.width, root.height); radius: Theme.corner(10) }
    Rectangle {
        anchors.fill: parent; radius: Theme.corner(10)
        color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, Hypr.blurEnabled ? Math.max(0.42, Math.min(0.68, Theme.glassFloor * 0.78)) : 0.9)
        border.width: ShellState.lineless ? 0 : 1; border.color: Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.16)
    }

    // Gliding left-edge radial landing glow where C-ring tendrils touch the selected result row
    Item {
        x: 1; width: Math.min(180, root.width * 0.45); height: 54
        y: Math.max(8, Math.min(root.height - 62, root.activeRowY - 27))
        visible: root.activeRowVisible
        Behavior on y { enabled: !Theme.reducedMotion; NumberAnimation { duration: Theme.animMs(140); easing.type: Easing.OutCubic } }

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            x: 0; width: 3; height: 28; radius: 1.5
            color: root.accentColor; opacity: 0.85
        }
        Rectangle {
            anchors.fill: parent; radius: Theme.corner(8); opacity: 0.18
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: root.accentColor }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }
    }

    PrismRim {
        id: rim
        anchors.fill: parent
        active: root.liveMotion
        trackPointer: root.liveMotion
        intensity: 0.72
        baseLevel: 0.22
        echo: 0.35
        colorA: root.accentColor
        colorB: Theme.prismTertiary
        colorC: Theme.prismSecondary
        path: {
            const w = Math.max(24, Math.round(root.width)), h = Math.max(24, Math.round(root.height)), r = 10
            return "M " + r + ",0 L " + (w - r) + ",0 A " + r + "," + r + " 0 0 1 " + w + "," + r
                 + " L " + w + "," + (h - r) + " A " + r + "," + r + " 0 0 1 " + (w - r) + "," + h
                 + " L " + r + "," + h + " A " + r + "," + r + " 0 0 1 0," + (h - r)
                 + " L 0," + r + " A " + r + "," + r + " 0 0 1 " + r + ",0 Z"
        }
    }

    FrameAnimation {
        running: root.liveMotion && root.advancing
        onTriggered: {   // JS-drawn shimmer: at most ~60 paints/s whatever the panel refresh
            const dt = Math.min(0.05, frameTime)
            root._time += dt; root._paintAcc += dt
            if (root._paintAcc < 1 / 62) return
            root._paintAcc = Math.max(0, Math.min(root._paintAcc - 1 / 60, 1 / 60))
            shimmer.requestPaint()
        }
    }

    Canvas {
        id: shimmer
        anchors { fill: parent; margins: -8 }
        visible: root.liveMotion
        renderTarget: Canvas.FramebufferObject
        onPaint: {
            const c = getContext("2d"); if (!c || width < 10 || height < 10) return
            c.clearRect(0, 0, width, height)
            const t = root._time, now = Date.now(), ox = 8, oy = 8
            const accent = root._rgba(root.accentColor, 1), second = root._rgba(Theme.prismSecondary, 1), ink = root._rgba(Theme.text, 1)
            for (let i = 0; i < root._grains.length; i++) {
                const g = root._grains[i], u = (g.u + t * (0.008 + g.s * 0.006)) % 1
                const pt = root._perimPt(u, 2 + Math.sin(t * 1.4 + i) * 1.8)
                let gx = ox + pt[0], gy = oy + pt[1]
                if (root.activeRowVisible && pt[0] < 16) gy += (oy + root.activeRowY - gy) * 0.14
                c.globalAlpha = 0.22 + 0.34 * g.s
                c.fillStyle = i % 3 === 0 ? accent : (i % 5 === 0 ? second : ink)
                const sz = 0.9 + g.s * 0.9; c.fillRect(gx, gy, sz, sz)
            }
            if (root._rippleStart > 0) {
                const rp = (now - root._rippleStart) / 360
                if (rp < 1) {
                    const pad = rp * 7; c.globalAlpha = (1 - rp) * 0.42; c.strokeStyle = root._rgba(root.accentColor, 1); c.lineWidth = 1.2
                    c.strokeRect(ox - pad, oy - pad, root.width + pad * 2, root.height + pad * 2)
                } else root._rippleStart = 0
            }
            c.globalAlpha = 1
        }
    }
}
