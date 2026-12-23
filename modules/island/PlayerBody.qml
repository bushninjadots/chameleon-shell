pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import qs.modules.bento.cards

// PlayerBody — shared body for Media Player popout (BarPopoutStage & standalone PlayerPopup).
ColumnLayout {
    id: root
    property var popouts: null
    property bool active: true
    property bool cockpit: false
    property string moduleKey: ""
    property real panelW: 400
    property bool inkCover: false           // Inkline draws the cover beside the body
    readonly property var ov: (ShellState.layout.moduleOverrides || {})[root.moduleKey] || {}
    readonly property bool showVis: root.ov.vis === true
    // module override playerStyle: "classic" (MediaCard) | "shard" (pen.dev sandbox island card, ShardPlayerCard)
    readonly property bool shard: root.ov.playerStyle === "shard"
    readonly property string title: qsTr("MEDIA")
    // the card already says PLAYING/PAUSED · player; the header only speaks when there is nothing to show
    readonly property string meta: MprisService.hasPlayer ? "" : qsTr("NO PLAYER")
    readonly property color metaColor: MprisService.playing ? Theme.nominal : Theme.textSecondary
    property bool _mprisHeld: false
    readonly property bool isBusy: root.active && card.item !== null && card.item.busy === true
    signal changed()

    function syncMpris() {
        const want = root.active
        if (want === root._mprisHeld) return
        root._mprisHeld = want
        MprisService.users = Math.max(0, MprisService.users + (want ? 1 : -1))
    }

    onActiveChanged: {
        syncMpris()
        if (!active && root.popouts && root.popouts.setBusy) root.popouts.setBusy("player", false)
    }
    onIsBusyChanged: if (root.popouts && root.popouts.setBusy) root.popouts.setBusy("player", root.isBusy)
    Component.onCompleted: syncMpris()
    Component.onDestruction: {
        if (root._mprisHeld) { root._mprisHeld = false; MprisService.users = Math.max(0, MprisService.users - 1) }
        if (root.popouts && root.popouts.setBusy) root.popouts.setBusy("player", false)
    }
    spacing: 6

    SpectrumVis {
        visible: root.showVis
        wanted: root.active && root.showVis && MprisService.playing
        Layout.fillWidth: true
        Layout.preferredHeight: 34
    }
    Loader {
        id: card
        Layout.fillWidth: true
        sourceComponent: root.shard ? shardCard : classicCard
    }
    Component { id: classicCard; MediaCard { panel: root } }
    Component { id: shardCard; ShardPlayerCard { panel: root } }
}
