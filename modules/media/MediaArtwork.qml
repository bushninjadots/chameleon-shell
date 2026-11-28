import QtQuick
import qs.services

Rectangle {
    id: art
    property url source
    property string playerName: ""
    implicitWidth: 24
    implicitHeight: 24
    color: Theme.elevated
    clip: true
    Image {
        id: cover
        anchors.fill: parent
        source: art.visible ? art.source : ""
        asynchronous: true
        fillMode: Image.PreserveAspectCrop
        sourceSize.width: Math.ceil(art.width * 2)
        sourceSize.height: Math.ceil(art.height * 2)
        visible: status === Image.Ready
    }
    Text {
        visible: !cover.visible
        anchors.centerIn: parent
        text: art.playerName.slice(0, 2).toUpperCase() || "♪"
        color: Theme.textSecondary
        font.family: Theme.font
        font.pixelSize: art.width < 32 ? Theme.sizeXs : Theme.sizeLg
        font.weight: Font.Bold
    }
    Rectangle { anchors.fill: parent; color: "transparent"; border.color: Theme.hairline }
}
