pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import qs.services
import qs.components
import "../../../components/vis/visShape.mjs" as VS

// VisRadialFace — Orbital Halo circular desktop visualiser driven by Matugen prism inks.
Item {
    id: face
    readonly property QtObject widgetInk: host && host.widgetInk ? host.widgetInk : Theme
    property var host: null

    readonly property var lv: host ? host.spectrum : []
    readonly property color colA: host ? host.accentPrimary : Theme.prismPrimary
    readonly property color colB: host ? host.accentSecondary : Theme.prismSecondary
    readonly property bool isLive: host ? host.isLive : false
    // eased once per sound sample (the tips slower); the Behaviors below only let it sink when the sound stops
    readonly property bool motionOn: (host?.widgetVisual?.motionOn ?? true) && Theme.animTap > 0
    property var eased: []
    property var easedTips: []
    property real easedBass: 0
    onLvChanged: {
        eased = VS.ease(eased, lv, motionOn ? 0.7 : 1); easedTips = VS.ease(easedTips, lv, motionOn ? 0.45 : 1)
        easedBass = lv.length ? easedBass + (bass - easedBass) * (motionOn ? 0.7 : 1) : 0
    }
    readonly property real bass: host ? host.bass : 0
    readonly property real mid: host ? host.mid : 0
    readonly property real dim: Math.max(80, Math.min(width, height))
    readonly property real cx: width / 2
    readonly property real cy: height / 2
    readonly property real innerR: dim * 0.25
    readonly property real maxLen: Math.max(12, dim * 0.21)

    // the widget's shape (Shape panel / SYS.CFG): spoke count, thickness, tip ticks (caps), lean = swirl (every spoke
    // turned the same way about its root on the ring). Bend has no meaning on a ring and is not offered for HALO.
    readonly property var sh: VS.normShape(host ? host.shape : null)
    readonly property int n: sh.count > 0 ? sh.count : 32
    readonly property real spokeH: Math.max(1.2, Math.min(10, (plain ? 3 : 5) * VS.weightAt(sh.weight).line))
    readonly property QtObject vis: host ? host.widgetVisual : null
    readonly property bool plain: !vis || vis.visual === "original"
    readonly property bool caps: sh.caps === true
    function lvAt(i, from) {
        const a = from || eased, L = a.length
        return L ? a[Math.min(L - 1, Math.floor((i + 0.5) * L / n))] : 0
    }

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
        color: face.host && face.host.isFrameless ? "transparent" : face.mixColor(0.35, face.isLive ? 0.10 + face.bass * 0.14 : 0.03)   // frameless: the ring only
        border.width: 1
        border.color: face.mixColor(0.5, face.isLive ? 0.35 : 0.14)
        scale: (face.innerR * 2.15 + face.easedBass * face.maxLen * 1.4) / Math.max(1, full)
        Behavior on scale { enabled: face.motionOn && !face.isLive; NumberAnimation { duration: Theme.animTap; easing.type: Easing.OutCubic } }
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

    // radial spokes (32 unless the shape sets a count) arranged smoothly around the orbital ring
    Repeater {
        model: face.n
        delegate: Item {
            id: spoke
            required property int index
            readonly property real v: face.lvAt(spoke.index)
            readonly property real angleDeg: spoke.index * (360.0 / face.n) - 90.0
            readonly property real mixT: 0.5 - 0.5 * Math.cos(spoke.index * Math.PI * 2 / face.n)
            readonly property real len: Math.max(3, (face.isLive ? Math.pow(v, 0.85) : 0.06) * face.maxLen)

            x: face.cx; y: face.cy; width: 0; height: 0
            rotation: spoke.angleDeg

            Item {          // the spoke's root on the ring; lean turns it (swirl)
                x: face.innerR + 4
                rotation: face.sh.lean
                transformOrigin: Item.TopLeft
                Loader {     // any other visual: the same reading in that visual's marks
                    active: !face.plain
                    y: -face.spokeH / 2; width: Math.max(3, face.maxLen); height: face.spokeH
                    sourceComponent: WidgetBar { horizontal: true; visualCtx: face.vis; seed: spoke.index; value: spoke.len / Math.max(3, face.maxLen); color: face.mixColor(spoke.mixT, 1); shine: face.widgetInk.text; opacity: face.isLive ? 1 : 0.3 }
                }
                Rectangle {     // full length once; the level drives an xScale from the ring outward
                    visible: face.plain
                    y: -face.spokeH / 2
                    width: Math.max(3, face.maxLen)
                    height: face.spokeH
                    radius: face.spokeH / 2
                    color: face.mixColor(spoke.mixT, face.isLive ? 0.68 + spoke.v * 0.32 : 0.25)
                    transform: Scale {
                        xScale: spoke.len / Math.max(3, face.maxLen)
                        Behavior on xScale { enabled: face.motionOn && !face.isLive; NumberAnimation { duration: Theme.animTap; easing.type: Easing.OutCubic } }
                    }
                }
                Rectangle {     // tip tick (caps): trails the spoke's tip, settling a little slower
                    visible: face.caps && face.isLive && spoke.v > 0.05
                    x: Math.max(3, Math.pow(face.lvAt(spoke.index, face.easedTips), 0.85) * face.maxLen) + 2; y: -(face.spokeH + 2) / 2
                    width: 2; height: face.spokeH + 2
                    color: face.colB
                    Behavior on x { enabled: face.motionOn && !face.isLive; NumberAnimation { duration: Theme.animMove; easing.type: Easing.OutQuad } }
                }
            }
        }
    }

    // Core jewel + status readout
    Rectangle {
        visible: !face.host?.bare          // in the activity pop-up: the ring alone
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
                text: face.isLive ? Math.round((face.host ? face.host.energy : 0) * 100) + "%" : "—"
                color: face.isLive ? face.widgetInk.text : face.widgetInk.textSecondary
                family: Theme.fontMono; pixelSize: Math.round(Theme.sizeMd * (face.host?.widgetVisual?.typeScale || 1)); weight: Font.Bold
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: face.isLive ? qsTr("Loudness") : qsTr("Quiet")
                color: face.isLive ? face.colB : face.widgetInk.muted
                font.family: Theme.fontMono; font.pixelSize: Math.round(Theme.sizeXs * (face.host?.widgetVisual?.typeScale || 1)); font.weight: Font.Medium
            }
        }
    }
}
