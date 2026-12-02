pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import qs.modules.bento.cards

// PlayerPopup — the media player island's popup: the Bento media player (MediaCard: now playing, transport, seek,
// player picker, synced lyrics) and, when the module's "vis" override is on, the shared spectrum visualiser above it.
IslandPopup {
    id: pop
    readonly property bool showVis: ((ShellState.layout.moduleOverrides || {})[pop.module.moduleKey] || {}).vis === true
    title: qsTr("MEDIA")
    meta: MprisService.hasPlayer ? (MprisService.playing ? qsTr("PLAYING") : qsTr("PAUSED")) : qsTr("NO PLAYER")
    metaColor: MprisService.playing ? Theme.nominal : Theme.textSecondary
    panelW: 400

    Component.onCompleted: MprisService.users++
    Component.onDestruction: MprisService.users = Math.max(0, MprisService.users - 1)

    SpectrumVis {
        visible: pop.showVis
        wanted: pop.showVis && MprisService.playing
        Layout.fillWidth: true
        Layout.preferredHeight: 34
    }
    MediaCard { panel: pop; Layout.fillWidth: true }
}
