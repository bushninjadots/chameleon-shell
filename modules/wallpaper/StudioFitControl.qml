pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services

ColumnLayout {
    id: root
    property string fitMode: "Backdrop"
    spacing: 3
    Layout.fillWidth: true

    RowLayout {
        Layout.fillWidth: true
        Text {
            text: qsTr("Frame")
            color: Theme.textSecondary
            font.family: Theme.font
            font.pixelSize: Theme.sizeSm
        }
        Item { Layout.fillWidth: true }
        StudioBtn {
            text: qsTr("Fit")
            active: root.fitMode === "Fit"
            Accessible.description: qsTr("Show the entire image")
            onClicked: root.fitMode = "Fit"
        }
        StudioBtn {
            text: qsTr("Fill")
            active: root.fitMode === "Fill"
            Accessible.description: qsTr("Fill the screen and crop edges")
            onClicked: root.fitMode = "Fill"
        }
        StudioBtn {
            text: qsTr("Backdrop")
            active: root.fitMode === "Backdrop"
            Accessible.description: qsTr("Keep the whole image and fill the screen with a blurred copy")
            onClicked: root.fitMode = "Backdrop"
        }
    }

    Text {
        text: root.fitMode === "Fit"
            ? qsTr("Fit keeps the whole image; the screen may have empty sides.")
            : root.fitMode === "Fill"
                ? qsTr("Fill covers the screen by cropping image edges.")
                : qsTr("Backdrop keeps the full sharp image over a blurred, screen-sized copy.")
        color: Theme.textSecondary
        font.family: Theme.font
        font.pixelSize: Theme.sizeXs
        wrapMode: Text.WordWrap
        Layout.fillWidth: true
    }
}
