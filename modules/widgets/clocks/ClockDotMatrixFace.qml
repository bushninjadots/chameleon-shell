pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import "../content"
import "../../../components"

// ClockDotMatrixFace — Glowing 5x7 dot-matrix clock & Matugen day-progress meter.
Item {
    id: face
    readonly property QtObject widgetInk: host && host.widgetInk ? host.widgetInk : Theme
    property var host: null
    readonly property QtObject vis: host?.widgetVisual ?? null
    readonly property real ts: vis?.typeScale || 1
    readonly property bool styled: !!vis && vis.visual !== "original"

    readonly property color p1: face.host ? face.host.accentPrimary : Theme.prismPrimary
    readonly property color p2: face.host ? face.host.accentSecondary : Theme.prismSecondary
    readonly property string dmStr: face.host ? (face.host.hoursStr + ":" + face.host.minsStr) : "00:00"
    readonly property real dotPx: Math.max(1.2, Math.min(7 * ts, (width - 8) / 44, height / 16))

    ColumnLayout {
        anchors.centerIn: parent
        width: parent.width - 8
        spacing: 8

        DotMatrixText {
            Layout.alignment: Qt.AlignHCenter
            text: face.dmStr
            dot: face.dotPx
            gap: Math.max(0.6, face.dotPx * 0.48)
            ghost: true
            round: !["stencil", "technical", "brutalist"].includes(face.vis?.visual)
            onColor: face.p1
            sepColor: face.p2
            offColor: Qt.rgba(face.widgetInk.text.r, face.widgetInk.text.g, face.widgetInk.text.b, 0.08)
        }

        VisualDivider {
            Layout.fillWidth: true
            Layout.preferredHeight: 6
            Layout.maximumWidth: Math.max(1, (face.width - 8) * (face.host?.dayProgress ?? 0))
            visible: face.styled
            visualCtx: face.vis
            color: face.p1; accent: face.p2; tertiary: face.widgetInk.text
        }
        Rectangle {
            visible: !face.styled
            Layout.fillWidth: true
            height: 4; radius: 2
            color: Qt.rgba(face.widgetInk.text.r, face.widgetInk.text.g, face.widgetInk.text.b, 0.1)
            Rectangle {
                width: Math.round(parent.width * (face.host ? face.host.dayProgress : 0.5))
                height: parent.height; radius: 2
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: face.p2 }
                    GradientStop { position: 1.0; color: face.p1 }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Text {
                text: face.host ? (face.host.dateStr + (face.host.ampmStr ? " · " + face.host.ampmStr : "")) : ""
                color: face.widgetInk.text
                font { family: Theme.fontMono; pixelSize: Math.round(Theme.sizeXs * face.ts); weight: Font.Bold; features: Theme.fontFeatures }
            }
            Item { Layout.fillWidth: true }
            Text {
                visible: face.width >= 170
                text: face.host ? face.host.battText : ""
                color: face.widgetInk.muted
                font { family: Theme.fontMono; pixelSize: Math.round(Theme.sizeXs * face.ts); features: Theme.fontFeatures }
            }
        }
    }
}
