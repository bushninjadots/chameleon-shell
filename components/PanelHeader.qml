import QtQuick
import qs.services

// PanelHeader — the one header every panel uses: a plain title, an optional short note beside it (a count, a state) and
// the close button. `closeVisible: false` for a panel that closes only by its own action.
Item {
    id: hdr
    property string title: ""
    property string note: ""
    property bool alert: false               // the title is a fault or asks before something final: amber (put [!] beside it)
    property bool closeVisible: true
    signal closeRequested()

    implicitWidth: titleText.implicitWidth + (noteText.visible ? noteText.implicitWidth + 8 : 0) + (hdr.closeVisible ? 36 : 0)
    implicitHeight: Math.max(titleText.implicitHeight, 28)

    Text {
        id: titleText
        anchors { left: parent.left; verticalCenter: parent.verticalCenter }
        width: Math.min(implicitWidth, hdr.width - (hdr.closeVisible ? 36 : 0))
        elide: Text.ElideRight
        textFormat: Text.PlainText
        text: hdr.title
        color: hdr.alert ? Theme.warning : Theme.text
        font.family: Theme.fontDisplay; font.features: Theme.fontFeatures
        font.pixelSize: Theme.sizeTitle; font.weight: Font.Bold
        Accessible.role: Accessible.Heading
        Accessible.name: hdr.title
    }
    Text {
        id: noteText
        visible: hdr.note.length > 0
        anchors { left: titleText.right; leftMargin: 8; baseline: titleText.baseline }
        width: Math.max(0, Math.min(implicitWidth, hdr.width - titleText.width - 8 - (hdr.closeVisible ? 36 : 0)))
        elide: Text.ElideRight
        textFormat: Text.PlainText
        text: hdr.note
        color: Theme.textSecondary
        font.family: Theme.font; font.features: Theme.fontFeatures
        font.pixelSize: Theme.sizeRead
    }

    Rectangle {
        id: closeBtn
        visible: hdr.closeVisible
        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
        width: 28; height: 28
        radius: Theme.corner(6)
        color: closeArea.containsMouse ? Theme.elevated : "transparent"
        border.width: 1
        border.color: closeBtn.activeFocus ? Theme.signal : closeArea.containsMouse ? Theme.outline : "transparent"
        activeFocusOnTab: true
        Accessible.role: Accessible.Button
        Accessible.name: qsTr("Close")
        Accessible.onPressAction: hdr.closeRequested()
        Keys.onReturnPressed: hdr.closeRequested()
        Keys.onSpacePressed: hdr.closeRequested()
        LineIcon {
            anchors.centerIn: parent
            name: "close"; width: 12; height: 12
            color: closeArea.containsMouse || closeBtn.activeFocus ? Theme.text : Theme.textSecondary
        }
        MouseArea {
            id: closeArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: hdr.closeRequested()
        }
    }
}
