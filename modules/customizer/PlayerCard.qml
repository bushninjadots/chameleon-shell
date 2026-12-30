pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components
import "../music/InkMath.js" as IM

// PlayerCard — PANELS › MUSIC: the full-screen music player (modules/music). Its look is a choice on the player itself too.
CustomizerCard {
    id: card
    required property var ctx
    title: qsTr("Full-screen player")
    searchWords: "record vinyl water glass music lyrics queue super m"
    description: qsTr("The song as a picture, with its lyrics, queue and playlists beside it. Super+M opens it, or Super+Shift+M where Super+M was taken. Record: the grooves are the song. Water: the cover stands in a dark sea. Glass: the song slides ribbed glass off the cover.")

    CustomizerChoice { text: Ui.musicOpen ? qsTr("CLOSE IT") : qsTr("OPEN IT NOW"); onPicked: Ui.musicOpen = !Ui.musicOpen }
    CustomizerPicker {
        showLabel: true
        label: qsTr("Player look")
        settingFile: "layout"; settingPath: "player.look"
        options: [ { v: "record", t: qsTr("RECORD") }, { v: "water", t: qsTr("WATER") }, { v: "glass", t: qsTr("GLASS") } ]
        current: IM.look((ShellState.layout.player || {}).look)
        onChose: v => card.ctx.risky("Player look", () => ShellState.set("layout", "player.look", v))
    }
}
