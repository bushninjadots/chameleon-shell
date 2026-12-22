import QtQuick
import qs.services
import qs.components

// DeckCaptureCap — the spine's foot cartridge: last capture thumbnail + SHOT / REC / LENS.
// REC shows [!] when no recorder is installed. Each action closes the deck first so it is not in the picture.
Item {
    id: cap
    height: 72
    UsersDemand { service: CaptureService }

    component Mono: Text {
        textFormat: Text.PlainText
        font.family: Theme.font; font.features: Theme.fontFeatures; font.pixelSize: Theme.sizeSm
        font.weight: Font.Bold; font.letterSpacing: 0.5; color: Theme.text
    }
    component Act: Mono {
        id: a
        property string hint: ""
        signal hit()
        font.pixelSize: Theme.sizeXs
        color: ma.containsMouse ? Theme.text : Theme.textSecondary
        MouseArea { id: ma; anchors.fill: parent; anchors.margins: -3; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; Accessible.role: Accessible.Button; Accessible.name: a.hint; onClicked: a.hit() }
    }

    ChamferBox { anchors.fill: parent; cut: 6; fill: Theme.surface; stroke: Theme.hairline }
    Mono { x: 12; y: 8; text: "CAPTURE"; color: Theme.textSecondary; font.pixelSize: Theme.sizeXs }
    Rectangle {
        radius: Theme.corner(4)
        x: 12; y: 26; width: 64; height: 36
        color: Theme.elevated; border.width: 1; border.color: Theme.hairline
        Text {
            anchors.centerIn: parent
            visible: !CaptureService.lastShot
            text: qsTr("NONE"); color: Theme.muted
            font.family: Theme.font; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold; font.letterSpacing: 1
        }
        Image {
            anchors.fill: parent; anchors.margins: 1
            // encode each path segment ('#', '%' in a filename), and hide the frame content if the file is gone
            source: CaptureService.lastShot ? "file://" + CaptureService.lastShot.split("/").map(encodeURIComponent).join("/") : ""
            visible: status !== Image.Error
            sourceSize: Qt.size(128, 72)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true; cache: false
        }
    }
    Mono {
        x: 86; y: 26; width: parent.width - 98; elide: Text.ElideMiddle
        text: CaptureService.recording ? "● REC " + CaptureService.clock(CaptureService.elapsed)
            : CaptureService.lastShot ? CaptureService.lastShot.replace(/^.*\//, "") : qsTr("no capture yet")
        color: CaptureService.recording ? Theme.signal : Theme.textSecondary
        font.pixelSize: Theme.sizeXs; font.weight: Font.Medium
    }
    Row {
        x: 86; y: 46; spacing: 10
        Act { text: "[SHOT]"; hint: qsTr("Screenshot a region"); onHit: { Ui.deckOpen = false; CaptureService.shot("region", 150) } }
        Act {
            readonly property bool missing: CaptureService.probed && !CaptureService.hasRecorder
            text: missing ? "[!] REC" : CaptureService.recording ? "[STOP]" : "[REC]"
            color: missing ? Theme.warning : CaptureService.recording ? Theme.signal : Theme.textSecondary
            hint: missing ? qsTr("No recorder installed") : qsTr("Start or stop recording")
            onHit: { Ui.deckOpen = false; CaptureService.recordToggle("screen") }
        }
        Act { text: "[LENS]"; hint: qsTr("Select a region, then copy, edit, read or search it"); onHit: { Ui.deckOpen = false; LensService.openLens() } }
    }
}
