pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "DotMatrix.js" as DM

// DotMatrixText — 5x7 dot-matrix readout (pen.dev sandbox dotmatrix.js, Overcast Relay desk clock). Each dot is a
// small rectangle in a Repeater (GPU scene graph, no Canvas). The Repeater is keyed by the dot count, so a ticking
// clock ("12:34" → "12:35") only recolours its dots instead of rebuilding them.
Item {
    id: root

    property string text: ""
    property real dot: 3                         // dot diameter (px)
    property real gap: 1.6                       // space between dots (px)
    property bool ghost: true                    // draw unlit cells as faint ghost dots
    property bool round: true                    // round dots (false = square pixels)
    property color onColor: Theme.text
    property color offColor: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.07)
    property color sepColor: Theme.signal        // the lit dots of ":"

    readonly property var grid: DM.layout(root.text, root.dot, root.gap, root.ghost)

    implicitWidth: grid.w
    implicitHeight: grid.h

    Accessible.role: Accessible.StaticText
    Accessible.name: root.text

    Repeater {
        model: root.grid.dots.length
        delegate: Rectangle {
            required property int index
            readonly property var cell: root.grid.dots[index] || ({ x: 0, y: 0, on: false, sep: false })
            x: cell.x
            y: cell.y
            width: root.dot
            height: root.dot
            radius: root.round ? root.dot / 2 : 0
            color: !cell.on ? root.offColor : cell.sep ? root.sepColor : root.onColor
        }
    }
}
