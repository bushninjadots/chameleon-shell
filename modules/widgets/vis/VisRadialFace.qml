pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import qs.services
import qs.components

// VisRadialFace — Orbital Halo circular desktop visualiser driven by Matugen prism inks.
Item {
    id: face
    readonly property QtObject widgetInk: host && host.widgetInk ? host.widgetInk : Theme
    property var host: null

    readonly property var lv: host ? host.spectrum : []
    readonly property color colA: host ? host.accentPrimary : Theme.prismPrimary
    readonly property color colB: host ? host.accentSecondary : Theme.prismSecondary
    readonly property bool isLive: host ? host.isLive : false
    readonly property real bass: host ? host.bass : 0
    readonly property real mid: host ? host.mid : 0
    readonly property real dim: Math.max(80, Math.min(width, height))
    readonly property real cx: width / 2
    readonly property real cy: height / 2
    readonly property real innerR: dim * 0.25
    readonly property real maxLen: Math.max(12, dim * 0.21)

    function mixColor(t, a) {
        const f = Math.max(0, Math.min(1, t))
        return Qt.rgba(
            colA.r + (colB.r - colA.r) * f,
            colA.g + (colB.g - colA.g) * f,
            colA.b + (colB.b - colA.b) * f,
            a
        )
    }

    // Subtle bass pulse halo
    Rectangle {     // drawn at its largest; the bass drives scale (no resize per audio frame)
        readonly property real full: face.innerR * 2.15 + face.maxLen * 1.4
        x: face.cx - width / 2; y: face.cy - height / 2
        width: full
        height: width; radius: width / 2
        color: face.mixColor(0.35, face.isLive ? 0.10 + face.bass * 0.14 : 0.03)
        border.width: 1
        border.color: face.mixColor(0.5, face.isLive ? 0.35 : 0.14)
        scale: (face.innerR * 2.15 + face.bass * face.maxLen * 1.4) / Math.max(1, full)
        Behavior on scale { enabled: (face.host?.widgetVisual?.motionOn ?? true) && Theme.animMs(90) > 0; NumberAnimation { duration: Theme.animMs(90); easing.type: Easing.OutCubic } }
    }

    // Precision outer hairline + rotating active arc
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            fillColor: "transparent"
            strokeColor: Qt.rgba(face.widgetInk.text.r, face.widgetInk.text.g, face.widgetInk.text.b, 0.12)
            strokeWidth: 1
            PathAngleArc {
                centerX: face.cx; centerY: face.cy
                radiusX: face.innerR; radiusY: face.innerR
                startAngle: 0; sweepAngle: 360
            }
        }
        ShapePath {
            fillColor: "transparent"
            strokeColor: face.colA
            strokeWidth: 1.8
            capStyle: ShapePath.RoundCap
            PathAngleArc {
                centerX: face.cx; centerY: face.cy
                radiusX: face.innerR - 3; radiusY: face.innerR - 3
                startAngle: -90
                sweepAngle: Math.max(18, Math.min(360, (face.isLive ? 60 + face.mid * 300 : 36)))
            }
        }
    }

    // 32 radial spokes arranged smoothly around the orbital ring
    Repeater {
        model: 32
        delegate: Item {
            id: spoke
            required property int index
            readonly property real v: face.lv && spoke.index < face.lv.length ? Number(face.lv[spoke.index]) || 0 : 0
            readonly property real angleDeg: spoke.index * (360.0 / 32.0) - 90.0
            readonly property real mixT: 0.5 - 0.5 * Math.cos(spoke.index * Math.PI * 2 / 32)
            readonly property real len: Math.max(3, (face.isLive ? Math.pow(v, 0.85) : 0.06) * face.maxLen)

            x: face.cx; y: face.cy; width: 0; height: 0
            rotation: spoke.angleDeg

            Rectangle {     // full length once; the level drives an xScale from the ring outward
                x: face.innerR + 4
                y: -1.5
                width: Math.max(3, face.maxLen)
                height: 3
                radius: 1.5
                color: face.mixColor(spoke.mixT, face.isLive ? 0.68 + spoke.v * 0.32 : 0.25)
                transform: Scale {
                    xScale: spoke.len / Math.max(3, face.maxLen)
                    Behavior on xScale { enabled: (face.host?.widgetVisual?.motionOn ?? true) && Theme.animMs(70) > 0; NumberAnimation { duration: Theme.animMs(70); easing.type: Easing.OutCubic } }
                }
            }
        }
    }

    // Core jewel + status readout
    Rectangle {
        x: face.cx - width / 2; y: face.cy - height / 2
        width: face.innerR * 1.48; height: width; radius: width / 2
        color: face.host && face.host.isFrameless ? "transparent" : Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.55)   // frameless: no plate
        border.width: 1; border.color: face.mixColor(0.25, 0.28)

        Column {
            anchors.centerIn: parent
            spacing: 2
            WidgetGlyph {
                visualCtx: face.host?.widgetVisual ?? null
                anchors.horizontalCenter: parent.horizontalCenter
                text: face.isLive ? Math.round((face.host ? face.host.energy : 0) * 100) + "%" : "HALO"
                color: face.isLive ? face.widgetInk.text : face.widgetInk.textSecondary
                family: Theme.fontMono; pixelSize: Math.round(Theme.sizeMd * (face.host?.widgetVisual?.typeScale || 1)); weight: Font.Bold
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: face.isLive ? "LIVE" : "IDLE"
                color: face.isLive ? face.colB : face.widgetInk.muted
                font.family: Theme.fontMono; font.pixelSize: Math.round(Theme.sizeXs * (face.host?.widgetVisual?.typeScale || 1)); font.weight: Font.Medium
            }
        }
    }
}
