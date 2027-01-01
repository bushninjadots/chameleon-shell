import QtQuick
import qs.services
import qs.components

// DeckCaptureCap — the spine's foot cartridge: last capture thumbnail + SCREENSHOT / RECORD / LENS.
// RECORD shows [!] when no recorder is installed. Each action closes the deck first so it is not in the picture.
Item {
    id: cap
    height: 72
    UsersDemand { service: CaptureService }

    component Mono: Text {
        textFormat: Text.PlainText
        font.family: Theme.font; font.features: Theme.fontFeatures; font.pixelSize: Theme.sizeRead
        font.weight: Font.Bold; font.letterSpacing: 0.5; color: Theme.text
    }
    component Act: Mono {
        id: a
        property string hint: ""
        signal hit()
        font.pixelSize: Theme.sizeRead
        color: ma.containsMouse ? Theme.text : Theme.textSecondary
        MouseArea { id: ma; anchors.fill: parent; anchors.margins: -3; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; Accessible.role: Accessible.Button; Accessible.name: a.hint; onClicked: a.hit() }
    }

    // large text or a small screen: the picture gives its room to the buttons
    readonly property bool tight: 98 + acts.implicitWidth > width
    readonly property real textX: tight ? 12 : 86
    ChamferBox { anchors.fill: parent; cut: 6; fill: Theme.surface; stroke: Theme.outline }
    Mono { x: 12; y: 8; text: qsTr("Capture"); color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
    Rectangle {
        visible: !cap.tight
        radius: Theme.corner(4)
        x: 12; y: 26; width: 64; height: 36
        color: Theme.elevated; border.width: 1; border.color: Theme.outline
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
        x: cap.textX; y: 26; width: parent.width - x - 12; elide: Text.ElideMiddle
        text: CaptureService.recording ? "● Rec " + CaptureService.clock(CaptureService.elapsed)
            : CaptureService.lastShot ? CaptureService.lastShot.replace(/^.*\//, "") : qsTr("Nothing captured yet")
        color: CaptureService.recording ? Theme.signal : Theme.textSecondary
        font.pixelSize: Theme.sizeRead; font.weight: Font.Medium
    }
    Row {
        id: acts
        x: cap.textX; y: 46; spacing: 10
        Act { text: qsTr("Screenshot"); hint: qsTr("Screenshot a region"); onHit: { Ui.deckOpen = false; CaptureService.shot("region", 150) } }
        Act {
            readonly property bool missing: CaptureService.probed && !CaptureService.hasRecorder
            text: missing ? qsTr("[!] Rec") : CaptureService.recording ? qsTr("Stop") : qsTr("Record")
            color: missing ? Theme.warning : CaptureService.recording ? Theme.signal : Theme.textSecondary
            hint: missing ? qsTr("No recorder installed") : qsTr("Start or stop recording")
            onHit: { Ui.deckOpen = false; CaptureService.recordToggle("screen") }
        }
        Act { text: qsTr("Lens"); hint: qsTr("Select a region, then copy, edit, read or search it"); onHit: { Ui.deckOpen = false; LensService.openLens() } }
    }
}
