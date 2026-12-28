import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.inkwell
import "Visuals.js" as V

// VisualsBar — the visualiser screen's controls, along the bottom: the song, the look with all looks above it, and how it plays.
Rectangle {
    id: bar
    required property var host                   // VisualsScreen
    property bool choosing: false                // all looks are out
    readonly property bool narrow: width < 860
    implicitHeight: col.implicitHeight + 16
    radius: Theme.corner(8) + 12
    color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.88)
    border.width: 1
    border.color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.18)
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton }

    InkwellArt { id: art; url: MprisService.artUrl; note: MprisService.hasPlayer }
    ColumnLayout {
        id: col
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 8 }
        spacing: 8
        GridLayout {
            visible: bar.choosing
            Layout.fillWidth: true
            columns: 4
            columnSpacing: 6; rowSpacing: 6
            Repeater {
                model: V.looks(InkLevel.off)
                VisualsKey {
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    text: modelData.name
                    strong: !VisualsState.real && VisualsState.look === modelData.id
                    onPicked: bar.host.pick(modelData.id)
                }
            }
        }
        VisualsKey {
            visible: bar.choosing
            Layout.fillWidth: true
            text: Milkdrop.there ? qsTr("MilkDrop, %1 real presets").arg(Milkdrop.all.length.toLocaleString(Qt.locale(), "f", 0)) : qsTr("MilkDrop, with thousands of real presets: get them")
            hint: Milkdrop.there ? "" : qsTr("An extra: about 15 MB to download. A terminal opens and may ask for your password.")
            strong: VisualsState.real
            onPicked: { if (Milkdrop.there) { VisualsState.strikes = 0; bar.host.pick("milkdrop") } else { Milkdrop.fetch(); bar.host.closeAsked() } }
        }
        Text {
            visible: bar.choosing && VisualsState.strikes >= 3
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            horizontalAlignment: Text.AlignHCenter
            textFormat: Text.PlainText
            text: "[!] " + qsTr("The program that draws the MilkDrop presets stopped three times.")
            color: Theme.warning
            font.family: Theme.font
            font.pixelSize: InkwellState.textSub
        }
        Loader {
            Layout.fillWidth: true
            active: bar.choosing && VisualsState.real
            visible: active
            sourceComponent: MilkdropList { host: bar.host }
        }
        GridLayout {
            Layout.fillWidth: true
            columns: bar.narrow ? 1 : 3
            columnSpacing: 12; rowSpacing: 4
            RowLayout {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                spacing: 10
                InkwellCover { Layout.preferredWidth: 40; Layout.preferredHeight: 40; art: art }
                Column {
                    Layout.fillWidth: true
                    InkwellWords { text: MprisService.hasPlayer ? MprisService.title : qsTr("Nothing is playing") }
                    InkwellWords { visible: text !== ""; text: MprisService.hasPlayer ? MprisService.artist : ""; color: Theme.textSecondary; font.pixelSize: InkwellState.textSub }
                }
                Row {
                    visible: MprisService.hasPlayer
                    InkwellButton { size: 40; icon: "prev"; label: qsTr("Previous song"); enabled: MprisService.canPrevious; onPicked: MprisService.previous() }
                    InkwellButton { size: 40; icon: MprisService.playing ? "pause" : "play"; label: MprisService.playing ? qsTr("Pause") : qsTr("Play"); enabled: MprisService.canToggle; onPicked: MprisService.togglePlay() }
                    InkwellButton { size: 40; icon: "next"; label: qsTr("Next song"); enabled: MprisService.canNext; onPicked: MprisService.next() }
                }
            }
            Row {
                Layout.alignment: Qt.AlignHCenter
                InkwellButton { size: 40; icon: "chevron"; turn: 90; label: qsTr("Previous look"); onPicked: bar.host.move(-1) }
                VisualsKey {
                    width: VisualsState.real ? 280 : 170
                    text: VisualsState.real ? Milkdrop.name : V.look(VisualsState.look).name
                    hint: bar.choosing ? qsTr("Put the looks away") : qsTr("Show all looks")
                    on: bar.choosing
                    onPicked: bar.choosing = !bar.choosing
                }
                InkwellButton { size: 40; icon: "chevron"; turn: -90; label: qsTr("Next look"); onPicked: bar.host.move(1) }
                InkwellButton { visible: VisualsState.real; size: 40; icon: "star"; on: Milkdrop.liked(Milkdrop.current); solid: on; label: on ? qsTr("Take out of the favourites") : qsTr("Add to the favourites"); onPicked: Milkdrop.like(Milkdrop.current) }
            }
            RowLayout {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                spacing: 2
                Item { Layout.fillWidth: true }
                VisualsKey { text: qsTr("Auto change"); checkable: true; on: VisualsState.auto; hint: (VisualsState.real ? qsTr("A new preset every %1 seconds, and with every song") : qsTr("A new look every %1 seconds, and with every song")).arg(VisualsState.every); onPicked: VisualsState.put("auto", !VisualsState.auto) }
                VisualsKey { visible: !VisualsState.real; text: qsTr("All colours"); checkable: true; on: VisualsState.all; hint: qsTr("Every colour in turn, not only the wallpaper’s"); onPicked: VisualsState.put("colours", VisualsState.all ? "wallpaper" : "all") }
                VisualsKey { text: qsTr("Calm"); checkable: true; on: VisualsState.calm; hint: qsTr("Slower and softer, without beats"); onPicked: VisualsState.put("calm", !VisualsState.calm) }
            }
        }
    }
}
