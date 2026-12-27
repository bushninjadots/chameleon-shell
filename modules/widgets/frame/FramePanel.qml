pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import ".."
import "../../../services/frame/FrameRoom.js" as FrameRoom

// FramePanel — one widget that hangs from the screen frame: its content, cut off at the bay the frame draws for it. The content
// keeps the size it will have; it comes out of the frame with the bay's far side and goes back in with it.
Item {
    id: panel
    required property var widget                 // the saved widget
    required property var drawn                  // FrameRoom's { edge, at, len, deep, ink, spot }, or null
    required property var opening
    required property string outputName
    required property color ground
    required property bool kept                  // stay loaded while nothing shows (a visualiser listens for music that way)
    readonly property bool dormant: frame.dormant
    readonly property bool shown: drawn !== null && drawn.deep > 1
    readonly property var box: drawn ? FrameRoom.drawnRect(opening, drawn) : ({ x: 0, y: 0, w: 0, h: 0 })
    readonly property var spot: drawn ? drawn.spot : ({ w: widget.w, h: widget.h, style: widget.style })
    readonly property string edge: drawn ? drawn.edge : "top"

    x: box.x; y: box.y; width: box.w; height: box.h
    visible: shown || kept
    enabled: shown && drawn.ink > 0.9
    clip: true

    Item {
        anchors.fill: parent
        opacity: panel.drawn ? panel.drawn.ink : 0
        WidgetFrame {
            id: frame
            hung: true
            edge: panel.spot.edge ?? ""
            ground: panel.ground
            widgetData: Object.assign({}, panel.widget, { w: panel.spot.w, h: panel.spot.h, style: panel.spot.style })
            outputName: panel.outputName
            bounds: ({ x: 0, y: 0, w: 1920, h: 1080 })
            siblings: []
            editing: false
            x: panel.edge === "left" ? panel.width - width : panel.edge === "right" ? 0 : (panel.width - width) / 2
            y: panel.edge === "top" ? panel.height - height : panel.edge === "bottom" ? 0 : (panel.height - height) / 2
            width: panel.spot.w; height: panel.spot.h
        }
    }
}
