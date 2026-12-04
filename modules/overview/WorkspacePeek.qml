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
            anchors.fill: parent
            tr: 8; bl: 3
            fill: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.92)
            stroke: Theme.hairline
        }
        Column {
            id: col
            x: 8; y: 8
            width: inner.width - 16
            spacing: 7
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
                    text: (OM.wsName({ id: peek.wsId, name: "" }, peek.clients) + " · "
                           + (peek.count ? peek.count + (peek.count > 1 ? " windows" : " window") : "empty")).toUpperCase()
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
