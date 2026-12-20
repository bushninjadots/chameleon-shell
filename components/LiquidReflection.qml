import QtQuick
import QtQuick.Shapes
import qs.services

// The compositor supplies the moving backdrop. Paint the reflection inside the
// existing silhouette, including notch shoulders and borderless popouts.
LinearGradient {
    id: lens
    required property Item surface
    required property bool enabled
    property point origin: Qt.point(0, 0)
    readonly property bool tracking: enabled && surface.visible && surface.opacity > 0
        && surface.width > 0 && surface.height > 0 && !Theme.reducedMotion
    property bool held: false
    function hold(on) {
        if (held === on) return
        held = on
        Light.lenses = Math.max(0, Light.lenses + (on ? 1 : -1))
    }
    onTrackingChanged: hold(tracking)
    Component.onCompleted: hold(tracking)
    Component.onDestruction: hold(false)
    readonly property point local: {
        if (!tracking) return Qt.point(surface.width / 2, 0)
        void surface.x; void surface.y
        return surface.mapFromItem(null, Light.lightPos.x - origin.x, Light.lightPos.y - origin.y)
    }
    readonly property real span: Math.min(290, Math.max(64, surface.width * 0.26))
    readonly property real middle: Math.max(0, Math.min(surface.width, local.x))
    readonly property real tilt: Math.max(-1, Math.min(1, (local.y - surface.height / 2) / 650))
    x1: middle - span; x2: middle + span
    y1: surface.height / 2 - span * tilt * 0.42
    y2: surface.height / 2 + span * tilt * 0.42
    function tint(c, a) { return Qt.rgba(c.r, c.g, c.b, a) }
    GradientStop { position: 0; color: lens.tint(Theme.prismSecondary, 0) }
    GradientStop { position: 0.38; color: lens.tint(Theme.prismSecondary, 0.075) }
    GradientStop { position: 0.5; color: lens.tint(Theme.text, 0.13) }
    GradientStop { position: 0.64; color: lens.tint(Theme.prismPrimary, 0.07) }
    GradientStop { position: 1; color: lens.tint(Theme.prismPrimary, 0) }
}
