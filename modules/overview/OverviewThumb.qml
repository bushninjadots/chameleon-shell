pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "OverviewMath.js" as OM

// OverviewThumb — one workspace in the strip (sandbox .sw-th): cut-corner card (thumb token c(0, 8, 0, 3)), the live
// miniature, caption "NN NAME count", a diamond under the active workspace; lifts and lights up as a drop target.
Item {
    id: th
    required property var slot          // { id, name, fresh }
    required property int index
    property var host: null             // OverviewContent: clients, screen, wallpaper, selection, drag state
    property real reveal: 1             // 0..1 staggered open progress
    readonly property int wsId: th.slot.id
    readonly property bool active: th.host && th.wsId === th.host.activeId
    readonly property bool selected: th.host && th.index === th.host.selected
    readonly property bool drop: th.host && th.host.dropWs === th.wsId
    readonly property int count: th.host ? OM.windowsOn(th.host.clients, th.wsId).length : 0

    width: th.host ? th.host.thumbW : 120
    height: col.height + 12
    opacity: th.reveal
    transform: [
        Translate { y: 18 * (1 - th.reveal) + (th.drop ? -6 : 0); Behavior on y { enabled: th.reveal >= 1; NumberAnimation { duration: Theme.animMs(140); easing.type: Easing.OutCubic } } },
        Scale { origin.x: th.width / 2; origin.y: th.height / 2; xScale: th.drop ? 1.04 : 1; yScale: xScale
                Behavior on xScale { NumberAnimation { duration: Theme.animMs(140); easing.type: Easing.OutCubic } } }
    ]

    CutShape {
        anchors.fill: parent
        tr: 8; bl: 3
        fill: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.86)
        stroke: th.drop ? Theme.signal : Theme.hairline
        strokeWidth: th.drop ? 2 : 1
    }
    Column {
        id: col
        x: 6; y: 6
        width: th.width - 12
        spacing: Theme.spaceSm
        WorkspaceMini {
            width: col.width
            opacity: 0.92
            wsId: th.wsId
            clients: th.host ? th.host.clients : []
            screenRect: th.host ? th.host.screenRect : ({ x: 0, y: 0, w: 1920, h: 1080 })
            reserved: th.host ? th.host.reserved : [0, 0, 0, 0]
            wallpaper: th.host ? th.host.wallpaper : ""
            focusedAddress: th.host ? th.host.focusedAddress : ""
            liftedAddress: th.host ? th.host.dragAddr : ""
            capture: th.host && th.host.live && th.host.shown ? 1 : 0
        }
        Row {
            width: col.width
            spacing: Theme.spaceSm
            Text {
                id: num
                text: OM.pad2(th.wsId)
                color: th.active ? Theme.signalInk : Theme.text
                font.family: Theme.fontMono
                font.features: Theme.fontFeatures
                font.pixelSize: Theme.sizeMd
                font.weight: Font.DemiBold
            }
            Text {
                width: col.width - num.width - cnt.width - 12
                anchors.baseline: num.baseline
                text: th.host ? OM.wsName(th.slot, th.host.clients).toUpperCase() : ""
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: Theme.textSecondary
                font.family: Theme.font
                font.pixelSize: Theme.sizeSm
                font.letterSpacing: 1
            }
            Text {
                id: cnt
                anchors.baseline: num.baseline
                text: th.count ? String(th.count) : ""
                color: Theme.textSecondary
                font.family: Theme.fontMono
                font.features: Theme.fontFeatures
                font.pixelSize: Theme.sizeSm
            }
        }
    }
    Rectangle {
        visible: th.active
        width: 4; height: 4
        rotation: 45
        color: Theme.signal
        anchors { horizontalCenter: parent.horizontalCenter; top: parent.bottom; topMargin: Theme.spaceSm }
    }
    MouseArea {
        id: hit
        anchors.fill: parent
        z: -1
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onEntered: if (th.host) th.host.hoverThumb(th.index)
        onClicked: if (th.host) th.host.go(th.wsId)
    }
    Accessible.role: Accessible.Button
    Accessible.name: qsTr("Workspace ") + th.wsId + (th.active ? qsTr(", current") : "") + qsTr(", ") + th.count + qsTr(" windows")
    Accessible.onPressAction: if (th.host) th.host.go(th.wsId)
}
