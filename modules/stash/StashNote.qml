import QtQuick
import qs.services

// StashNote — a stashed note in a window of its own, to read and copy from.
Window {
    id: root
    property string text: ""
    visible: true
    title: qsTr("Stashed text")
    width: 400
    height: 240
    color: Theme.base
    Flickable {
        anchors.fill: parent
        anchors.margins: 12
        contentHeight: noteText.implicitHeight
        clip: true
        TextEdit {
            id: noteText
            width: parent.width
            text: root.text
            textFormat: TextEdit.PlainText
            readOnly: true
            selectByMouse: true
            wrapMode: TextEdit.Wrap
            color: Theme.text
            font.family: Theme.font
            font.pixelSize: Theme.sizeMd
        }
    }
}
