import QtQuick
import qs.services
import "FrameMusicMath.js" as FM

// PanelSwell — a layer.effect that lets an open panel's outline swell with the screen frame (shaders/panel-swell.frag).
// `swell` is Ui.panelSwell(...): the monitor's FrameMusicSwell and how far this panel may move. PopoutOutline and
// PrismRim use it with the same box, so the fill, the line and the prism light stay one outline.
ShaderEffect {
    id: fx
    required property var swell
    required property rect panelBox            // x, mouth y, width, signed height (negative: opens upward)
    property real cornerSize: 0
    property bool cut: true
    property real lineWidth: 0
    property bool lit: true

    readonly property var src: swell ? swell.source : null
    function slot(list, base) { return list ? Qt.vector4d(list[base] || 0, list[base + 1] || 0, list[base + 2] || 0, list[base + 3] || 0) : Qt.vector4d(0, 0, 0, 0) }
    function rgba(c) { return Qt.vector4d(c.r, c.g, c.b, c.a) }
    // where on the frame's loop (clockwise from its top left corner) the screen position x is
    readonly property vector2d span: src ? Qt.vector2d(src.opening[2] - src.opening[0], src.opening[3] - src.opening[1]) : Qt.vector2d(1, 1)
    readonly property real loop: Math.max(1, 2 * (span.x + span.y))
    function loopAt(x) { const at = x - src.opening[0]; return (swell.bottom ? 2 * span.x + span.y - at : at) / loop }

    fragmentShader: Qt.resolvedUrl("shaders/panel-swell.frag.qsb")
    property vector2d resolution: Qt.vector2d(width, height)
    property vector4d box: Qt.vector4d(panelBox.x, panelBox.y, panelBox.x + panelBox.width, panelBox.y + panelBox.height)
    property vector4d reach: swell ? Qt.vector4d(swell.side, swell.far, cornerSize, cut ? 1 : 0) : Qt.vector4d(0, 0, 0, 0)
    property vector4d place: src ? Qt.vector4d(loopAt(swell.x + panelBox.x), loopAt(swell.x + panelBox.x + panelBox.width), 2.5 / loop, Math.min(70, Math.abs(panelBox.height) * 0.6)) : Qt.vector4d(0, 0, 0, 1)
    property vector4d joint: src ? Qt.vector4d(src.mouth > 0 ? swell.mouth * src.presence * swell.amount : 0, 0, 0, 0) : Qt.vector4d(0, 0, 0, 0)
    property vector4d look: src ? Qt.vector4d(src.bodyOpacity, src.crestStrength, src.glow, 5 + 21 * src.glowSpread) : Qt.vector4d(0, 0, 0, 1)
    property vector4d wave: src ? Qt.vector4d(src.detail, FM.indexOf(FM.SHAPES, src.shape, 0), FM.indexOf(FM.COLOR_MODES, src.colorMode, 0), lit ? src.strength : 0) : Qt.vector4d(0, 0, 0, 0)
    property vector4d motion: src ? Qt.vector4d(src.phase, src.colorSpeed, src.flow === "counterclockwise" ? -1 : 1, lineWidth) : Qt.vector4d(0, 0, 1, 0)
    property vector4d activity: src ? Qt.vector4d(src.energy, src.pulse, src.onset, src.presence * swell.amount) : Qt.vector4d(0, 0, 0, 0)
    property vector4d bandsA: slot(src ? src.bands : null, 0)
    property vector4d bandsB: slot(src ? src.bands : null, 4)
    property vector4d bandsC: slot(src ? src.bands : null, 8)
    property vector4d primaryColor: rgba(src?.fx.inks ? src.fx.inks[0] : Theme.prismPrimary)
    property vector4d secondaryColor: rgba(src?.fx.inks ? src.fx.inks[1] : Theme.prismSecondary)
    property vector4d tertiaryColor: rgba(src?.fx.inks ? src.fx.inks[2] : Theme.prismTertiary)
}
