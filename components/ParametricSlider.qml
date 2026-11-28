import QtQuick
import qs.services

// ParametricSlider — Figma "Control/Tactical_Slider": label + vermilion value badge, segmented track,
// filled part vermilion (solid blocks, or diagonal stripes with `striped`), white pill thumb.
// Drag, click or scroll. Emits moved(value) continuously; the caller writes it wherever it belongs.
Item {
    id: root
    property string label: ""
    property real value: 0
    property real from: 0
    property real to: 1
    property real step: 0.01
    property string unit: "%"                     // shown in the badge
    property real displayScale: 100               // value*scale shown (percent); 1 for px/deg
    property bool striped: false
    property int segments: 40
    property bool rainbow: false                  // hue track (concept 03)
    property bool showHeader: label.length > 0
    signal moved(real value)

    readonly property real frac: to > from ? Math.max(0, Math.min(1, (value - from) / (to - from))) : 0
    implicitWidth: 120                            // a floor, not a size: rows stretch it (Layout.fillWidth)
    implicitHeight: (showHeader ? 15 : 0) + 10

    function setFromX(x) {
        const f = Math.max(0, Math.min(1, (x - track.x) / track.width))
        let v = from + f * (to - from)
        if (step > 0) v = Math.round(v / step) * step
        root.moved(Math.max(from, Math.min(to, v)))
    }

    Item {
        id: header
        visible: root.showHeader
        width: parent.width; height: 13
        Text {
            text: root.label.toUpperCase()
            color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold
            font.letterSpacing: 0.8; anchors.verticalCenter: parent.verticalCenter
        }
        Rectangle {
            anchors.right: parent.right; height: 13; width: badge.implicitWidth + 8
            color: "transparent"; border.width: 1; border.color: Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.6)
            Text {
                id: badge; anchors.centerIn: parent
                text: Math.round(root.value * root.displayScale) + root.unit
                color: Theme.signal; font.family: Theme.font; font.features: Theme.fontFeatures
                font.pixelSize: Theme.sizeXs; font.weight: Font.Bold
            }
        }
    }

    Item {
        id: track
        y: root.showHeader ? 17 : 2
        width: parent.width; height: 6
        Rectangle { anchors.fill: parent; color: Theme.base; border.width: 1; border.color: Theme.hairline }
        // segments
        Rectangle {
            visible: root.rainbow
            x: 1; y: 1; width: parent.width - 2; height: parent.height - 2
            gradient: Gradient { orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: Theme.hueColors[0] } GradientStop { position: 0.17; color: Theme.hueColors[1] }
                GradientStop { position: 0.33; color: Theme.hueColors[2] } GradientStop { position: 0.5; color: Theme.hueColors[3] }
                GradientStop { position: 0.67; color: Theme.hueColors[4] } GradientStop { position: 0.83; color: Theme.hueColors[5] }
                GradientStop { position: 1.0; color: Theme.hueColors[6] } }
        }
        Row {
            id: segs
            visible: !root.striped && !root.rainbow
            x: 1; y: 1; width: parent.width - 2; height: parent.height - 2
            spacing: 1
            readonly property real segW: root.segments > 0 ? (width - (root.segments - 1) * spacing) / root.segments : 0
            Repeater {
                model: root.segments
                Rectangle {
                    required property int index
                    width: segs.segW; height: segs.height
                    color: (index + 0.5) / root.segments <= root.frac ? Theme.signal : Theme.elevated
                }
            }
        }
        // striped fill (Tactical Island look)
        Item {
            visible: root.striped
            x: 1; y: 1; width: parent.width - 2; height: parent.height - 2
            clip: true
            Rectangle { anchors.fill: parent; color: Theme.elevated }
            HazardBar {
                width: parent.width * root.frac; height: parent.height
                variant: "signal"; stripeWidth: 3; stripeGap: 3
            }
        }
        // thumb
        Rectangle {
            x: Math.max(0, Math.min(track.width - width, track.width * root.frac - width / 2))
            y: -3; width: 3; height: 12; radius: 0
            color: Theme.text; border.width: 1; border.color: Theme.base
        }
    }
    MouseArea {
        anchors.fill: track; anchors.margins: -6
        cursorShape: Qt.PointingHandCursor
        onPressed: e => root.setFromX(e.x + track.x - 6)
        onPositionChanged: e => { if (pressed) root.setFromX(e.x + track.x - 6) }
    }
    WheelHandler {
        onWheel: e => root.moved(Math.max(root.from, Math.min(root.to, root.value + (e.angleDelta.y > 0 ? 1 : -1) * Math.max(root.step, (root.to - root.from) / 50))))
    }
}
