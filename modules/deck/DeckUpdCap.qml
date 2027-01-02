import QtQuick
import qs.services
import qs.components

// DeckUpdCap — the spine's top cartridge: pending updates and one-click UPDATE ALL (kitty, tools/upgrade-system.sh).
// Holds UpdatesService only while the deck is open; the count updates on a real change, never on a timer here.
Item {
    id: cap
    height: 52
    UsersDemand { service: UpdatesService }
    readonly property bool failed: UpdatesService.checked && !UpdatesService.ok

    component Mono: Text {
        textFormat: Text.PlainText
        font.family: Theme.font; font.features: Theme.fontFeatures; font.pixelSize: Theme.sizeRead
        font.weight: Font.Bold; font.letterSpacing: 0.5; color: Theme.text
    }

    ChamferBox { anchors.fill: parent; cut: 6; fill: Theme.surface; stroke: cap.failed ? Theme.warning : Theme.outline }
    HazardBar {
        visible: cap.failed
        x: parent.width - 30; y: 8; implicitWidth: 18; implicitHeight: 10
        variant: "warning"; stripeWidth: 2; stripeGap: 3
    }
    Mono { x: 12; y: 8; text: cap.failed ? qsTr("[!] Updates") : qsTr("Updates"); color: cap.failed ? Theme.warning : Theme.textSecondary; font.pixelSize: Theme.sizeRead }
    Mono {
        x: 12; y: 26
        text: UpdatesService.checking || !UpdatesService.checked ? qsTr("Checking…")
            : cap.failed ? UpdatesService.error
            : UpdatesService.total === 0 ? qsTr("Up to date")
            : UpdatesService.aur > 0 ? qsTr("%1 waiting, %2 from AUR").arg(UpdatesService.total).arg(UpdatesService.aur)
            : qsTr("%1 waiting").arg(UpdatesService.total)
        color: UpdatesService.total > 0 ? Theme.text : Theme.textSecondary
        font.pixelSize: cap.failed ? Theme.sizeRead : Theme.sizeMd
        width: parent.width - 24; elide: Text.ElideRight
    }
    Mono {
        id: act
        visible: !UpdatesService.checking
        readonly property bool upgrades: !cap.failed && UpdatesService.total > 0
        x: 12; y: 50
        text: upgrades ? qsTr("Update all") : qsTr("Check again")
        color: hit.containsMouse ? Theme.text : Theme.signal; font.pixelSize: Theme.sizeRead
        MouseArea {
            id: hit
            anchors.fill: parent; anchors.margins: -5
            hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            Accessible.role: Accessible.Button; Accessible.name: act.text
            onClicked: { if (act.upgrades) { UpdatesService.upgrade(); Ui.deckOpen = false } else UpdatesService.refresh() }
        }
    }
}
