import QtQuick
import QtQuick.Shapes
import qs.services

// RelayCard — the holographic detail card a readout projects on hover (sandbox .rl-card): translucent surface,
// accent top edge, corner ticks, faint scanlines; its content scans in top-down when the card changes.
Item {
    id: root

    required property var host
    readonly property bool shown: host.cardKey !== ""
    property string key: ""
    property real scanP: 1

    readonly property real slide: host.atBottom || host.atRight ? 6 : -6   // rests 6 px toward the bar while hidden
    x: host.cardX
    y: host.vertical ? Math.max(0, Math.min(host.height - height, host.cardY - height / 2))
       : host.atBottom ? host.cardY - height : host.cardY
    width: host.cardW
    height: body.implicitHeight + 28
    opacity: shown ? 1 : 0
    visible: opacity > 0
    transform: Translate {
        x: root.host.vertical && !root.shown ? root.slide : 0
        y: !root.host.vertical && !root.shown ? root.slide : 0
        Behavior on x { NumberAnimation { duration: Theme.animMs(220); easing.type: Easing.OutCubic } }
        Behavior on y { NumberAnimation { duration: Theme.animMs(220); easing.type: Easing.OutCubic } }
    }
    Behavior on opacity { NumberAnimation { duration: Theme.animMs(220); easing.type: Easing.OutCubic } }
    Behavior on x { enabled: root.opacity > 0.05 && !root.host.vertical; NumberAnimation { duration: Theme.animMs(220); easing.type: Easing.OutCubic } }
    Behavior on y { enabled: root.opacity > 0.05 && root.host.vertical; NumberAnimation { duration: Theme.animMs(220); easing.type: Easing.OutCubic } }

    Connections {
        target: root.host
        function onCardKeyChanged() {
            if (!root.host.cardKey || root.host.cardKey === root.key) return
            root.key = root.host.cardKey
            if (Theme.animMs(550) > 0) scan.restart()
        }
    }
    NumberAnimation { id: scan; target: root; property: "scanP"; from: 0; to: 1; duration: Theme.animMs(550); easing.type: Easing.OutCubic }

    HoverHandler { onHoveredChanged: hovered ? root.host.keepCard() : root.host.hideCard() }

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0; color: root.host.a(Theme.surface, 0.9) }
            GradientStop { position: 1; color: root.host.a(Theme.surface, 0.76) }
        }
    }
    Rectangle { width: parent.width; height: 2; color: Theme.signal }
    Shape {                                           // scanlines + corner ticks
        anchors.fill: parent
        ShapePath {
            strokeColor: root.host.a(Theme.nominal, 0.05)
            strokeWidth: 1
            fillColor: "transparent"
            PathSvg {
                path: {
                    let d = ""
                    for (let y = 3.5; y < root.height; y += 4) d += "M0 " + y + "H" + root.width
                    return d
                }
            }
        }
        ShapePath {
            strokeColor: root.host.a(Theme.text, 0.6)
            strokeWidth: 1
            fillColor: "transparent"
            PathSvg {
                path: {
                    const w = root.width - 0.5, h = root.height - 0.5
                    return "M0.5 6V-1.5M" + w + " 6V-1.5M0.5 " + (h - 7) + "V" + h + "H8M" + w + " " + (h - 7) + "V" + h + "H" + (w - 7.5)
                }
            }
        }
    }

    Item {                                            // top-down scan reveal, transform-only
        x: 16; y: 14
        width: body.width; height: body.implicitHeight
        clip: scan.running
        transform: Translate { y: (root.scanP - 1) * body.implicitHeight }
        RelayCardBody {
            id: body
            host: root.host
            key: root.key
            width: root.width - 32
            transform: Translate { y: (1 - root.scanP) * body.implicitHeight }
        }
    }
}
