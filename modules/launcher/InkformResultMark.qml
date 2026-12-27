pragma ComponentBehavior: Bound
import QtQuick
import qs.services

// The result's icon or type mark shares a slot so scanning the labels stays easy.
Item {
    id: root
    required property string kind
    required property string badge
    required property url icon
    required property color ink
    property bool bare: false               // no plate behind the mark
    implicitWidth: root.kind === "app" ? 20 : Math.max(28, label.implicitWidth + 10)
    implicitHeight: 20
    Accessible.ignored: true

    Image {
        id: appIcon
        anchors.fill: parent
        sourceSize: Qt.size(20, 20)
        asynchronous: true
        source: root.icon
        visible: status === Image.Ready
        fillMode: Image.PreserveAspectFit
    }

    Rectangle {
        anchors.fill: parent
        visible: !root.bare && !appIcon.visible && root.kind !== "command"
        radius: root.kind === "app" ? width / 2 : Theme.corner(2)
        color: Theme.elevated
        border.width: 1
        border.color: Theme.hairline
    }

    LauncherLabel {
        id: label
        anchors.centerIn: parent
        visible: !appIcon.visible
        text: root.badge
        font.pixelSize: Theme.sizeRead
        color: root.ink
    }

    Rectangle {
        visible: root.kind === "command"
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom }
        width: Math.min(parent.width, label.implicitWidth + 4)
        height: 1
        color: root.ink
    }

    Row {
        id: grains
        height: 4
        visible: root.kind === "file"
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: -2 }
        spacing: 2
        Repeater {
            model: [2, 4, 2]
            Rectangle {
                required property int modelData
                width: modelData; height: modelData; radius: modelData / 2
                y: (grains.height - height) / 2
                color: root.ink
            }
        }
    }
}
