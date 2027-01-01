pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components

// LauncherSmartActions — three icon triggers at the right end of the launcher's search bar, same baseline,
// behind a 1px hairline: SHOT (Alt+1), LENS (Alt+2, local OCR + QR), SONG ID (Alt+3). An amber dot marks an
// action whose tool is missing (songrec); it still explains itself when pressed.
Row {
    id: acts
    required property var launcher
    property color ink: Theme.text
    property color sub: Theme.textSecondary
    property color dim: Theme.muted
    property color wash: Theme.surface
    spacing: 2
    UsersDemand { service: CaptureService; active: Ui.launcherOpen }

    Rectangle { width: 1; height: 16; anchors.verticalCenter: parent.verticalCenter; color: Theme.hairline }
    Item { width: 4; height: 1 }

    Repeater {
        model: [
            { n: 1, icon: "region", label: qsTr("Shot"), name: qsTr("Screenshot a region (Alt+1)"), missing: false },
            { n: 2, icon: "lens", label: qsTr("Lens"), name: qsTr("Lens: read text or a QR code from a region (Alt+2)"), missing: CaptureService.probed && (!CaptureService.hasLens || !CaptureService.hasOcr) },
            { n: 3, icon: "note", label: qsTr("Song"), name: qsTr("Song ID: name what is playing, by sending a sound fingerprint to Shazam (Alt+3)"), missing: CaptureService.probed && !CaptureService.hasSongrec }
        ]
        Item {
            id: btn
            required property var modelData
            readonly property bool busy: (modelData.n === 2 && CaptureService.reading) || (modelData.n === 3 && CaptureService.listening)
            width: 30 + lbl.implicitWidth; height: 20
            anchors.verticalCenter: parent ? parent.verticalCenter : undefined
            Rectangle { anchors.fill: parent; radius: Theme.corner(4); color: hit.containsMouse || btn.busy ? acts.wash : "transparent"
                        border.width: btn.busy ? 1 : 0; border.color: Theme.signal }
            LineIcon {
                x: 4; anchors.verticalCenter: parent.verticalCenter
                width: 12; height: 12
                name: btn.modelData.icon
                color: hit.containsMouse || btn.busy ? acts.ink : acts.sub
            }
            Text {
                id: lbl; x: 19; anchors.verticalCenter: parent.verticalCenter
                textFormat: Text.PlainText
                text: btn.modelData.label
                color: hit.containsMouse || btn.busy ? acts.ink : acts.sub
                font.family: Theme.fontMono; font.pixelSize: Theme.sizeRead; font.letterSpacing: 0.6
            }
            Text {
                anchors.right: parent.right; anchors.rightMargin: 2; anchors.bottom: parent.bottom
                text: btn.modelData.n
                color: acts.dim
                font.family: Theme.font; font.pixelSize: Theme.sizeRead; font.weight: Font.Bold
            }
            Rectangle { visible: btn.modelData.missing; x: parent.width - 5; y: 1; width: 4; height: 4; color: Theme.warning }
            MouseArea {
                id: hit
                anchors.fill: parent
                anchors.topMargin: -2
                anchors.bottomMargin: -2
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                Accessible.role: Accessible.Button; Accessible.name: btn.modelData.name + (btn.modelData.missing ? " — " + qsTr("tool missing") : "")
                onClicked: acts.launcher.smart(btn.modelData.n)
            }
        }
    }
}
