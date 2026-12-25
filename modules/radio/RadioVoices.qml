import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import qs.modules.island

// RadioVoices — git cannot carry the hosts' voices (600 MB). Until they are fetched, the music, adverts and jingles play and the
// rest of the talk is only written; this row fetches them, once.
RowLayout {
    id: row
    readonly property bool failed: RadioService.fetched.startsWith("[!]")
    spacing: 10
    ChamLabel {
        Layout.fillWidth: true
        text: RadioService.fetching ? RadioService.fetched || qsTr("Starting the download") : row.failed ? RadioService.fetched
            : RadioService.st.player === false ? qsTr("The sound and the voices come in one download, 600 MB") : qsTr("The hosts only write. Their voices are one download, 600 MB")
        color: Theme.textSecondary
        font.pixelSize: Theme.sizeSm
        font.weight: Font.Medium
        wrapMode: Text.Wrap
        maximumLineCount: 2
        elide: Text.ElideRight
    }
    IslandButton { visible: !RadioService.fetching; implicitHeight: 28; text: row.failed ? qsTr("TRY AGAIN") : qsTr("FETCH VOICES"); onActivated: RadioService.fetchVoices() }
}
