import QtQuick
import QtQuick.Layouts
import qs.services

// StudioPage — the frame every Studio tool sits in: its name, a way out, and one line on what it does.
Rectangle {
    id: root
    property string title: ""
    property string about: ""
    default property alias content: col.data
    Layout.fillWidth: true
    implicitHeight: col.implicitHeight + 20
    radius: Theme.corner(4); color: Theme.surface
    border.width: 1; border.color: Theme.hairline

    ColumnLayout {
        id: col
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 10 }
        spacing: 8
        RowLayout {
            Layout.fillWidth: true
            Text { Layout.fillWidth: true; text: root.title; elide: Text.ElideRight; color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.sizeLg; font.weight: Font.Bold }
            StudioBtn { text: qsTr("Close"); hint: qsTr("Back to the preview. Escape does the same."); onClicked: Ui.wallStudioPage = "" }
        }
        StudioNote { text: root.about }
    }
}
