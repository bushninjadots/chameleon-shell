pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "../games"
import "../../../services/widgets/WikiLayout.js" as WL

// WikiMembers — who is in the band and what they play, then who was (MusicBrainz).
ListView {
    id: view
    required property var host                   // WikiWidget
    model: host.found ? host.info.members : []
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    interactive: !host.still
    Connections { target: view.host; function onArtistChanged() { view.positionViewAtBeginning() } }
    delegate: Item {
        id: who
        required property var modelData
        readonly property string years: WL.years(modelData)
        width: view.width - 12; height: view.host.plan.line * (does.visible ? 2 : 1) + 14
        opacity: modelData.ended ? 0.78 : 1
        Column {
            anchors { left: parent.left; right: when.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
            GamesLabel { host: view.host; width: parent.width; maximumLineCount: 1; text: who.modelData.name; font { pixelSize: view.host.plan.meta; weight: Font.Bold } }
            GamesLabel { id: does; visible: text !== ""; host: view.host; width: parent.width; maximumLineCount: 1; text: who.modelData.does.join(", "); font.pixelSize: view.host.plan.meta }
        }
        GamesLabel { id: when; host: view.host; anchors { right: parent.right; verticalCenter: parent.verticalCenter } wrapMode: Text.NoWrap; text: who.years; font.pixelSize: view.host.plan.meta }
        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: view.host.words; opacity: 0.16 }
        Accessible.role: Accessible.ListItem
        Accessible.name: [modelData.name, does.text, years].filter(Boolean).join(", ")
    }
    WikiThumb { view: view }
}
