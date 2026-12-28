import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.inkwell
import "Milkdrop.js" as M

// MilkdropList — the MilkDrop presets in the visualiser screen's controls: which ones, a search, and the list with a star for
// your favourites.
ColumnLayout {
    id: list
    required property var host                   // VisualsScreen
    readonly property var found: M.search(Milkdrop.pool, field.text)
    spacing: 8
    function reveal() { const i = list.found.findIndex(p => p.path === Milkdrop.current); if (i >= 0) rows.positionViewAtIndex(i, ListView.Center) }
    Component.onCompleted: Qt.callLater(list.reveal)

    Flow {
        Layout.fillWidth: true
        spacing: 2
        VisualsKey { height: 34; text: qsTr("All"); strong: Milkdrop.only === ""; onPicked: Milkdrop.narrow("") }
        VisualsKey { height: 34; text: qsTr("Favourites"); enabled: Object.keys(Milkdrop.favourites).length > 0; opacity: enabled ? 1 : 0.45; strong: Milkdrop.only === "*"; onPicked: Milkdrop.narrow("*") }
        Repeater {
            model: Milkdrop.folders
            VisualsKey { required property string modelData; height: 34; text: modelData; strong: Milkdrop.only === modelData; onPicked: Milkdrop.narrow(modelData) }
        }
    }
    RowLayout {
        Layout.fillWidth: true
        Layout.leftMargin: 12; Layout.rightMargin: 4
        spacing: 12
        Item {
            Layout.fillWidth: true
            implicitHeight: 34
            TextInput {
                id: field
                anchors.fill: parent
                verticalAlignment: TextInput.AlignVCenter
                color: Theme.text
                selectionColor: Theme.signal
                font.family: Theme.font
                font.pixelSize: InkwellState.textMain
                clip: true
                activeFocusOnTab: true
                Accessible.role: Accessible.EditableText
                Accessible.name: qsTr("Search the presets")
                onTextChanged: { rows.positionViewAtBeginning(); list.host.wake() }
                Keys.onReturnPressed: if (list.found.length) Milkdrop.play(list.found[0].path)
                Keys.onEscapePressed: e => { if (field.text) field.text = ""; else e.accepted = false }
                Keys.onDownPressed: { rows.currentIndex = 0; rows.forceActiveFocus() }
                Component.onCompleted: forceActiveFocus()
            }
            Text {
                anchors.fill: field
                verticalAlignment: Text.AlignVCenter
                visible: field.text === ""
                text: qsTr("Search by name or by who made it")
                color: Theme.textSecondary
                font: field.font
                Accessible.ignored: true
            }
            Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: field.activeFocus ? 2 : 1; color: field.activeFocus ? Theme.signal : Theme.hairline }
        }
        Text { textFormat: Text.PlainText; text: list.found.length === 1 ? qsTr("1 preset") : qsTr("%1 presets").arg(list.found.length.toLocaleString(Qt.locale(), "f", 0)); color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: InkwellState.textSub }
        VisualsKey { text: qsTr("Shuffle"); checkable: true; on: Milkdrop.shuffle; hint: qsTr("Any preset next, not the one below"); onPicked: Milkdrop.mix(!Milkdrop.shuffle) }
    }
    ListView {
        id: rows
        Layout.fillWidth: true
        Layout.preferredHeight: 216
        clip: true
        model: list.found
        reuseItems: true
        boundsBehavior: Flickable.StopAtBounds
        activeFocusOnTab: true
        Accessible.role: Accessible.List
        Accessible.name: qsTr("Presets")
        Keys.onReturnPressed: if (list.found[currentIndex]) Milkdrop.play(list.found[currentIndex].path)
        Keys.onSpacePressed: if (list.found[currentIndex]) Milkdrop.play(list.found[currentIndex].path)
        delegate: MilkdropRow { width: rows.width; chosen: rows.activeFocus && ListView.isCurrentItem }
    }
}
