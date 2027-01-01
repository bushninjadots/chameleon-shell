pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import qs.services
import "Collage.js" as C

// CollageStage — the collage as it will look. Click a picture to pick it, drag it to choose which part shows, scroll to
// enlarge it, double-click to let the tool choose again.
Item {
    id: root
    readonly property var studio: WallpaperStudioService
    readonly property var collage: studio.collage
    property var held: null                  // the panel being moved, with its new place; drawn here until the draft has caught up
    property int over: -1                    // index in collage.panels
    readonly property int pickedPanel: collage.panels.findIndex(p => p.image === collage.picked && collage.shown[p.image] === collage.queue[p.image])
    activeFocusOnTab: collage.path !== ""
    Accessible.role: Accessible.Graphic
    Accessible.name: qsTr("Collage preview")
    Accessible.description: qsTr("Page Up and Page Down pick a picture, the arrow keys move it, plus and minus change its size, 0 puts it back.")

    function pick(i) { if (i >= 0) collage.picked = collage.panels[i].image }
    function nudge(panel, dx, dy, by) {
        if (!panel) return
        held = C.shift(held && held.image === panel.image ? held : panel, dx, dy, by)
        settle.restart()
    }
    function commit() {
        settle.stop()
        if (held && collage.shown[held.image] === collage.queue[held.image]) collage.place(collage.shown[held.image], { x: held.x, y: held.y, zoom: held.zoom })
        else held = null
    }
    Timer { id: settle; interval: 260; onTriggered: root.commit() }
    Connections {
        target: root.collage
        function onQueueChanged() { root.held = null; settle.stop() }
        function onModeChanged() { root.held = null; settle.stop() }
    }
    Keys.onPressed: event => {
        const now = held || collage.panels[pickedPanel], step = event.modifiers & Qt.ShiftModifier ? 0.05 : 0.01, n = collage.queue.length
        switch (event.key) {
        case Qt.Key_PageUp: collage.picked = (collage.picked + n - 1) % n; break
        case Qt.Key_PageDown: collage.picked = (collage.picked + 1) % n; break
        case Qt.Key_Left: nudge(now, -step, 0, 1); break
        case Qt.Key_Right: nudge(now, step, 0, 1); break
        case Qt.Key_Up: nudge(now, 0, -step, 1); break
        case Qt.Key_Down: nudge(now, 0, step, 1); break
        case Qt.Key_Plus:
        case Qt.Key_Equal: nudge(now, 0, 0, 1.1); break
        case Qt.Key_Minus: nudge(now, 0, 0, 1 / 1.1); break
        case Qt.Key_0: if (now) collage.place(collage.queue[now.image], null); break
        default: return
        }
        event.accepted = true
    }

    component Outline: Shape {
        id: outline
        property int panel: -1
        property color tone: Theme.text
        property real thick: 1
        readonly property var points: panel >= 0 && panel < root.collage.panels.length ? root.collage.panels[panel].points : []
        anchors.fill: parent
        visible: points.length > 0
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: outline.tone; strokeWidth: outline.thick; fillColor: "transparent"; joinStyle: ShapePath.MiterJoin
            PathPolyline { path: outline.points.length ? outline.points.concat([outline.points[0]]).map(p => Qt.point(p[0] * sheet.width, p[1] * sheet.height)) : [] }
        }
    }

    Item {
        id: sheet
        readonly property real fit: Math.min(root.width / root.collage.shape, root.height)
        width: Math.round(fit * root.collage.shape); height: Math.round(fit)
        anchors.centerIn: parent
        clip: true

        Image {
            id: draft
            anchors.fill: parent
            source: root.collage.path ? root.studio.imageUrl(root.collage.path) + "?v=" + root.collage.rev : ""
            retainWhileLoading: true
            asynchronous: true
            cache: false
            onStatusChanged: if (status === Image.Ready && !settle.running && !hand.pressed && !root.collage.running) root.held = null
        }
        // the picture in the hand, at once and without the tool: only drawn while it moves
        Canvas {
            id: live
            readonly property var held: root.held
            readonly property string picture: held ? root.studio.imageUrl(held.small) : ""
            anchors.fill: parent
            visible: Boolean(held)
            onPictureChanged: if (picture) loadImage(picture)
            onImageLoaded: requestPaint()
            onHeldChanged: requestPaint()
            onPaint: {
                const g = getContext("2d")
                g.reset()
                if (!held || !isImageLoaded(picture)) return
                const at = C.spread(held)
                g.beginPath()
                held.points.forEach((p, i) => i ? g.lineTo(p[0] * width, p[1] * height) : g.moveTo(p[0] * width, p[1] * height))
                g.closePath(); g.clip()
                g.drawImage(picture, at.x * width, at.y * height, at.w * width, at.h * height)
            }
        }
        Outline { panel: root.over; tone: Theme.text; visible: points.length > 0 && root.over !== root.pickedPanel }
        Outline { panel: root.pickedPanel; tone: Theme.signal; thick: 2 }

        MouseArea {
            id: hand
            property real lastX: 0
            property real lastY: 0
            property bool moved: false
            anchors.fill: parent
            enabled: root.collage.panels.length > 0
            hoverEnabled: true
            preventStealing: true
            cursorShape: pressed && moved ? Qt.ClosedHandCursor : root.over >= 0 ? Qt.OpenHandCursor : Qt.ArrowCursor
            onPositionChanged: event => {
                if (!pressed) { root.over = C.panelAt(root.collage.panels, event.x / width, event.y / height); return }
                if (root.over < 0 || (!moved && Math.abs(event.x - lastX) + Math.abs(event.y - lastY) < 4)) return
                moved = true
                root.nudge(root.collage.panels[root.over], (event.x - lastX) / width, (event.y - lastY) / height, 1)
                settle.stop()
                lastX = event.x; lastY = event.y
            }
            onPressed: event => {
                root.forceActiveFocus()
                root.over = C.panelAt(root.collage.panels, event.x / width, event.y / height)
                root.pick(root.over)
                lastX = event.x; lastY = event.y; moved = false
            }
            onReleased: if (moved) root.commit()
            onCanceled: root.held = null
            onExited: if (!pressed) root.over = -1
            onDoubleClicked: if (root.over >= 0) root.collage.place(root.collage.queue[root.collage.panels[root.over].image], null)
            onWheel: event => {
                root.over = C.panelAt(root.collage.panels, event.x / width, event.y / height)
                if (root.over < 0) return
                root.pick(root.over)
                root.nudge(root.collage.panels[root.over], 0, 0, Math.pow(1.0012, event.angleDelta.y || event.pixelDelta.y * 3))
            }
        }
    }
    Rectangle { x: root.collage.ready ? sheet.x - 1 : 0; y: root.collage.ready ? sheet.y - 1 : 0; radius: root.collage.ready ? 0 : Theme.corner(6)
        width: root.collage.ready ? sheet.width + 2 : root.width; height: root.collage.ready ? sheet.height + 2 : root.height; color: "transparent"; border.width: 1; border.color: root.activeFocus ? Theme.signal : Theme.hairline }

    Text {
        anchors { centerIn: parent }
        width: parent.width - 24
        visible: text !== ""
        horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; textFormat: Text.PlainText
        text: !root.collage.ready ? (root.collage.queue.length ? qsTr("Add one more to see it here") : qsTr("Press + on two pictures, or drop some here"))
            : root.collage.path ? "" : root.collage.running ? qsTr("Making the preview…") : ""
        color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: Theme.sizeRead
    }
}
