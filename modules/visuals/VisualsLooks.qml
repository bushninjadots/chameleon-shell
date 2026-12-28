import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.inkwell
import "Visuals.js" as V

// VisualsLooks — what can play on the visualiser screen, in a slim panel at its side, so the picture stays in view while you
// choose: the shell's own looks on one page, the MilkDrop presets on the other.
Rectangle {
    id: looks
    required property var host                   // VisualsScreen
    property bool own: !VisualsState.real        // the shell's own looks are the page on show
    property real room: 600                      // the height there is
    height: looks.own ? Math.min(looks.room, col.implicitHeight + 16) : looks.room
    radius: Theme.corner(8) + 12
    color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.88)
    border.width: 1
    border.color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.18)
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton; onWheel: w => w.accepted = true }
    Connections { target: VisualsState; function onRealChanged() { looks.own = !VisualsState.real } }

    ColumnLayout {
        id: col
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 8 }
        height: looks.own ? implicitHeight : looks.height - 16
        spacing: 8
        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            VisualsKey { Layout.fillWidth: true; Layout.preferredWidth: 1; text: qsTr("Own looks"); on: looks.own; hint: qsTr("The eight that come with the shell"); onPicked: looks.own = true }
            VisualsKey { Layout.fillWidth: true; Layout.preferredWidth: 1; text: qsTr("MilkDrop"); on: !looks.own; hint: qsTr("Thousands of real presets, made by fans"); onPicked: { looks.own = false; if (Milkdrop.there && !VisualsState.real) { VisualsState.strikes = 0; looks.host.pick("milkdrop") } } }
        }
        Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Theme.hairline }
        GridLayout {
            visible: looks.own
            Layout.fillWidth: true
            columns: 2
            columnSpacing: 6; rowSpacing: 6
            Repeater {
                model: V.looks(InkLevel.off)
                VisualsKey {
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    text: modelData.name
                    strong: !VisualsState.real && VisualsState.look === modelData.id
                    onPicked: looks.host.pick(modelData.id)
                }
            }
        }
        Text {
            visible: VisualsState.strikes >= 3
            Layout.fillWidth: true
            Layout.margins: 8
            wrapMode: Text.Wrap
            textFormat: Text.PlainText
            text: "[!] " + qsTr("The program that draws the MilkDrop presets stopped three times.")
            color: Theme.warning
            font.family: Theme.font
            font.pixelSize: InkwellState.textSub
        }
        Text {
            visible: !looks.own && !Milkdrop.there
            Layout.fillWidth: true
            Layout.margins: 8
            wrapMode: Text.Wrap
            textFormat: Text.PlainText
            text: qsTr("Thousands of real MilkDrop presets, made by fans over twenty years. They are an extra: about 15 MB to download. A terminal opens and may ask for your password.")
            color: Theme.text
            font.family: Theme.font
            font.pixelSize: InkwellState.textSub
        }
        VisualsKey { visible: !looks.own && !Milkdrop.there; Layout.fillWidth: true; strong: true; text: qsTr("Get the MilkDrop presets"); onPicked: { Milkdrop.fetch(); looks.host.closeAsked() } }
        Loader {
            Layout.fillWidth: true
            Layout.fillHeight: true
            active: !looks.own && VisualsState.real
            visible: active
            sourceComponent: MilkdropList { host: looks.host }
        }
        Item { visible: !looks.own && !VisualsState.real; Layout.fillHeight: true }
    }
}
