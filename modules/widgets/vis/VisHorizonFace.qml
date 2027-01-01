pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import QtQuick.Shapes
import "../content"
import "../../../components/vis/visShape.mjs" as VS

// VisHorizonFace — Mirrored Skyline desktop visualiser with wet-glass reflection in Matugen inks.
Item {
    id: face
    readonly property QtObject widgetInk: host && host.widgetInk ? host.widgetInk : Theme
    property var host: null

    readonly property var lv: host ? host.spectrum : []
    readonly property color colA: host ? host.accentPrimary : Theme.prismPrimary
    readonly property color colB: host ? host.accentSecondary : Theme.prismSecondary
    readonly property bool isLive: host ? host.isLive : false
    // eased once per sound sample (the peaks slower); the Behaviors below only let it sink when the sound stops
    readonly property bool motionOn: (host?.widgetVisual?.motionOn ?? true) && Theme.animTap > 0
    property var eased: []
    property var easedPeaks: []
    onLvChanged: { eased = VS.ease(eased, lv, motionOn ? 0.7 : 1); easedPeaks = VS.ease(easedPeaks, lv, motionOn ? 0.45 : 1) }
    readonly property real bass: host ? host.bass : 0

    // the widget's shape (Shape panel / SYS.CFG): column count, thickness, peak marks, lean (a shear around the horizon,
    // so the reflection mirrors it) and bend (the horizon laid on an arc, columns along its normals); fitted in the stage
    readonly property var sh: VS.normShape(host ? host.shape : null)
    readonly property int n: sh.count > 0 ? sh.count : 32
    readonly property var wt: VS.weightAt(sh.weight)
    readonly property bool caps: sh.caps === null ? true : sh.caps
    readonly property QtObject vis: host ? host.widgetVisual : null
    readonly property bool plain: !vis || vis.visual === "original"      // the gradient columns, driven by a transform
    readonly property real half: Math.abs(sh.bend) * Math.PI / 360          // half the arc's sweep
    readonly property bool arch: sh.bend > 0
    function lvAt(i, from) {
        const a = from || eased, L = a.length
        return L ? a[Math.min(L - 1, Math.floor((i + 0.5) * L / n))] : 0
    }
    // arc: phi of a point along the stage, its sag (0 at the ends) and the column's tilt in degrees
    function phiAt(x, w) { return half > 0 ? -half + (x / Math.max(1, w)) * 2 * half : 0 }
    function sagAt(phi, w) {
        if (half <= 0) return 0
        const R = (w / 2) / Math.sin(half), smax = R * (1 - Math.cos(half)), s = R * (Math.cos(phi) - Math.cos(half))
        return arch ? -(s - smax / 2) : s - smax / 2
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 6

        RowLayout {
            visible: !face.host?.bare      // in the activity pop-up: the drawing alone
            Layout.fillWidth: true
            spacing: 6
            VisualMark { visualCtx: face.host?.widgetVisual ?? null; width: 9; height: 9
                color: face.isLive ? face.colA : face.widgetInk.muted
                Behavior on color { enabled: (face.host?.widgetVisual?.motionOn ?? true) && Theme.animQuick > 0; ColorAnimation { duration: Theme.animQuick } }
            }
            Text {
                Layout.fillWidth: true
                textFormat: Text.PlainText
                text: face.host ? face.host.trackLabel : ""
                color: face.widgetInk.textSecondary; elide: Text.ElideRight
                font.family: Theme.fontMono; font.pixelSize: Math.round(Theme.sizeXs * (face.host?.widgetVisual?.typeScale || 1)); font.weight: Font.Medium
            }
            Text {
                text: face.isLive ? "" : qsTr("Quiet")
                color: face.isLive ? face.colB : face.widgetInk.muted
                font.family: Theme.fontMono; font.pixelSize: Math.round(Theme.sizeXs * (face.host?.widgetVisual?.typeScale || 1)); font.weight: Font.Bold
            }
        }

        Item {
            id: stage
            Layout.fillWidth: true
            Layout.fillHeight: true
            readonly property real midY: Math.round(height * 0.62)
            readonly property real topSpan: Math.max(12, midY - 6)
            readonly property real botSpan: Math.max(8, height - midY - 6)

            Item {
                id: cols
                anchors.fill: parent
                readonly property real pitch: width / face.n
                readonly property real colW: face.wt.fill > 0 ? Math.max(1, pitch * face.wt.fill) : Math.max(2, pitch - 3)
                // lean: x' = sx·x + ox + s·(midY − y), squeezed so the leaning tips and the reflection stay inside
                readonly property real s: Math.tan(face.sh.lean * Math.PI / 180)
                readonly property real spanUp: stage.topSpan
                readonly property real spanDown: stage.botSpan * 0.72 + 2
                readonly property real spread: Math.min(width * 0.6, Math.abs(s) * (spanUp + spanDown))
                readonly property real sEff: Math.abs(s) * (spanUp + spanDown) > 0 ? s * spread / (Math.abs(s) * (spanUp + spanDown)) : 0
                readonly property real sx: (width - spread) / Math.max(1, width)
                readonly property real ox: sEff > 0 ? sEff * spanDown : -sEff * spanUp
                // bend: one uniform scale about the stage centre keeps the arc, the tilted tips and the sag inside
                readonly property real smax: face.half > 0 ? (width / 2) / Math.sin(face.half) * (1 - Math.cos(face.half)) : 0
                readonly property real k: face.half > 0 ? Math.min(1, height / (height + smax), width / (width + 2 * Math.max(spanUp, spanDown) * Math.sin(face.half))) : 1
                transform: [
                    Matrix4x4 { matrix: Qt.matrix4x4(cols.sx, -cols.sEff, 0, cols.ox + cols.sEff * stage.midY, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1) },
                    Scale { origin.x: cols.width / 2; origin.y: stage.midY; xScale: cols.k; yScale: cols.k }
                ]

            // Razor-sharp horizon line (an arc when bent)
            Rectangle {
                visible: face.half <= 0
                x: 0; y: stage.midY
                width: stage.width; height: 1
                color: Qt.rgba(face.colA.r, face.colA.g, face.colA.b, face.isLive ? 0.48 : 0.20)
            }
            Shape {
                visible: face.half > 0
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    fillColor: "transparent"; strokeWidth: 1
                    strokeColor: Qt.rgba(face.colA.r, face.colA.g, face.colA.b, face.isLive ? 0.48 : 0.20)
                    PathPolyline {
                        path: {
                            const pts = [], w = stage.width
                            for (let j = 0; j <= 32; j++) {
                                const x = w * j / 32
                                pts.push(Qt.point(x, stage.midY + face.sagAt(face.phiAt(x, w), w)))
                            }
                            return pts
                        }
                    }
                }
            }

                Repeater {
                    model: face.n
                    delegate: Item {
                        id: col
                        required property int index
                        readonly property real v: face.lvAt(col.index)
                        readonly property real norm: face.isLive ? Math.min(1, Math.pow(v, 0.84)) : 0.035
                        readonly property real upH: Math.max(2, norm * stage.topSpan)
                        readonly property real dnH: Math.max(1, norm * stage.botSpan * 0.72)
                        readonly property real phi: face.phiAt((col.index + 0.5) * cols.pitch, cols.width)

                        x: col.index * cols.pitch + (cols.pitch - cols.colW) / 2
                        y: face.sagAt(col.phi, cols.width)
                        width: cols.colW
                        height: stage.height
                        transform: Rotation { origin.x: cols.colW / 2; origin.y: stage.midY; angle: (face.arch ? 1 : -1) * col.phi * 180 / Math.PI }

                        // Peak bar floating subtly above sky column
                        Rectangle {
                            visible: face.caps && face.isLive && col.norm > 0.08
                            x: 0; y: Math.max(1, stage.midY - Math.max(2, Math.min(1, Math.pow(face.lvAt(col.index, face.easedPeaks), 0.84)) * stage.topSpan) - 4)
                            width: col.width; height: 2; radius: 1
                            color: face.colB
                            Behavior on y { enabled: face.motionOn && !face.isLive; NumberAnimation { duration: Theme.animMove; easing.type: Easing.OutQuad } }
                        }

                        // Skyward prism column: full span, scaled up from the horizon (a transform, not a height)
                        Rectangle {
                            visible: face.plain
                            x: 0; y: stage.midY - stage.topSpan
                            width: col.width; height: stage.topSpan
                            radius: Math.min(3, col.width / 2)
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: face.colB }
                                GradientStop { position: 1.0; color: face.colA }
                            }
                            opacity: face.isLive ? 0.88 : 0.25
                            transform: Scale {
                                origin.y: stage.topSpan
                                yScale: col.upH / Math.max(1, stage.topSpan)
                                Behavior on yScale { enabled: face.motionOn && !face.isLive; NumberAnimation { duration: Theme.animTap; easing.type: Easing.OutCubic } }
                            }
                        }

                        Loader {     // any other visual: the same reading in that visual's marks, mirrored faintly below
                            active: !face.plain
                            width: col.width; height: stage.topSpan
                            y: stage.midY - stage.topSpan
                            sourceComponent: WidgetBar { visualCtx: face.vis; seed: col.index; value: col.upH / Math.max(1, stage.topSpan); color: face.colA; tipColor: face.colB; shine: face.widgetInk.text; opacity: face.isLive ? 1 : 0.3 }
                        }
                        Loader {
                            active: !face.plain
                            width: col.width; height: stage.botSpan * 0.72
                            y: stage.midY + 2
                            transform: Scale { origin.y: stage.botSpan * 0.36; yScale: -1 }
                            sourceComponent: WidgetBar { visualCtx: face.vis; seed: col.index; value: col.norm; color: face.colA; opacity: face.isLive ? 0.28 : 0.1 }
                        }

                        // Mirrored reflection fading into glass
                        Rectangle {
                            visible: face.plain
                            x: 0; y: stage.midY + 2
                            width: col.width; height: stage.botSpan * 0.72
                            radius: Math.min(2, col.width / 2)
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: Qt.rgba(face.colA.r, face.colA.g, face.colA.b, face.isLive ? 0.45 : 0.10) }
                                GradientStop { position: 1.0; color: Qt.rgba(face.colB.r, face.colB.g, face.colB.b, 0.02) }
                            }
                            transform: Scale {
                                yScale: col.dnH / Math.max(1, stage.botSpan * 0.72)
                                Behavior on yScale { enabled: face.motionOn && !face.isLive; NumberAnimation { duration: Theme.animTap; easing.type: Easing.OutCubic } }
                            }
                        }
                    }
                }
            }
        }
    }
}
