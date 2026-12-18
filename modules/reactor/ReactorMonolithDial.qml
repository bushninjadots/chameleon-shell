pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import qs.services
import qs.components
import "../inkfx"
import "ReactorGeom.js" as G

// ReactorMonolithDial — the Arrival Monolith face of the Corner Reactor (layout.reactor.dial "monolith"): a smoked
// halo, the Inkform C-ring (InkOrb) that parts toward the pointer, a hairline progress ring with its knob on the same
// radius as ReactorDialHit's scrub ring, a beat ring, the art disc and a smoked-glass play/pause hub.
// Every moving part reads the host's clock and springs: nothing here runs a frame loop of its own.
Item {
    id: dial
    required property var host
    readonly property real r0: dial.host.r0
    readonly property real s: Math.round(dial.r0 * 1.42)
    width: dial.s * 2
    height: dial.s * 2
    x: dial.host.cx - dial.s + dial.host.leanX
    y: dial.host.cy - dial.s + dial.host.leanY
    scale: dial.host.rr / dial.r0
    Accessible.ignored: true
    // the C-ring parts toward the pointer and eases back (an animation, not another frame loop)
    property real _hoverStr: dial.host.dialHover ? 1.0 : 0.0
    Behavior on _hoverStr { NumberAnimation { duration: Theme.animMs(180); easing.type: Easing.OutCubic } }

    component Ring: Rectangle {
        property real r: 0
        x: dial.s - r
        y: dial.s - r
        width: r * 2
        height: r * 2
        radius: r
        color: "transparent"
        antialiasing: true
    }

    // smoked backing halo
    Ring {
        r: dial.r0 * 0.96
        color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.74)
        border.width: 1
        border.color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.14)
    }

    WallpaperTex { id: wallTex; wallpaperPath: dial.visible && dial.host.active && !Theme.reducedMotion ? WallpaperService.current : "" }
    InkOrb {
        coveredCenter: true
        listening: dial.host.active
        readonly property real k: Math.max(0.1, dial.r0 * 1.02 / 36.0)
        cx: dial.s; cy: dial.s
        orbR: dial.r0 * 1.02
        time: dial.host.clock
        wallTex: wallTex
        interactive: false
        useExternalPointer: true
        extMousePos: Qt.vector2d(48 + (dial.host.mouseX - dial.host.cx) / k, 48 + (dial.host.mouseY - dial.host.cy) / k)
        extMouseVel: Qt.vector2d((dial.host.mouseVX || 0) / 45.0 / k, (dial.host.mouseVY || 0) / 45.0 / k)
        extMouseStrength: dial._hoverStr
    }

    // progress: hairline track, quantised arc (0.25 deg steps: a few re-tessellations a second), crisp knob
    readonly property real sweep: Math.round(dial.host.prog * 1440) / 4
    Ring { r: dial.r0 * 0.74; border.width: 1; border.color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.14) }
    Shape {
        anchors.fill: parent
        visible: dial.sweep > 0
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: dial.host.progInk
            strokeWidth: 2.5
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            PathAngleArc { centerX: dial.s; centerY: dial.s; radiusX: dial.r0 * 0.74; radiusY: dial.r0 * 0.74; startAngle: -90; sweepAngle: dial.sweep }
        }
    }
    Rectangle {
        readonly property real a: dial.host.prog * Math.PI * 2 - Math.PI / 2
        width: 8; height: 8; radius: 4
        x: dial.s + Math.cos(a) * dial.r0 * 0.74 - 4
        y: dial.s + Math.sin(a) * dial.r0 * 0.74 - 4
        color: Theme.base
        border.width: 2
        border.color: dial.host.progInk
        antialiasing: true
    }

    // beat ring
    Ring {
        r: dial.r0 * 0.65
        border.width: 1 + dial.host.kick * 4
        border.color: dial.host.ink
        opacity: 0.18 + dial.host.kick * 0.55
    }

    ReactorDisc {
        host: dial.host
        r: dial.r0 * 0.60
        x: dial.s - width / 2
        y: dial.s - height / 2
        scale: 1 + dial.host.kick * 0.03 + 0.07 * dial.host.openKick - 0.05 * dial.host.swallow + (dial.host.dialHover ? 0.025 : 0)
    }

    // open kick ring, and the one rest pulse after the bar closes (as ReactorDial)
    Ring {
        visible: dial.host.openKick > 0.01
        r: dial.r0 * (1.28 + 0.23 * (1 - dial.host.openKick))
        border.width: 1
        border.color: dial.host.accent
        opacity: 0.6 * dial.host.openKick
    }
    Ring {
        visible: dial.host.ringK >= 0
        r: dial.r0 * (1.28 + Math.sin(Math.max(0, dial.host.ringK) * Math.PI * 0.8) * 0.2)
        border.width: 1
        border.color: dial.host.accent
        opacity: (1 - Math.max(0, dial.host.ringK)) * 0.5
    }

    // smoked-glass hub: play / pause + elapsed time
    Rectangle {
        id: hub
        readonly property real d: dial.r0 * 0.40
        width: hub.d; height: hub.d; radius: hub.d / 2
        x: dial.s - hub.d / 2
        y: dial.s - hub.d / 2
        color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.86)
        border.width: 1
        border.color: hubArea.containsMouse || hub.activeFocus ? Theme.signal : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.18)
        scale: hubArea.containsMouse ? 1.07 : 1
        Behavior on scale { NumberAnimation { duration: Theme.animMs(160); easing.type: Easing.OutCubic } }
        activeFocusOnTab: true
        Accessible.role: Accessible.Button
        Accessible.name: MprisService.playing ? qsTr("Pause") : qsTr("Play")
        Accessible.onPressAction: MprisService.togglePlay()
        Keys.onSpacePressed: MprisService.togglePlay()
        Keys.onReturnPressed: MprisService.togglePlay()
        Column {
            anchors.centerIn: parent
            spacing: 1
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: G.fmt(dial.host.pos)
                color: Theme.text
                font.family: Theme.fontMono
                font.pixelSize: Theme.sizeLg
                font.features: Theme.fontFeatures
            }
            ReactorGlyph {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 9; height: 9
                name: MprisService.playing ? "pause" : "play"
                color: dial.host.ink2
            }
        }
        MouseArea {
            id: hubArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: MprisService.togglePlay()
        }
    }
}
