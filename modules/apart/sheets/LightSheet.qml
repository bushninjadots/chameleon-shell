import QtQuick
import QtQuick.Shapes
import qs.services

// LightSheet — where the light comes from. The shadows of everything under it fall away from the lamp.
Item {
    id: root
    property var sheet: null
    readonly property var at: lamp.at
    QtObject {
        id: lamp
        // the dials say where a shadow falls; the lamp is on the other side
        readonly property var cfg: Shadows.cfg || ({})
        readonly property var at: ({ x: 0.5 - Math.max(-2, Math.min(2, Number(cfg.side ?? 0))) * 0.22, y: 0.62 - Math.max(0, Math.min(2, Number(cfg.drop ?? 1))) * 0.24 })
    }
    Rectangle {
        visible: NightLightService.enabled
        anchors.fill: parent; antialiasing: true
        color: Qt.rgba(1, 0.49, 0.1, Math.max(0, (6500 - NightLightService.temperature) / 14000))
    }
    Shape {
        readonly property real d: root.height * 0.62
        x: root.at.x * root.width - d / 2; y: root.at.y * root.height - d / 2; width: d; height: d
        ShapePath {
            strokeWidth: -1
            fillGradient: RadialGradient {
                centerX: root.height * 0.31; centerY: centerX; focalX: centerX; focalY: centerY; centerRadius: centerX
                GradientStop { position: 0; color: Qt.alpha(Theme.signal, 0.5) }
                GradientStop { position: 0.12; color: Qt.alpha(Theme.signal, 0.2) }
                GradientStop { position: 1; color: Qt.alpha(Theme.signal, 0) }
            }
            PathAngleArc { centerX: root.height * 0.31; centerY: centerX; radiusX: centerX; radiusY: centerX; startAngle: 0; sweepAngle: 360 }
        }
    }
    Rectangle { x: root.at.x * root.width - width / 2; y: root.at.y * root.height - height / 2; width: 46; height: 46; radius: width / 2; antialiasing: true; color: Theme.text }
}
