pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import "../content"
import qs.components

// VisLiquidFace — liquid waveform visualiser: the spectrum as one smooth pooled surface (shared LiquidWave, same drawing
// as the Media liquid layout). Channel order is the spectrum order, low to high. Stopped: a flat still pool, labelled.
Item {
    id: face
    readonly property QtObject widgetInk: host && host.widgetInk ? host.widgetInk : Theme
    property var host: null
    readonly property bool isLive: host ? host.isLive : false
    readonly property QtObject vis: host ? host.widgetVisual : null
    readonly property bool plain: !vis || vis.visual === "original"

    ColumnLayout {
        anchors.fill: parent
        spacing: 6
        RowLayout {
            visible: !face.host?.bare      // in the activity pop-up: the drawing alone
            Layout.fillWidth: true
            spacing: 6
            VisualMark { visualCtx: face.host?.widgetVisual ?? null; width: 9; height: 9; color: face.isLive ? (face.host ? face.host.accentPrimary : Theme.prismPrimary) : face.widgetInk.muted }
            Text {
                Layout.fillWidth: true
                textFormat: Text.PlainText
                text: face.host ? face.host.trackLabel.toUpperCase() : "AUDIO // LIQUID"
                color: face.widgetInk.textSecondary; elide: Text.ElideRight
                font.family: Theme.fontMono; font.pixelSize: Math.round(Theme.sizeXs * (face.host?.widgetVisual?.typeScale || 1)); font.weight: Font.Medium
            }
            Text {
                textFormat: Text.PlainText
                text: face.isLive ? "LIQUID" : (MprisService.hasPlayer && MprisService.title ? "PAUSED" : "IDLE")
                color: face.isLive ? (face.host ? face.host.accentSecondary : Theme.prismSecondary) : face.widgetInk.muted
                font.family: Theme.fontMono; font.pixelSize: Math.round(Theme.sizeXs * (face.host?.widgetVisual?.typeScale || 1)); font.weight: Font.Bold
            }
        }
        Item {     // any other visual: bars of that visual hang under the surface line
            visible: !face.plain
            Layout.fillWidth: true
            Layout.fillHeight: true
            SpectrumVis {
                anchors.fill: parent
                anchors.topMargin: Math.round(parent.height * 0.14)     // the smoothed surface runs lower than the raw peaks
                wanted: false
                style: "bars"
                levels: face.plain ? [] : face.host.spectrum
                customInks: face.host ? face.host.customInks : null
                visual: face.plain ? "original" : face.vis.visual
                opacity: 0.55
            }
            LiquidWave {
                anchors.fill: parent
                levels: face.host && !face.plain ? face.host.spectrum : []
                fallbackLevel: 0.06
                color: face.host ? face.host.accentPrimary : Theme.prismPrimary
                fillAlpha: 0
            }
        }
        LiquidWave {
            visible: face.plain
            Layout.fillWidth: true
            Layout.fillHeight: true
            levels: face.host ? face.host.spectrum : []
            fallbackLevel: 0.06
            color: face.host ? face.host.accentPrimary : Theme.prismPrimary
            fillAlpha: 0.4
            gain: 1.15
        }
    }
}
