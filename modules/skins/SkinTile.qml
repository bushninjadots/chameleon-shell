import QtQuick
import qs.services
import qs.components
import "../../components/FileUrl.js" as FileUrl

// SkinTile — one skin in the row: its picture and its name. The others stand turned away a little; the one you try faces you.
Item {
    id: root
    required property var skin               // { id, name, picture, gone, wall }
    required property var ink                // the view's colours
    property bool picked: false
    property int side: 1                     // -1: left of the picked one, 1: right of it
    property real picHeight: root.width * 9 / 16
    property real gone: 0                    // 1: its picture is on its way here
    signal chosen()
    signal kept()

    implicitHeight: root.picHeight + 10 + label.implicitHeight
    Accessible.role: Accessible.RadioButton
    Accessible.name: root.skin.name + (root.skin.gone ? qsTr(", its wallpaper is gone") : "")
    Accessible.checked: root.picked
    Accessible.onPressAction: root.chosen()

    Item {
        id: card
        width: root.width; height: root.picHeight
        opacity: root.gone > 0 ? 0 : 1
        transform: Rotation {
            origin.x: card.width / 2; origin.y: card.height / 2
            axis { x: 0; y: 1; z: 0 }
            angle: root.picked ? 0 : root.side * (mouse.containsMouse ? 12 : 30)
            Behavior on angle { NumberAnimation { duration: Theme.animMs(260); easing.type: Easing.OutCubic } }
        }
        scale: root.picked ? 1 : 0.92
        Behavior on scale { NumberAnimation { duration: Theme.animMs(260); easing.type: Easing.OutCubic } }
        Rectangle { anchors.fill: parent; color: root.ink.elevated }
        Image {
            anchors.fill: parent
            source: FileUrl.of(root.skin.picture || (root.skin.gone ? "" : root.skin.wall.path))
            sourceSize.width: 480
            fillMode: Image.PreserveAspectCrop; asynchronous: true; smooth: true; antialiasing: true; clip: true
        }
        Rectangle {
            anchors.fill: parent; anchors.margins: -4
            color: "transparent"; border.width: 2; border.color: root.ink.signal
            radius: Theme.corner(3)
            visible: root.picked
        }
    }
    ChamLabel {
        id: label
        y: root.picHeight + 10
        width: root.width
        horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
        text: (root.skin.gone ? "[!] " : "") + root.skin.name
        font.pixelSize: Theme.sizeLg; font.letterSpacing: 0
        color: root.picked ? root.ink.text : root.ink.muted
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true; cursorShape: Qt.PointingHandCursor
        Accessible.ignored: true
        onClicked: root.chosen()
        onDoubleClicked: root.kept()
    }
}
