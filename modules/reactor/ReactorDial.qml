pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import qs.services
import "ReactorGeom.js" as G

// ReactorDial — the collapsed reactor (sandbox .rx-core): dashed orbit, a 3-segment ring and a 6-dash ring that shrink
// and fan out as it unwinds, a 72-tick ring, the orbiting caption and satellite (ReactorOrbit), the track progress ring
// with its knob, a beat ring on the low bins, the spinning art disc (ReactorDisc) and the play-time hub.
// Rings are rotated Items (GPU transforms); geometry only re-tessellates while the unwind changes it.
Item {
    id: dial
    required property var host
    readonly property real r0: dial.host.r0
    readonly property real s: Math.round(dial.r0 * 1.42)
    readonly property real e: Math.min(1, dial.host.e)
    width: dial.s * 2
    height: dial.s * 2
    x: dial.host.cx - dial.s + dial.host.leanX          // hover leans the dial 3 % toward the pointer
    y: dial.host.cy - dial.s + dial.host.leanY
    scale: dial.host.rr / dial.r0
    Accessible.ignored: true

    component Arc: Shape {
        id: arc
        property real radius: 0
        property real start: 0
        property real sweep: 0
        property color ink: Theme.text
        property real stroke: 1
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: arc.ink
            strokeWidth: arc.stroke
            fillColor: "transparent"
            capStyle: ShapePath.FlatCap
            PathAngleArc { centerX: dial.s; centerY: dial.s; radiusX: arc.radius; radiusY: arc.radius; startAngle: arc.start; sweepAngle: arc.sweep }
        }
    }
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

    // orbit (static, dashed)
    Shape {
        anchors.fill: parent
        ShapePath {
            strokeColor: dial.host.dim
            strokeWidth: 1
            fillColor: "transparent"
            strokeStyle: ShapePath.DashLine
            dashPattern: [2, 6]
            PathAngleArc { centerX: dial.s; centerY: dial.s; radiusX: dial.r0 * 1.24; radiusY: dial.r0 * 1.24; startAngle: 0; sweepAngle: 360 }
        }
    }

    // segment rings: thick 3-segment ring + thin 6-dash ring, one rotating group
    Item {
        id: segGroup
        anchors.fill: parent
        rotation: dial.host.rotS
        readonly property real segSweep: 360 * (0.2 - 0.15 * dial.e)
        readonly property real dashSweep: 60 * (0.04 + 0.1 * dial.e) / 0.165
        readonly property real segStroke: dial.host.segW + (dial.host.segWOpen - dial.host.segW) * dial.e
        Repeater {
            model: dial.host.glow ? 3 : 0
            Arc {
                required property int index
                radius: dial.r0 * 0.98; start: index * 120; sweep: segGroup.segSweep
                stroke: segGroup.segStroke + 6; ink: Qt.rgba(dial.host.ink.r, dial.host.ink.g, dial.host.ink.b, 0.18)
            }
        }
        Repeater {
            model: 3
            Arc {
                required property int index
                radius: dial.r0 * 0.98; start: index * 120; sweep: segGroup.segSweep
                stroke: segGroup.segStroke; ink: dial.host.ink; opacity: 0.85
            }
        }
        Repeater {
            model: 6
            Arc {
                required property int index
                radius: dial.r0 * 1.06; start: index * 60; sweep: segGroup.dashSweep
                stroke: 2; ink: dial.host.ink2; opacity: 0.8
            }
        }
    }

    // tick ring
    Shape {
        anchors.fill: parent
        rotation: dial.host.rotT
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.45)
            strokeWidth: 1
            fillColor: "transparent"
            PathSvg { path: G.tickRing(dial.s, dial.r0 * 0.9, 72, 3, 6, 8) }
        }
    }

    ReactorOrbit { anchors.fill: parent; host: dial.host; c: dial.s }

    // progress ring + knob (sweep quantised to 0.25 deg: a few re-tessellations a second, not one per frame)
    Ring { r: dial.r0 * 0.74; border.width: 3; border.color: dial.host.dim }
    readonly property real sweep: Math.round(dial.host.prog * 1440) / 4
    Arc {
        visible: dial.host.glow && dial.sweep > 0
        radius: dial.r0 * 0.74; start: -90; sweep: dial.sweep; stroke: 8
        ink: Qt.rgba(dial.host.progInk.r, dial.host.progInk.g, dial.host.progInk.b, 0.2)
    }
    Arc { visible: dial.sweep > 0; radius: dial.r0 * 0.74; start: -90; sweep: dial.sweep; stroke: 3; ink: dial.host.progInk }
    Rectangle {
        readonly property real a: dial.host.prog * Math.PI * 2 - Math.PI / 2
        width: 10; height: 10; radius: 5
        x: dial.s + Math.cos(a) * dial.r0 * 0.74 - 5
        y: dial.s + Math.sin(a) * dial.r0 * 0.74 - 5
        color: Theme.base
        border.width: 2
        border.color: dial.host.progInk
        antialiasing: true
    }

    // beat ring
    Ring {
        r: dial.r0 * 0.63
        border.width: 1 + dial.host.kick * 5
        border.color: dial.host.ink
        opacity: 0.25 + dial.host.kick * 0.7
    }

    // crosshair bars
    Item {
        anchors.fill: parent
        rotation: -dial.host.rotS * 0.5
        Repeater {
            model: [-1, 1]
            Rectangle {
                required property int modelData
                width: dial.r0 * 0.4; height: 1.5
                x: dial.s - width / 2
                y: dial.s + modelData * dial.r0 * 0.68
                color: dial.host.ink
                opacity: 0.7
            }
        }
    }

    ReactorDisc {
        host: dial.host
        r: dial.r0 * 0.58
        x: dial.s - width / 2
        y: dial.s - height / 2
        // beat pulse, the open kick spreads it, the close swallows it, hover lifts it a little
        scale: 1 + dial.host.kick * 0.035 + 0.08 * dial.host.openKick - 0.06 * dial.host.swallow + (dial.host.dialHover ? 0.03 : 0)
    }

    // open kick: a ring that expands from 1.28 to 1.51 r0 and fades; rest: one outBack-like pulse after the bar closes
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

    // hub: play / pause + elapsed time
    Rectangle {
        id: hub
        readonly property real d: dial.r0 * 0.36
        width: hub.d; height: hub.d; radius: hub.d / 2
        x: dial.s - hub.d / 2
        y: dial.s - hub.d / 2
        color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.88)
        border.width: 1
        border.color: hubArea.containsMouse || hub.activeFocus ? dial.host.ink2 : Qt.rgba(dial.host.ink.r, dial.host.ink.g, dial.host.ink.b, 0.55)
        scale: hubArea.containsMouse ? 1.08 : 1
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
