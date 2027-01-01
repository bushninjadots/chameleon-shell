import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services
import "../../components/FileUrl.js" as FileUrl

// LauncherLensPreview — the still Lens just captured, shown above its QR/OCR rows.
// Visible from the moment the region is lifted ("Reading the picture…") so the launcher opens with the image
// already in it; the counts replace the status when the read finishes. Clicking the still opens the PNG.
Item {
    id: root
    implicitHeight: band.implicitHeight

    readonly property var rows: CaptureService.rows
    readonly property int qrCount: rows.filter(r => r.kind === "QR").length
    readonly property int textCount: rows.filter(r => r.kind === "OCR").length
    readonly property bool ready: !CaptureService.reading
    property bool imgFailed: false

    RowLayout {
        id: band
        anchors.fill: parent
        spacing: 8

        Rectangle {
            radius: Theme.corner(4)
            Layout.preferredWidth: 132
            Layout.preferredHeight: 78
            color: Theme.base
            border.width: 1
            border.color: Theme.outline

            Image {
                anchors.fill: parent
                anchors.margins: 2
                visible: !root.imgFailed
                source: FileUrl.of(CaptureService.lensFile)
                sourceSize: Qt.size(264, 156)
                fillMode: Image.PreserveAspectFit
                asynchronous: true
                cache: false
                mipmap: true
                onSourceChanged: root.imgFailed = false
                onStatusChanged: root.imgFailed = status === Image.Error
            }
            LauncherLabel {
                visible: root.imgFailed
                anchors.centerIn: parent
                text: qsTr("[!] Preview unavailable")
                color: Theme.warning
                font.pixelSize: Theme.sizeRead
                font.weight: Font.Medium
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                Accessible.role: Accessible.Button
                Accessible.name: qsTr("Open the Lens capture")
                onClicked: CaptureService.openLensFile()
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 3

            LauncherLabel {
                text: qsTr("Your picture")
                color: Theme.signal
                font.pixelSize: Theme.sizeRead
                font.letterSpacing: 0.8
            }

            LauncherLabel {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: !root.ready ? qsTr("Scanning QR + Text…")
                      : (root.qrCount + root.textCount === 0 ? qsTr("No text or code found")
                                                             : root.qrCount + " QR · " + root.textCount + " TEXT")
                color: root.ready && root.qrCount + root.textCount === 0 ? Theme.muted : Theme.textSecondary
                font.pixelSize: Theme.sizeRead
                font.weight: Font.Medium
            }

            LauncherLabel {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: qsTr("Click the still to open it")
                color: Theme.muted
                font.pixelSize: Theme.sizeRead
                font.weight: Font.Medium
            }
        }
    }
}
