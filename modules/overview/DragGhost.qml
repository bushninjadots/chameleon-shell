pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components

// DragGhost — the lifted copy of a window being carried (sandbox .sw-ghost). Position, scale and a velocity tilt
// ride springs; it shrinks over a thumbnail, flies into the target on drop (or home on cancel) and fades out.
Item {
    id: g
    property bool live: true
    property var rect: null             // the source MiniWindow rect
    property bool on: false
    readonly property var entry: g.rect ? AppCatalog.entryForClass(g.rect.cls) : null

    function lift(r, x, y, w, h) {
        g.rect = r; g.width = w; g.height = h
        gx.snap(x); gy.snap(y); gs.snap(1); gs.set(1.06); gr.snap(0)
        fade.stop(); g.opacity = 1; g.on = true
    }
    function follow(x, y, scale) {
        gr.set(Math.max(-8, Math.min(8, (x - gx.target) * 0.6)))
        gx.set(x); gy.set(y); gs.set(scale)
    }
    // land at (x, y) with scale s, then fade; quick = a plain fade where the window stays in place
    function land(x, y, s, quick) {
        gx.set(x); gy.set(y); gs.set(s); gr.set(0)
        fade.duration = Theme.animMs(quick ? 140 : 290)
        fade.restart()
    }

    SpringValue { id: gx; k: 1.6; enabled: g.live && g.on }
    SpringValue { id: gy; k: 1.6; enabled: g.live && g.on }
    SpringValue { id: gs; k: 1.2; eps: 0.002; value: 1; target: 1; enabled: g.live && g.on }
    SpringValue { id: gr; k: 0.8; enabled: g.live && g.on }
    NumberAnimation { id: fade; target: g; property: "opacity"; to: 0; easing.type: Easing.OutCubic; onFinished: { g.on = false; g.rect = null } }

    visible: g.on && g.rect !== null
    x: gx.value
    y: gy.value
    transform: [
        Rotation { origin.x: g.width * 0.3; origin.y: g.height * 0.3; angle: gr.value },
        Scale { origin.x: g.width * 0.3; origin.y: g.height * 0.3; xScale: gs.value; yScale: gs.value }
    ]

    CutShape {                          // drop shadow
        x: 0; y: 14; width: g.width; height: g.height
        tr: g.rect ? g.rect.tr : 0; bl: g.rect ? g.rect.bl : 0
        fill: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.45)
        strokeWidth: 0
    }
    CutShape {
        anchors.fill: parent
        tr: g.rect ? g.rect.tr : 0; bl: g.rect ? g.rect.bl : 0
        fill: Qt.rgba(Theme.elevated.r * 0.85 + Theme.signal.r * 0.15, Theme.elevated.g * 0.85 + Theme.signal.g * 0.15,
                      Theme.elevated.b * 0.85 + Theme.signal.b * 0.15, 1)
        stroke: Theme.signal
        strokeWidth: 1.5
    }
    AppIcon {
        anchors.centerIn: parent
        entry: g.entry
        appId: g.entry ? g.entry.id : (g.rect ? g.rect.cls : "")
        size: Math.round(Math.max(9, Math.min(22, Math.min(g.width, g.height) * 0.3)))
        fallbackColor: Theme.signal
    }
    Text {
        visible: g.width > 120 && g.height > 50
        x: 8; y: 5
        width: g.width - 30
        text: g.rect ? g.rect.title : ""
        textFormat: Text.PlainText
        elide: Text.ElideRight
        color: Theme.text
        font.family: Theme.font
        font.pixelSize: Theme.sizeSm
    }
}
