pragma ComponentBehavior: Bound
import QtQuick
import qs.services

Flow {
    id: root
    spacing: Theme.spaceXs

    Repeater {
        model: WallpaperStudioService.panelQueue
        Column {
            id: entry
            required property string modelData
            required property int index
            spacing: Theme.spaceXxs

            Rectangle {
                width: 44
                height: 38
                radius: Theme.radiusXs
                color: Theme.base
                border.width: 1
                border.color: Theme.decor
                clip: true
                Image {
                    anchors.fill: parent
                    source: WallpaperStudioService.imageUrl(entry.modelData)
                    sourceSize: Qt.size(88, 76)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                }
                Rectangle {
                    anchors {
                        left: parent.left
                        right: parent.right
                        bottom: parent.bottom
                    }
                    height: 12
                    color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.88)
                }
                Text {
                    anchors {
                        left: parent.left
                        bottom: parent.bottom
                    }
                    text: (entry.index + 1) + " / 6"
                    color: Theme.text
                    font.family: Theme.font
                    font.pixelSize: Theme.sizeXs
                }
            }
            Row {
                spacing: Theme.spaceXxs
                StudioBtn {
                    width: 24
                    height: 24
                    text: "↑"
                    Accessible.name: qsTr("Move image %1 earlier").arg(entry.index + 1)
                    enabledBtn: entry.index > 0 && !WallpaperStudioService.busy
                    onClicked: WallpaperStudioService.moveQueue(entry.modelData, -1)
                }
                StudioBtn {
                    width: 24
                    height: 24
                    text: "↓"
                    Accessible.name: qsTr("Move image %1 later").arg(entry.index + 1)
                    enabledBtn: entry.index < WallpaperStudioService.panelQueue.length - 1 && !WallpaperStudioService.busy
                    onClicked: WallpaperStudioService.moveQueue(entry.modelData, 1)
                }
                StudioBtn {
                    width: 24
                    height: 24
                    text: "×"
                    Accessible.name: qsTr("Remove image %1 from composition").arg(entry.index + 1)
                    enabledBtn: !WallpaperStudioService.busy
                    onClicked: WallpaperStudioService.toggleQueue(entry.modelData)
                }
            }
        }
    }
}
