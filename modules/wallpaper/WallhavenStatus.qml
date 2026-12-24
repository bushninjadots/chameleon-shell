import QtQuick
import qs.services

// WallhavenStatus — what the Wallhaven search is doing, or what went wrong. Empty when there is nothing to say.
Text {
    text: WallhavenService.downloadingId !== "" ? qsTr("Downloading %1…").arg(WallhavenService.downloadingId)
        : WallhavenService.loading ? qsTr("Searching…") : WallhavenService.error !== "" ? "[!] " + WallhavenService.error : ""
    color: WallhavenService.error !== "" ? Theme.warning : Theme.signal
    textFormat: Text.PlainText; elide: Text.ElideRight
    font.family: Theme.font; font.weight: Font.Bold
}
