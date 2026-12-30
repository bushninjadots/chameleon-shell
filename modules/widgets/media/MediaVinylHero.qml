pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import QtQuick.Effects
import qs.services
import "../content"

// MediaVinylHero — a record: grooves, the album art as its label, progress around the rim. Spins only while the
// player plays and motion is allowed (render-thread RotationAnimator). Frameless: grooves and rim only, no disc plate.
Item {
    id: hero
    property var host: null
    readonly property real d: Math.min(width, height)
    readonly property bool spin: !!host && host.playing && host.motionOn && hero.visible
    Accessible.role: Accessible.Graphic
    Accessible.name: qsTr("Record, %1 percent played").arg(Math.round((host ? host.progress : 0) * 100))

    Item {
        id: disc
        anchors.centerIn: parent
        width: hero.d; height: hero.d
        RotationAnimator on rotation { from: 0; to: 360; duration: Theme.animMs(3600); loops: Animation.Infinite; running: hero.spin }
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: "transparent"
                fillColor: hero.host && !hero.host.isFrameless ? Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.9) : "transparent"
                PathAngleArc { centerX: hero.d / 2; centerY: hero.d / 2; radiusX: hero.d / 2 - 3; radiusY: hero.d / 2 - 3; startAngle: 0; sweepAngle: 360 }
            }
        }
        Repeater {   // grooves
            model: 5
            Rectangle {
                required property int index
                anchors.centerIn: parent
                width: hero.d * (0.92 - index * 0.11); height: width; radius: width / 2
                color: "transparent"
                border.width: 1
                border.color: hero.host ? Qt.rgba(hero.host.widgetInk.text.r, hero.host.widgetInk.text.g, hero.host.widgetInk.text.b, 0.22 + 0.06 * (index % 2)) : Theme.widgetOutline
            }
        }
        Rectangle {   // a glint line so the spin reads
            anchors.horizontalCenter: parent.horizontalCenter
            y: hero.d * 0.06; width: 1.5; height: hero.d * 0.24
            color: hero.host ? Qt.rgba(hero.host.widgetInk.text.r, hero.host.widgetInk.text.g, hero.host.widgetInk.text.b, 0.5) : Theme.hairline
        }
        Item {   // label = album art
            anchors.centerIn: parent
            width: Math.round(hero.d * 0.36); height: width
            Rectangle { id: lblMask; anchors.fill: parent; radius: width / 2; visible: false; layer.enabled: true }
            Rectangle { anchors.fill: parent; radius: width / 2; color: hero.host ? hero.host.accentPrimary : Theme.prismPrimary; visible: art.status !== Image.Ready }
            Image {
                id: art; anchors.fill: parent; source: hero.host ? hero.host.artSrc : ""; asynchronous: true
                sourceSize: Qt.size(120, 120); fillMode: Image.PreserveAspectCrop
                visible: status === Image.Ready
                layer.enabled: GraphicsInfo.api !== GraphicsInfo.Software
                layer.effect: MultiEffect { maskEnabled: true; maskSource: lblMask; maskThresholdMin: 0.5; maskSpreadAtMin: 1 }
            }
            VisualMark { anchors.centerIn: parent; width: 8; height: 8; visualCtx: hero.host?.widgetVisual ?? null; color: hero.host ? hero.host.widgetInk.text : Theme.text }
        }
    }
    Shape {   // progress around the rim (does not spin)
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: hero.host && hero.host.loaded ? hero.host.accentPrimary : "transparent"
            strokeWidth: 2.2; fillColor: "transparent"; capStyle: ShapePath.RoundCap
            PathAngleArc { centerX: hero.width / 2; centerY: hero.height / 2; radiusX: hero.d / 2 - 1; radiusY: hero.d / 2 - 1; startAngle: -90; sweepAngle: Math.round((hero.host ? hero.host.progress : 0) * 360) }
        }
    }
}
