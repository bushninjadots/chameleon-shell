pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import "../content"

// VisHorizonFace — Mirrored Skyline desktop visualiser with wet-glass reflection in Matugen inks.
Item {
    id: face
    readonly property QtObject widgetInk: host && host.widgetInk ? host.widgetInk : Theme
    property var host: null

    readonly property var lv: host ? host.spectrum : []
    readonly property color colA: host ? host.accentPrimary : Theme.prismPrimary
    readonly property color colB: host ? host.accentSecondary : Theme.prismSecondary
    readonly property bool isLive: host ? host.isLive : false
    readonly property real bass: host ? host.bass : 0

    ColumnLayout {
        anchors.fill: parent
        spacing: 6

        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            VisualMark { visualCtx: face.host?.widgetVisual ?? null; width: 9; height: 9
                color: face.isLive ? face.colA : face.widgetInk.muted
                Behavior on color { enabled: (face.host?.widgetVisual?.motionOn ?? true) && Theme.animMs(120) > 0; ColorAnimation { duration: Theme.animMs(120) } }
            }
            Text {
                Layout.fillWidth: true
                text: face.host ? face.host.trackLabel.toUpperCase() : "AUDIO // HORIZON"
                color: face.widgetInk.textSecondary; elide: Text.ElideRight
                font.family: Theme.fontMono; font.pixelSize: Math.round(Theme.sizeXs * (face.host?.widgetVisual?.typeScale || 1)); font.weight: Font.Medium
            }
            Text {
                text: face.isLive ? "HORIZON" : "IDLE"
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

            // Ambient center aura responding to bass
            Rectangle {     // full width once; the bass drives a Scale (render-thread transform, no relayout per audio frame)
                anchors.horizontalCenter: parent.horizontalCenter
                y: stage.midY - height * 0.65
                width: stage.width * 0.87
                height: Math.max(6, face.bass * stage.topSpan * 0.9)
                radius: height / 2
                color: Qt.rgba(face.colA.r, face.colA.g, face.colA.b, face.isLive ? 0.14 : 0.02)
                transform: Scale {
                    origin.x: stage.width * 0.435
                    xScale: Math.min(1 / 0.87, (0.42 + face.bass * 0.45) / 0.87)   // the old width clamp (stage.width)
                    Behavior on xScale { enabled: (face.host?.widgetVisual?.motionOn ?? true) && Theme.animMs(90) > 0; NumberAnimation { duration: Theme.animMs(90); easing.type: Easing.OutCubic } }
                }
            }

            // Razor-sharp horizon line
            Rectangle {
                x: 0; y: stage.midY
                width: stage.width; height: 1
                color: Qt.rgba(face.colA.r, face.colA.g, face.colA.b, face.isLive ? 0.48 : 0.20)
            }

            Row {
                anchors.fill: parent
                spacing: 3

                Repeater {
                    model: 32
                    delegate: Item {
                        id: col
                        required property int index
                        readonly property real v: face.lv && col.index < face.lv.length ? Number(face.lv[col.index]) || 0 : 0
                        readonly property real norm: face.isLive ? Math.min(1, Math.pow(v, 0.84)) : 0.035
                        readonly property real upH: Math.max(2, norm * stage.topSpan)
                        readonly property real dnH: Math.max(1, norm * stage.botSpan * 0.72)

                        width: Math.max(2, (stage.width - 31 * 3) / 32)
                        height: stage.height

                        // Peak bar floating subtly above sky column
                        Rectangle {
                            visible: face.isLive && col.norm > 0.08
                            x: 0; y: Math.max(1, stage.midY - col.upH - 4)
                            width: col.width; height: 2; radius: 1
                            color: face.colB
                            Behavior on y { enabled: (face.host?.widgetVisual?.motionOn ?? true) && Theme.animMs(160) > 0; NumberAnimation { duration: Theme.animMs(160); easing.type: Easing.OutQuad } }
                        }

                        // Skyward prism column: full span, scaled up from the horizon (a transform, not a height)
                        Rectangle {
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
                                Behavior on yScale { enabled: (face.host?.widgetVisual?.motionOn ?? true) && Theme.animMs(70) > 0; NumberAnimation { duration: Theme.animMs(70); easing.type: Easing.OutCubic } }
                            }
                        }

                        // Mirrored reflection fading into glass
                        Rectangle {
                            x: 0; y: stage.midY + 2
                            width: col.width; height: stage.botSpan * 0.72
                            radius: Math.min(2, col.width / 2)
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: Qt.rgba(face.colA.r, face.colA.g, face.colA.b, face.isLive ? 0.45 : 0.10) }
                                GradientStop { position: 1.0; color: Qt.rgba(face.colB.r, face.colB.g, face.colB.b, 0.02) }
                            }
                            transform: Scale {
                                yScale: col.dnH / Math.max(1, stage.botSpan * 0.72)
                                Behavior on yScale { enabled: (face.host?.widgetVisual?.motionOn ?? true) && Theme.animMs(70) > 0; NumberAnimation { duration: Theme.animMs(70); easing.type: Easing.OutCubic } }
                            }
                        }
                    }
                }
            }
        }
    }
}
