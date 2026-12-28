pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import qs.services
import "RoomMath.js" as RM

// RoomPlace — one workspace's place in the dark room: its number, name and how many windows it has, set small under it, and
// a hairline outline when it is empty or a window would land there.
Item {
    id: place
    required property var ov                    // RoomOverview
    required property int wsId
    readonly property var ws: ov.wsList.find(w => w.id === wsId) || ({ id: wsId, name: "", isNew: false })
    readonly property int count: ov.countOn(wsId)
    readonly property var plane: ov.motion.rev >= 0 && ov.motion.planes[wsId] || [0, 0, 0, 0]
    readonly property bool front: ov.frontId === wsId
    readonly property bool target: ov.dropWs === wsId
    readonly property bool back: ov.planeBack(wsId)
    readonly property bool whole: target && !(ov.plan && ov.plan.hole)      // it takes the whole place, not a part of it (RoomDrop)
    readonly property bool outlined: whole && !ov.landing || count === 0
    readonly property real here: Math.max(0, 1 - 2.4 * ov.motion.n)
    function at(x, y) { return RM.project(plane, x * ov.width / 2, y * ov.height / 2, ov.width, ov.height) }
    anchors.fill: parent; z: -Math.round(plane[2]) - 61
    visible: here > 0.01 && ov.shown

    Item {                                     // a line never runs over the frame
        x: place.ov.hole.x0; y: place.ov.hole.y0; width: place.ov.hole.x1 - x; height: place.ov.hole.y1 - y
        clip: true
        Shape {
            id: edge
            x: -place.ov.hole.x0; y: -place.ov.hole.y0; width: place.width; height: place.height
            visible: place.outlined
            opacity: place.here * (place.whole ? 1 : place.ov.searching ? 0.12 : 0.5)
            preferredRendererType: Shape.CurveRenderer
            readonly property var c: place.outlined ? [place.at(-0.98, -0.96), place.at(0.98, -0.96), place.at(0.98, 0.96), place.at(-0.98, 0.96)] : null
            ShapePath {
                strokeColor: place.whole ? Theme.signal : Theme.textSecondary
                strokeWidth: place.whole ? 2 : 1
                fillColor: place.whole ? Qt.alpha(Theme.signal, 0.08) : Qt.alpha(Theme.base, 0.35)
                startX: edge.c ? edge.c[0].x : 0; startY: edge.c ? edge.c[0].y : 0
                PathLine { x: edge.c ? edge.c[1].x : 0; y: edge.c ? edge.c[1].y : 0 }
                PathLine { x: edge.c ? edge.c[2].x : 0; y: edge.c ? edge.c[2].y : 0 }
                PathLine { x: edge.c ? edge.c[3].x : 0; y: edge.c ? edge.c[3].y : 0 }
                PathLine { x: edge.c ? edge.c[0].x : 0; y: edge.c ? edge.c[0].y : 0 }
            }
        }
    }
    Row {
        readonly property var foot: RM.project(place.plane, Math.sin(place.plane[3]) * place.ov.width * 0.36, place.ov.height / 2, place.ov.width, place.ov.height)
        readonly property real room: place.ov.width / foot.d
        x: Math.round(foot.x - width / 2); y: Math.round(foot.y + (place.back ? 6 : 20))
        spacing: 8
        opacity: place.here * (1 - place.ov.motion.drift(place.wsId)) * (place.ov.searching ? 0 : place.front || place.target || place.ov.hoverWs === place.wsId ? 1 : 0.66)
        visible: opacity > 0.01
        Text { visible: !place.ws.isNew; text: place.wsId; color: place.front || place.target ? Theme.signal : Theme.text; font { family: Theme.fontDisplay; pixelSize: Theme.sizeLg; weight: Font.Bold } }
        Text {
            visible: text !== ""
            text: place.ws.isNew ? qsTr("New workspace") : place.ws.name !== String(place.wsId) ? place.ws.name : ""
            textFormat: Text.PlainText
            width: Math.min(implicitWidth, Math.max(60, parent.room - 90)); elide: Text.ElideRight
            color: place.target ? Theme.signal : Theme.text
            font { family: Theme.fontDisplay; pixelSize: Theme.sizeLg }
        }
        Text {
            visible: !place.ws.isNew && (!place.back || parent.room > 190)
            text: place.count === 0 ? qsTr("empty") : place.count === 1 ? qsTr("1 window") : qsTr("%1 windows").arg(place.count)
            color: Theme.textSecondary
            font { family: Theme.fontDisplay; pixelSize: Theme.sizeLg }
        }
    }
    Accessible.role: Accessible.Button
    Accessible.name: ws.isNew ? qsTr("New workspace") : qsTr("Workspace %1 %2, %3 windows").arg(wsId).arg(ws.name !== String(wsId) ? ws.name : "").arg(count)
    Accessible.onPressAction: ov.actions.visit(wsId)
}
