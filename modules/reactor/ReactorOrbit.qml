pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "ReactorGeom.js" as G

// ReactorOrbit — the reactor's outer life: the caption that orbits on a text ring (artist // title // album
// // player), one glyph per Text laid tangent to the circle, and the volume, a satellite whose label always reads upright.
Item {
    id: orbit
    required property var host
    required property real c
    readonly property real r0: orbit.host.r0
    Accessible.ignored: true

    TextMetrics { id: tm; font.family: Theme.fontMono; font.pixelSize: Theme.sizeSm; text: "M" }
    readonly property real tr: orbit.r0 * 1.14
    readonly property int count: Math.max(24, Math.min(160, Math.floor(Math.PI * 2 * orbit.tr / Math.max(4, tm.advanceWidth + 2.2))))
    readonly property var caption: G.chars(G.ringText([MprisService.artist, MprisService.title, MprisService.album,
        MprisService.activePlayer ? MprisService.activePlayer.identity : ""], orbit.count))

    Item {
        anchors.fill: parent
        rotation: orbit.host.rotX
        Repeater {
            model: orbit.count
            Text {
                required property int index
                readonly property real deg: 180 + index * 360 / orbit.count
                readonly property real rad: deg * Math.PI / 180
                text: orbit.caption[index] || ""
                x: orbit.c + Math.cos(rad) * orbit.tr - width / 2
                y: orbit.c + Math.sin(rad) * orbit.tr - height / 2
                rotation: deg + 90
                color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.8)
                font.family: Theme.fontMono
                font.pixelSize: Theme.sizeSm
            }
        }
    }

    // satellite: node + leader line ride the orbit; the label box stays upright on the outer side
    readonly property real sr: orbit.r0 * 1.24
    readonly property real sa: orbit.host.rotO * Math.PI / 180
    Item {
        anchors.fill: parent
        rotation: orbit.host.rotO
        Rectangle { x: orbit.c + orbit.sr; y: orbit.c - 0.5; width: 22; height: 1; color: orbit.host.dim }
        Rectangle {
            x: orbit.c + orbit.sr - 5; y: orbit.c - 5; width: 10; height: 10; radius: 5
            color: "transparent"; border.width: 1.2; border.color: Theme.text; antialiasing: true
        }
    }
    Rectangle {
        readonly property real lx: orbit.c + Math.cos(orbit.sa) * (orbit.sr + 22)
        readonly property real ly: orbit.c + Math.sin(orbit.sa) * (orbit.sr + 22)
        opacity: 1 - Math.min(1, orbit.host.e * 3)       // it would orbit into the bar's content
        visible: opacity > 0.01
        width: satText.implicitWidth + 6
        height: satText.implicitHeight + 1
        x: Math.cos(orbit.sa) < 0 ? lx - width : lx
        y: ly - height / 2
        color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.86)
        border.width: 1
        border.color: orbit.host.ink
        Text {
            id: satText
            anchors.centerIn: parent
            text: AudioService.muted ? qsTr("Muted") : qsTr("Vol %1%").arg(Math.round(AudioService.volume * 100))
            color: Theme.text
            font.family: Theme.fontMono
            font.pixelSize: Theme.sizeSm
        }
    }
}
