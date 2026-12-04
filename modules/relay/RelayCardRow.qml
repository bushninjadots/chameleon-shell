import QtQuick
import qs.services

// RelayCardRow — key / value row of a holo card (sandbox .rl-cr): muted key, value on the right, hairline below.
Item {
    id: root
    property string k: ""
    property string v: ""
    property color valueColor: Theme.text
    width: parent ? parent.width : 200
    implicitHeight: 21

    Accessible.role: Accessible.StaticText
    Accessible.name: root.k + " " + root.v

    Text {
        id: key
        anchors.verticalCenter: parent.verticalCenter
        text: root.k
        color: Theme.muted
        font.family: Theme.fontMono
        font.pixelSize: Theme.sizeMd
        font.letterSpacing: 1.5
        font.capitalization: Font.AllUppercase
    }
    Text {
        anchors.verticalCenter: parent.verticalCenter
        anchors.right: parent.right
        width: Math.min(implicitWidth, root.width - key.implicitWidth - 10)
        horizontalAlignment: Text.AlignRight
        elide: Text.ElideRight
        text: root.v
        color: root.valueColor
        font.family: Theme.fontMono
        font.pixelSize: Theme.sizeMd
        font.capitalization: Font.AllUppercase
        font.features: Theme.fontFeatures
    }
    Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.08) }
}
