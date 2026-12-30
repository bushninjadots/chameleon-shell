pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import QtQuick.Effects
import qs.services
import qs.components

// ClockLiquidFace — liquid numerals: outlined hour:minute glyphs filled to the day's progress by an accent liquid with
// a still wave surface (no motion at rest). Software rendering: a straight level (scissor clip), same layout.
Item {
    id: face
    readonly property QtObject widgetInk: host && host.widgetInk ? host.widgetInk : Theme
    property var host: null
    readonly property QtObject vis: host ? host.widgetVisual : null
    readonly property bool gpu: face.vis ? face.vis.masks : false
    readonly property color p1: face.host ? face.host.accentPrimary : Theme.prismPrimary
    readonly property real level: face.host ? face.host.dayProgress : 0.5
    readonly property string timeStr: face.host ? face.host.hoursStr + ":" + face.host.minsStr : "00:00"
    readonly property real ts: vis ? vis.typeScale : 1   // typeScale; the caps below keep scaled numerals inside the face
    readonly property int bigPx: Math.round(Math.min((Math.round(Math.max(Theme.sizeXl, Math.min(face.height * 0.62, face.width * 0.3)))) * ts, Math.min(face.height * 0.7, face.width * 0.28)))

    Accessible.role: Accessible.StaticText
    Accessible.name: qsTr("%1, %2 percent of the day").arg(face.timeStr).arg(Math.round(face.level * 100))

    Item {
        id: glyphBox
        anchors.centerIn: parent
        anchors.verticalCenterOffset: -Math.round(Theme.sizeSm * 0.6)
        width: outline.implicitWidth; height: outline.implicitHeight

        // the liquid: solid glyphs below the surface
        Item {
            id: fluid
            anchors.fill: parent
            clip: !face.gpu
            Item {
                anchors.fill: parent
                anchors.topMargin: face.gpu ? 0 : Math.round(parent.height * (1 - face.level))
                clip: true
                WidgetGlyph {
                    id: fill
                    visualCtx: face.vis && face.vis.visual === "wireframe" ? null : face.vis   // open glyphs would hide the level
                    y: -parent.anchors.topMargin
                    width: glyphBox.width; height: glyphBox.height
                    text: face.timeStr; color: face.p1
                    family: Theme.fontDisplay; pixelSize: face.bigPx; weight: Font.Black
                    Accessible.ignored: true
                }
            }
            layer.enabled: face.gpu
            layer.effect: MultiEffect { maskEnabled: true; maskSource: wave; maskThresholdMin: 0.5; maskSpreadAtMin: 0 }
        }
        Shape {   // mask: everything under a still sine surface at the day's level
            id: wave
            visible: false
            width: glyphBox.width; height: glyphBox.height
            layer.enabled: face.gpu
            readonly property real surfaceY: height * (1 - face.level)
            readonly property real amp: Math.max(1.5, height * 0.035)
            ShapePath {
                fillColor: "white"; strokeColor: "transparent"
                startX: 0; startY: wave.surfaceY
                PathCubic { x: wave.width / 2; y: wave.surfaceY; control1X: wave.width * 0.16; control1Y: wave.surfaceY - wave.amp * 2; control2X: wave.width * 0.34; control2Y: wave.surfaceY + wave.amp * 2 }
                PathCubic { x: wave.width; y: wave.surfaceY; control1X: wave.width * 0.66; control1Y: wave.surfaceY - wave.amp * 2; control2X: wave.width * 0.84; control2Y: wave.surfaceY + wave.amp * 2 }
                PathLine { x: wave.width; y: wave.height }
                PathLine { x: 0; y: wave.height }
            }
        }
        // the glass: outlined glyphs over the liquid
        Text {
            id: outline
            text: face.timeStr
            color: "transparent"
            style: Text.Outline; styleColor: face.widgetInk.text
            font: fill.glyphFont     // same weight and tracking as the liquid, in every visual
            Accessible.ignored: true
        }
    }

    Text {
        anchors { horizontalCenter: parent.horizontalCenter; top: glyphBox.bottom; topMargin: 2 }
        text: (face.width > 145 && face.host ? face.host.dateStr + "  ·  " : "") + qsTr("%1% of the day").arg(Math.round(face.level * 100))
        color: face.widgetInk.textSecondary
        font { family: Theme.fontMono; pixelSize: Theme.sizeXs; weight: Font.Bold; features: Theme.fontFeatures; letterSpacing: 1 }
        Accessible.ignored: true
    }
}
