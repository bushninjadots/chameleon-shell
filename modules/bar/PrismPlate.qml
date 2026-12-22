pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components

// PrismPlate — gives a single-bar section (left / right / center) the exact same recessed
// island chassis and top/bottom cylindrical drum vignette as PrismStrip, so the entire bar
// shares one cohesive visual language when the prism is enabled.
Item {
    id: plate
    required property var barWin
    required property Item target
    property string section: "left"
    property real padX: 8

    readonly property bool on: Boolean(barWin && barWin.prismCenter && barWin.shape !== "frameless"
                                       && target && target.visible && target.width > 0)

    visible: plate.on
    z: -1
    x: Math.max(0, Math.round(target.x - padX))
    y: Math.round(target.y + (target.height - height) / 2)
    width: Math.min(parent ? parent.width - x : target.width + padX * 2, Math.round(target.width + padX * 2))
    height: Math.max(16, (barWin ? barWin.barH : 30) - 4)
    opacity: target ? target.opacity : 1.0

    AdaptiveContainer {
        id: chassis
        anchors.fill: parent
        chassisProfile: "island"
        edge: plate.barWin.edge
        barId: plate.barWin.barId
        fillMode: plate.barWin.cfg.islandFills?.[plate.section] || chassis.inh("fill", "solid")
        borderMode: chassis.inh("border", "hairline")
        prismRim: plate.barWin.prismRimOn
        prismBevel: chassis.prismRim
        prismGlint: plate.barWin.glintValue
        prismWindowOrigin: plate.barWin.windowOrigin
        refractScreen: plate.barWin.screen || null

        Item {
            anchors.fill: parent
            clip: true
            // matching cylindrical drum vignette from PrismStrip.qml
            Rectangle {
                anchors { top: parent.top; left: parent.left; right: parent.right }
                height: 5
                Accessible.ignored: true
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.36) }
                    GradientStop { position: 1.0; color: "transparent" }
                }
            }
            Rectangle {
                anchors { bottom: parent.bottom; left: parent.left; right: parent.right }
                height: 5
                Accessible.ignored: true
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "transparent" }
                    GradientStop { position: 1.0; color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.36) }
                }
            }
        }
    }
}
