pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "OverviewMath.js" as OM

// WorkspacePeek — hover peek of one workspace from the bar (sandbox .ws-peek): a 200 px miniature with "NN NAME · n
// windows", sliding on a spring from pill to pill while the pointer moves along the workspace buttons. Host it in a
// PopupWindow anchored under the bar's workspaces module; set wsId + targetX/targetY, toggle shown.
Item {
    id: peek
    property bool shown: false
    property int wsId: -1
    property real targetX: 0
    property real targetY: 0
    property var clients: []
    property var screenRect: ({ x: 0, y: 0, w: 1920, h: 1080 })
    property var reserved: [0, 0, 0, 0]
    property string wallpaper: ""
    property bool fromBelow: false                // bar at the bottom: grows upwards
    readonly property int count: OM.windowsOn(peek.clients, peek.wsId).length
    readonly property string wsLabel: OM.wsName({ id: peek.wsId, name: "" }, peek.clients)
    // no suffix when there is nothing to count ("EMPTY · EMPTY" was the bug), and the counts are translatable
    readonly property string countLabel: peek.count > 0
        ? (peek.count === 1 ? qsTr("1 window") : qsTr("%1 windows").arg(peek.count))
        : (peek.wsLabel === "empty" ? "" : qsTr("empty"))
    property bool borderless: false
    property real chamfer: 8
    property real chamferBl: 3
    property real cornerRadius: 0
    property color borderColor: Theme.hairline
    property real borderWidth: 1
    property bool borderDashed: false
    property real bgOpacity: 0.92
    readonly property color bgColor: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, bgOpacity)
    property bool _placed: false

    onTargetXChanged: peek._move()
    onTargetYChanged: peek._move()
    onShownChanged: { if (!peek.shown) peek._placed = false; else peek._move() }
    function _move() {
        if (!peek.shown) return
        if (!peek._placed) { px.snap(peek.targetX); py.snap(peek.targetY); peek._placed = true }
        else { px.set(peek.targetX); py.set(peek.targetY) }
    }
    SpringValue { id: px; k: 1.1; enabled: peek.visible }
    SpringValue { id: py; k: 1.1; enabled: peek.visible }

    width: 216
    height: inner.height
    x: px.value
    y: py.value
    visible: opacity > 0
    opacity: peek.shown ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: Theme.animMs(120); easing.type: Easing.OutCubic } }

    Item {
        id: inner
        width: peek.width
        height: col.height + 16
        transform: [
            Translate { y: peek.shown ? 0 : (peek.fromBelow ? 6 : -6); Behavior on y { NumberAnimation { duration: Theme.animMs(220); easing.type: Easing.OutCubic } } },
            Scale { origin.x: inner.width / 2; origin.y: peek.fromBelow ? inner.height : 0; xScale: peek.shown ? 1 : 0.97; yScale: xScale
                    Behavior on xScale { NumberAnimation { duration: Theme.animMs(220); easing.type: Easing.OutCubic } } }
        ]
        CutShape {
            visible: !peek.borderless && peek.chamfer > 0
            anchors.fill: parent
            tl: peek.chamferBl === 3 && peek.chamfer === 8 ? 0 : peek.chamfer
            tr: peek.chamfer
            br: peek.chamferBl === 3 && peek.chamfer === 8 ? 0 : peek.chamfer
            bl: peek.chamferBl
            fill: peek.bgColor
            stroke: peek.borderColor
            strokeWidth: peek.borderWidth
            dashed: peek.borderDashed
        }
        Rectangle {
            visible: peek.borderless || peek.chamfer <= 0
            anchors.fill: parent
            radius: peek.borderless ? 0 : peek.cornerRadius
            color: peek.bgColor
            border.width: peek.borderless ? 0 : peek.borderWidth
            border.color: peek.borderless ? "transparent" : peek.borderColor
        }
        Column {
            id: col
            x: 8; y: 8
            width: inner.width - 16
            spacing: 6
            WorkspaceMini {
                width: col.width
                wsId: peek.wsId
                clients: peek.clients
                screenRect: peek.screenRect
                reserved: peek.reserved
                wallpaper: peek.wallpaper
            }
            Row {
                spacing: 8
                Text {
                    id: n
                    text: OM.pad2(Math.max(0, peek.wsId))
                    color: Theme.signal
                    font.family: Theme.fontMono
                    font.pixelSize: Theme.sizeMd
                    font.weight: Font.DemiBold
                }
                Text {
                    anchors.baseline: n.baseline
                    text: (peek.wsLabel + (peek.countLabel ? " · " + peek.countLabel : "")).toUpperCase()
                    textFormat: Text.PlainText
                    color: Theme.textSecondary
                    font.family: Theme.font
                    font.pixelSize: Theme.sizeSm
                    font.letterSpacing: 1
                }
            }
        }
    }
}
