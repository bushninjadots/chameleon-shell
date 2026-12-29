pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import qs.services
import qs.components
import qs.modules.launcher
import "RoomMath.js" as RM

// RoomSearch — type in the dark room: the Inkform ring forms around your word, the window it finds steps forward, and one
// thin line ties the two. More finds are listed under the ring (Up, Down, Enter).
Item {
    id: root
    required property var ov                    // RoomOverview
    readonly property alias input: field
    readonly property real cx: ov.width * 0.27
    readonly property real cy: ov.height * 0.44
    readonly property real r: Math.min(ov.width * 0.104, ov.height * 0.185)
    property real on: ov.searching ? 1 : 0
    Behavior on on { NumberAnimation { duration: Theme.animMs(220); easing.type: Easing.OutCubic } }

    // the picture of the ring rests a moment after the last key or move, like the launcher's
    property bool inking: false
    function wake() { if (ov.searching && Theme.motionSpeed > 0) { inking = true; rest.restart() } }
    Timer { id: rest; interval: 1600; onTriggered: root.inking = false }
    Connections { target: root.ov; function onQueryChanged() { root.wake() } function onPointerChanged() { root.wake() } function onSelIdxChanged() { root.wake() } }

    InkformGround { id: ground; anchors.fill: parent; active: root.on > 0 }
    Loader {
        anchors.fill: parent
        active: root.on > 0
        opacity: root.on
        layer.enabled: !root.inking && root.on === 1       // resting it is one picture: the numbers at the foot change every two seconds
        sourceComponent: InkformCanvas {
            advancing: root.inking
            ground: ground; clear: true
            query: root.ov.query; editCursor: field.cursorPosition; activeItem: null
            ringCx: root.cx; ringCy: root.cy; ringR: root.r
            wordX: field.x; wordY: field.y; wordH: field.height
            wordFontSize: Theme.sizeXl * 2; wordFontFamily: Theme.fontDisplay; wordReach: field.width / 2
            iconX: root.cx + root.r + 40; iconY: root.cy; iconSize: 2
            rowYs: []; rowStartX: root.ov.width * 0.6
            onMotionRequested: root.wake()
        }
    }
    TextInput {
        id: field
        x: Math.round(root.cx - width / 2); y: Math.round(root.cy - height / 2)
        width: Math.max(12, Math.min(root.ov.width * 0.40, contentWidth + 6)); height: Math.round(Theme.sizeXl * 3.4)
        verticalAlignment: TextInput.AlignVCenter
        opacity: root.on
        clip: true; focus: true
        cursorDelegate: Rectangle { width: 2; visible: root.ov.searching; color: Theme.signal }   // steady: a blinking one would draw the whole room twice a second
        color: Theme.text; selectionColor: Qt.alpha(Theme.signal, 0.3); selectedTextColor: Theme.text
        font { family: Theme.fontDisplay; pixelSize: Theme.sizeXl * 2; weight: Font.Medium }
        text: root.ov.query
        onTextEdited: root.ov.query = text.replace(/^\s+/, "")
        Keys.priority: Keys.BeforeItem
        Keys.onPressed: e => { if (root.ov.handleKey(e)) e.accepted = true }
        Accessible.role: Accessible.EditableText
        Accessible.name: qsTr("Search windows, workspaces and apps")
    }
    // typing replaced the binding above: follow the overview again when it clears the search
    Connections { target: root.ov; function onQueryChanged() { if (field.text !== root.ov.query) field.text = root.ov.query } }

    // ── what it found ──
    Column {
        id: list
        readonly property int from: RM.clamp(Math.min(root.ov.selIdx, root.ov.matches.length - 1) - 2, 0, Math.max(0, root.ov.matches.length - 5))
        x: root.cx - width / 2; y: root.cy + root.r + 32
        width: Math.round(Math.max(root.ov.width * 0.24, Math.min(360, root.ov.width * 0.42)))
        opacity: root.on
        visible: opacity > 0.01
        Repeater {
            model: root.ov.matches.slice(list.from, list.from + 5)
            Item {
                id: row
                required property var modelData
                required property int index
                readonly property bool sel: list.from + index === Math.min(root.ov.selIdx, root.ov.matches.length - 1)
                width: list.width; height: Math.round(Theme.sizeLg * 1.5 + Theme.sizeRead * 1.4 + 12)
                Rectangle { visible: row.sel; width: 2; height: parent.height - 12; y: 6; color: Theme.signal }
                Column {
                    x: 12; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 12; spacing: 1
                    Text { width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText; text: row.modelData.primary; color: row.sel || mouse.containsMouse ? Theme.text : Theme.textSecondary; font { family: Theme.fontDisplay; pixelSize: Theme.sizeLg } }
                    Text { width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText; text: row.modelData.secondary; color: Theme.textSecondary; font { family: Theme.font; pixelSize: Theme.sizeRead } }
                }
                MouseArea { id: mouse; anchors.fill: parent; enabled: root.ov.searching; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.ov.actions.take(row.modelData) }
                Accessible.role: Accessible.Button
                Accessible.name: row.modelData.primary + ", " + row.modelData.secondary
                Accessible.onPressAction: root.ov.actions.take(row.modelData)
            }
        }
        Text { visible: root.ov.searching && root.ov.matches.length === 0; width: parent.width; horizontalAlignment: Text.AlignHCenter; text: qsTr("Nothing here has that name"); color: Theme.textSecondary; font { family: Theme.fontDisplay; pixelSize: Theme.sizeLg } }
    }

    // ── the thread to the window, and its name with the letters underlined ──
    Item {
        id: tie
        anchors.fill: parent
        readonly property var win: root.ov.wins[root.ov.foundAddr] || null
        readonly property var p: root.ov.motion.rev >= 0 && win ? root.ov.motion.poses[root.ov.foundAddr] || null : null
        opacity: root.on
        visible: p !== null && opacity > 0.01
        function on(x, y) { return p ? RM.project([p[0], p[1], p[2] + p[6], p[3]], p[4] + x * p[7] / 2, p[5] + y * p[8] / 2, root.ov.width, root.ov.height) : ({ x: 0, y: 0 }) }
        readonly property var foot: on(-1, 1)
        readonly property var side: on(-1, 2 * (root.cy - root.ov.height / 2) / Math.max(1, root.ov.height) * 0.4)
        readonly property var hit: win ? RM.found(win.title, root.ov.query) : null
        Shape {
            anchors.fill: parent; preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: Theme.signal; strokeWidth: 1.2; fillColor: "transparent"
                startX: root.cx + root.r * 1.14; startY: root.cy
                PathLine { x: Math.max(root.cx + root.r * 1.14, tie.side.x - 40); y: root.cy }
                PathLine { x: tie.side.x; y: tie.side.y }
            }
        }
        Text {
            id: title
            x: tie.foot.x; y: tie.foot.y + 12
            width: Math.min(implicitWidth, root.ov.width - x - 40); elide: Text.ElideRight
            textFormat: Text.PlainText
            text: tie.win ? tie.win.title : ""
            color: Theme.text
            font { family: Theme.fontDisplay; pixelSize: Theme.sizeXl }
        }
        TextMetrics { id: lead; font: title.font; text: tie.hit ? title.text.slice(0, tie.hit[0]) : "" }
        TextMetrics { id: word; font: title.font; text: tie.hit ? title.text.slice(tie.hit[0], tie.hit[0] + tie.hit[1]) : "" }
        Rectangle { visible: tie.hit !== null && x + width <= title.x + title.width; x: title.x + lead.advanceWidth; y: title.y + title.height + 1; width: word.advanceWidth; height: 2; color: Theme.signal }
    }
    // an app or an action has no window to bring forward: its own sign stands there
    AppIcon {
        readonly property bool app: root.ov.match !== null && root.ov.match.kind === "app"
        x: root.ov.width * 0.66; y: root.cy - height / 2
        size: 128
        appId: app ? root.ov.match.appId : ""
        opacity: app ? root.on : 0
        visible: opacity > 0.01
    }
}
