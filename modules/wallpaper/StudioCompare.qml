import QtQuick
import qs.services

// StudioCompare — the original over its upscaled result, cut at a line you drag: left of it is before, right of it after.
Item {
    id: root
    required property var viewer
    property real split: 0.5
    // the line stays inside the screen when the picture is larger than it
    readonly property real line: Math.max(-x + 16, Math.min(viewer.width - x - 16, width * split))

    Item {
        width: Math.max(0, Math.min(root.width, root.line))
        height: root.height
        clip: true
        Image {
            width: root.width; height: root.height
            source: root.visible ? WallpaperStudioService.imageUrl(root.viewer.origin) : ""
            autoTransform: true
            asynchronous: true
        }
    }
    component Tag: Rectangle {
        property alias text: label.text
        width: label.implicitWidth + 12; height: label.implicitHeight + 6
        radius: Theme.corner(3); color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.86)
        Text { id: label; anchors.centerIn: parent; color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.sizeRead }
    }
    Tag { text: qsTr("Before"); anchors { right: bar.left; rightMargin: 8; verticalCenter: bar.verticalCenter } }
    Tag { text: qsTr("After"); anchors { left: bar.right; leftMargin: 8; verticalCenter: bar.verticalCenter } }
    Rectangle {
        id: bar
        x: root.line - 1
        y: Math.max(0, -root.y)
        width: 2
        height: Math.min(root.height, root.viewer.height)
        color: Theme.signal
        Rectangle { anchors.centerIn: parent; width: 14; height: 36; radius: Theme.corner(4); color: Theme.signal }
    }
    MouseArea {
        id: grab
        x: bar.x - 14; y: bar.y; width: 30; height: bar.height
        cursorShape: Qt.SplitHCursor
        Accessible.role: Accessible.Slider
        Accessible.name: qsTr("Before and after")
        onPositionChanged: event => { if (pressed) root.split = Math.max(0, Math.min(1, mapToItem(root, event.x, 0).x / root.width)) }
    }
}
