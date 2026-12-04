import QtQuick
import QtQuick.Effects
import qs.services

// HubSection — one Control Hub column block (sandbox .hub-music / .hub-calendar / …): a 35 px header row with an
// h2 title and a right-hand slot, then the body. Default skin: a surface card with a hairline box. Faultline skin:
// no fill and no box, only the sandbox's hairline top rule, with a soft blurred scrim behind the text so it reads on
// whatever is under the hub. Clicks on the block's empty space are swallowed (a click outside every block closes).
Item {
    id: sec
    property string title: ""
    property bool faultline: false
    property real pad: faultline ? 0 : 14
    default property alias content: body.data
    property alias headerRight: right.data
    property alias titleExtra: extra.data

    implicitHeight: body.y + body.implicitHeight + sec.pad

    RectangularShadow {
        visible: sec.faultline
        anchors.fill: parent
        anchors.margins: -6
        radius: 14
        blur: 34
        spread: 4
        color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.5)
    }
    Rectangle {
        visible: !sec.faultline
        anchors.fill: parent
        radius: 4
        color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.94)
        border.width: 1
        border.color: Theme.hairline
    }
    Rectangle { visible: sec.faultline; width: sec.width; height: 1; color: Theme.hairline }
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }

    Item {
        id: head
        x: sec.pad; y: sec.faultline ? 11 : sec.pad - 4
        width: sec.width - sec.pad * 2
        height: 35
        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8
            HubText {
                text: sec.title
                font.pixelSize: Theme.sizeXl
                font.weight: Font.Bold
                font.letterSpacing: -0.3
                Accessible.role: Accessible.Heading
            }
            Row { id: extra; anchors.verticalCenter: parent.verticalCenter; spacing: 6 }
        }
        Row {
            id: right
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6
        }
    }
    Column {
        id: body
        x: sec.pad; y: head.y + head.height
        width: sec.width - sec.pad * 2
        spacing: 0
    }
}
