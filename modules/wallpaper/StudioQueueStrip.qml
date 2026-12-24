pragma ComponentBehavior: Bound
import QtQuick
import qs.services

// StudioQueueStrip — the pictures of the collage in their order. Click one to pick it, drag it to another place.
Item {
    id: root
    readonly property var collage: WallpaperStudioService.collage
    readonly property real cell: (width + 4) / collage.most
    implicitHeight: 40

    Repeater {
        model: root.collage.most
        Rectangle {
            required property int index
            x: index * root.cell; width: root.cell - 4; height: 40
            visible: index >= root.collage.queue.length
            radius: Theme.corner(2); color: "transparent"; border.width: 1; border.color: Theme.hairline
        }
    }
    Repeater {
        model: root.collage.queue
        Rectangle {
            id: entry
            required property string modelData
            required property int index
            readonly property bool picked: root.collage.picked === index
            readonly property bool soft: root.collage.soft.includes(index)
            x: index * root.cell + (mouse.pulling ? mouse.pull : 0)
            z: mouse.pulling ? 1 : 0
            width: root.cell - 4; height: 40
            radius: Theme.corner(2); color: Theme.base
            opacity: mouse.pulling ? 0.8 : 1
            border.width: picked ? 2 : 1
            border.color: picked || activeFocus ? Theme.signal : mouse.containsMouse ? Theme.text : Theme.hairline
            activeFocusOnTab: true
            Accessible.role: Accessible.RadioButton
            Accessible.checked: picked
            Accessible.name: qsTr("Picture %1, %2").arg(index + 1).arg(modelData.split("/").pop())
            Accessible.description: qsTr("Left and right move it, Delete takes it out.")
            Accessible.onPressAction: root.collage.picked = index
            onActiveFocusChanged: if (activeFocus) root.collage.picked = index
            Keys.onLeftPressed: root.collage.move(index, index - 1)
            Keys.onRightPressed: root.collage.move(index, index + 1)
            Keys.onDeletePressed: root.collage.remove(modelData)

            Image {
                anchors { fill: parent; margins: 2 }
                source: WallpaperStudioService.imageUrl(entry.modelData)
                sourceSize.width: 160
                fillMode: Image.PreserveAspectCrop
                autoTransform: true
                asynchronous: true
            }
            Rectangle {
                anchors { left: parent.left; bottom: parent.bottom; margins: 2 }
                width: number.implicitWidth + 6; height: 14
                color: entry.picked ? Theme.signal : Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.88)
                Text { id: number; anchors.centerIn: parent; text: (entry.index + 1) + (entry.soft ? " !" : ""); color: entry.picked ? Theme.base : Theme.text; font.family: Theme.font; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold }
            }
            MouseArea {
                id: mouse
                property real from: 0
                property real pull: 0
                property bool pulling: false
                anchors.fill: parent
                hoverEnabled: true
                preventStealing: true
                cursorShape: pulling ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                onPressed: event => { from = mapToItem(root, event.x, 0).x; pull = 0; root.collage.picked = entry.index }
                onPositionChanged: event => {
                    if (!pressed) return
                    pull = Math.max(-entry.index * root.cell, Math.min((root.collage.queue.length - 1 - entry.index) * root.cell, mapToItem(root, event.x, 0).x - from))
                    if (Math.abs(pull) > 5) pulling = true
                }
                onReleased: { const to = entry.index + Math.round(pull / root.cell); const was = pulling; pulling = false; if (was) root.collage.move(entry.index, to) }
                onCanceled: pulling = false
            }
        }
    }
}
