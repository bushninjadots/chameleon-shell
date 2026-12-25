import QtQuick
import qs.services
import "../../components/FileUrl.js" as FileUrl

Rectangle {
    id: root
    required property var entry
    property bool selected: false
    property bool applied: false
    property real yaw: 0
    property real orbitX: 0
    property real orbitY: 0
    signal activated()

    readonly property bool remote: typeof entry === "object" && entry !== null
    readonly property bool horizon: entry === "horizon"
    readonly property int thumbsRevision: WallpaperService.thumbsRev
    property bool thumbMissing: false
    property bool remoteFailed: false
    onEntryChanged: { thumbMissing = false; remoteFailed = false }
    onThumbsRevisionChanged: { thumbMissing = false; remoteFailed = false }

    color: Theme.base
    border.width: selected ? 2 : 1
    border.color: selected ? Theme.signal : Theme.hairline
    transform: [
        Rotation { origin.x: root.width / 2; origin.y: root.height / 2; axis.y: 1; axis.z: 0; angle: root.yaw },
        Translate { x: root.orbitX; y: root.orbitY }
    ]

    Image {
        anchors.fill: parent
        anchors.margins: root.border.width
        visible: !root.horizon && !root.remoteFailed
        source: !root.entry || root.horizon ? "" : root.remote ? root.entry.thumb || ""
            : root.thumbMissing ? FileUrl.of(root.entry) : WallpaperService.thumbFor(root.entry)
        sourceSize.width: 320
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        onStatusChanged: {
            if (status !== Image.Error) return
            if (root.remote) root.remoteFailed = true
            else if (!root.thumbMissing) root.thumbMissing = true
        }
    }
    Text {
        anchors.centerIn: parent
        visible: root.remoteFailed
        text: qsTr("No preview")
        color: Theme.muted
        font.family: Theme.font
        font.pixelSize: Theme.sizeSm
        font.weight: Font.Medium
    }

    Text {
        anchors.centerIn: parent
        visible: root.horizon
        text: qsTr("Horizon")
        color: Theme.textSecondary
        font.family: Theme.font
        font.pixelSize: Theme.sizeMd
    }

    Rectangle {
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: 2
        visible: root.applied
        color: Theme.nominal
    }

    Accessible.role: Accessible.Button
    Accessible.selected: selected
    Accessible.name: !entry ? "" : horizon ? qsTr("Horizon") : remote
        ? qsTr("Wallhaven wallpaper %1").arg(entry.id || "")
        : String(entry).split("/").pop()
    Accessible.onPressAction: activated()

    TapHandler { onTapped: root.activated() }
}
