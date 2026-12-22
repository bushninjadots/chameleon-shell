pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import qs.services
import "../content"

// MediaTapeHero — a cassette: tape winds from the left reel to the right one with track progress (reel sizes are the
// reading), the album art in the label window. Hubs turn only while playing with motion allowed. Outline only when
// frameless (no shell plate).
Item {
    id: hero
    property var host: null
    readonly property real p: host ? host.progress : 0
    readonly property bool spin: !!host && host.playing && host.motionOn && hero.visible
    readonly property color ink: host ? host.widgetInk.text : Theme.text
    readonly property color acc: host ? host.accentPrimary : Theme.prismPrimary
    readonly property real reelY: height * 0.6
    readonly property real rMin: height * 0.12
    readonly property real rMax: Math.min(height * 0.3, width * 0.2)
    Accessible.role: Accessible.Graphic
    Accessible.name: qsTr("Cassette, %1 percent played").arg(Math.round(hero.p * 100))

    Rectangle {   // shell
        anchors.fill: parent; anchors.margins: 1
        radius: Theme.corner(6)
        color: hero.host && !hero.host.isFrameless ? Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.86) : "transparent"
        border.width: 1.5; border.color: Qt.rgba(hero.ink.r, hero.ink.g, hero.ink.b, 0.6)
    }
    Rectangle {   // label window with the art strip
        x: hero.width * 0.18; y: hero.height * 0.12; width: hero.width * 0.64; height: hero.height * 0.22
        radius: Theme.corner(3); color: "transparent"; border.width: 1; border.color: Qt.rgba(hero.ink.r, hero.ink.g, hero.ink.b, 0.45)
        clip: true
        Image {
            anchors.fill: parent; anchors.margins: 2
            source: hero.host ? hero.host.artSrc : ""; asynchronous: true
            sourceSize: Qt.size(160, 60); fillMode: Image.PreserveAspectCrop
        }
    }
    Repeater {
        model: 2
        Item {
            id: reel
            required property int index
            readonly property real r: hero.rMin + (hero.rMax - hero.rMin) * (index === 0 ? 1 - hero.p : hero.p)
            x: (index === 0 ? hero.width * 0.3 : hero.width * 0.7) - hero.rMax; y: hero.reelY - hero.rMax
            width: hero.rMax * 2; height: width
            Rectangle {   // wound tape
                anchors.centerIn: parent; width: reel.r * 2; height: width; radius: width / 2
                color: Qt.rgba(hero.acc.r, hero.acc.g, hero.acc.b, 0.55)
                border.width: 1; border.color: hero.acc
            }
            Item {
                id: hub
                anchors.centerIn: parent; width: hero.rMin * 1.6; height: width
                RotationAnimator on rotation { from: 0; to: 360; duration: Theme.animMs(2400); loops: Animation.Infinite; running: hero.spin }
                Rectangle { anchors.fill: parent; radius: width / 2; color: "transparent"; border.width: 1.5; border.color: hero.ink }
                VisualMark {
                    anchors.fill: parent
                    visible: !!hero.host?.widgetVisual && hero.host.widgetVisual.visual !== "original"
                    visualCtx: hero.host?.widgetVisual ?? null
                    color: hero.ink; secondary: hero.acc
                }
                Repeater {
                    model: hero.host?.widgetVisual && hero.host.widgetVisual.visual !== "original" ? 0 : 3
                    Rectangle {
                        required property int index
                        anchors.centerIn: parent; width: 1.5; height: hub.height * 0.9
                        rotation: index * 60; color: hero.ink
                    }
                }
            }
        }
    }
}
