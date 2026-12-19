pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import qs.services
import "../content"
import qs.components

// MediaSpectrumHero — the album art ringed by a circular spectrum (shared SpectrumRadial). Without live audio levels
// the ring shows track progress and says so.
Item {
    id: hero
    property var host: null
    readonly property real d: Math.min(width, height)
    Accessible.role: Accessible.Graphic
    Accessible.name: spec.live ? qsTr("Circular audio spectrum") : qsTr("Track progress, %1 percent").arg(Math.round((host ? host.progress : 0) * 100))

    SpectrumRadial {
        id: spec
        anchors.centerIn: parent
        width: hero.d; height: hero.d
        innerRadius: hero.d * 0.3
        levels: hero.host ? hero.host.spectrum : []
        progress: hero.host?.loaded ? hero.host.progress : -1
        color: hero.host ? hero.host.accentPrimary : Theme.prismPrimary
        trackColor: hero.host ? Qt.rgba(hero.host.widgetInk.text.r, hero.host.widgetInk.text.g, hero.host.widgetInk.text.b, 0.3) : Theme.hairline
        gain: 1.2
    }
    Item {
        anchors.centerIn: parent
        width: Math.round(hero.d * 0.52); height: width
        Rectangle { id: m; anchors.fill: parent; radius: width / 2; visible: false; layer.enabled: true }
        Image {
            anchors.fill: parent; source: hero.host ? hero.host.artSrc : ""; asynchronous: true
            sourceSize: Qt.size(140, 140); fillMode: Image.PreserveAspectCrop
            visible: status === Image.Ready
            layer.enabled: GraphicsInfo.api !== GraphicsInfo.Software
            layer.effect: MultiEffect { maskEnabled: true; maskSource: m; maskThresholdMin: 0.5; maskSpreadAtMin: 1 }
        }
    }
    VisualMark {
        visible: !!hero.host?.widgetVisual && hero.host.widgetVisual.visual !== "original"
        visualCtx: hero.host?.widgetVisual ?? null
        x: (width + hero.d) * 0.5 - width; y: 0
        width: 9; height: width
        color: hero.host ? hero.host.widgetInk.text : Theme.text
    }
    Text {
        visible: !spec.live && !!hero.host?.loaded
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom }
        text: qsTr("PROGRESS")
        color: hero.host ? hero.host.widgetInk.muted : Theme.muted
        font { family: Theme.fontMono; pixelSize: Theme.sizeXs; weight: Font.Bold; letterSpacing: 1 }
    }
}
