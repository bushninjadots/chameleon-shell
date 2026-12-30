pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components
import "ApartMath.js" as AM

// ApartSearch — the line you type on, and what it finds. The same index as the window's search (SettingsIndex.js); the layer
// of the picked result lifts out of the stack. Empty, a press on it lists what people look for (ApartCommon).
Item {
    id: root
    required property var stage
    readonly property var hits: Ui.settingsSearchResults.slice(0, 7)
    readonly property bool on: stage.searching
    // as high as what it shows: Qt may stop asking an item's children for the mouse where it is outside the item
    readonly property real line: Math.max(34, input.implicitHeight + 14)
    height: on ? found.y + found.height : line
    function take(t) { input.forceActiveFocus(); if (t) { input.text = Ui.settingsQuery + t; root.put(input.text) } input.cursorPosition = input.text.length; Qt.callLater(stage.panel.beginPreloadTabs) }
    function put(t) { stage.listing = false; Ui.settingsQuery = t; Ui.settingsIndex = 0; Ui.settingsSearchError = "" }
    function move(by) { const n = on ? hits.length : 0; if (n) Ui.settingsIndex = (Ui.settingsIndex + by + n) % n; return n > 0 }
    function layerOf(e) { return e ? AM.layerOf(e.tab, e.section || "") : -1 }
    // "Screen frame, Bar": a name like "Height" says nothing without its card
    function placeOf(e) {
        if (e.kind === "door") return e.place ? qsTr("Opens %1").arg(e.place) : qsTr("Opens it")
        const i = layerOf(e), layer = i < 0 ? qsTr("Quick switches") : AM.LAYERS[i].t
        return !e.card || e.card === e.label || e.card === layer ? layer : e.card + ", " + layer
    }
    function open(n) {
        if (!root.hits[n]) return
        if (root.hits[n].kind === "door") { stage.panel.jump(n); return }
        stage.peek = false; stage.mode = "one"
        stage.panel.jump(n)
        Qt.callLater(stage.panel.focusWords)
    }
    readonly property int picked: on ? layerOf(hits[Ui.settingsIndex]) : -1
    onPickedChanged: if (stage.mode === "apart") stage.hot = picked

    Text {
        anchors { left: input.left; right: input.right; verticalCenter: input.verticalCenter }
        visible: input.text === ""
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
        text: qsTr("Type what you want to change")
        color: Theme.textSecondary
        font: input.font
    }
    TextInput {
        id: input
        anchors { left: parent.left; right: parent.right; leftMargin: 8; rightMargin: 8 }
        y: (root.line - height) / 2
        horizontalAlignment: TextInput.AlignHCenter
        activeFocusOnTab: true
        clip: true
        maximumLength: 256
        color: Theme.text
        selectionColor: Theme.signal; selectedTextColor: Theme.base
        font { family: Theme.font; pixelSize: Theme.sizeTitle }
        text: Ui.settingsQuery
        TapHandler { onTapped: if (input.text === "") root.stage.listing = true }
        Accessible.role: Accessible.EditableText
        Accessible.name: qsTr("Search settings")
        onTextEdited: root.put(text)
        Connections { target: Ui; function onSettingsQueryChanged() { if (input.text !== Ui.settingsQuery) input.text = Ui.settingsQuery } }
        Keys.onDownPressed: e => { if (!root.move(1)) e.accepted = false }
        Keys.onUpPressed: e => { if (!root.move(-1)) e.accepted = false }
        Keys.onReturnPressed: e => { if (root.on) root.open(Ui.settingsIndex); else e.accepted = false }
        Keys.onEnterPressed: e => { if (root.on) root.open(Ui.settingsIndex); else e.accepted = false }
        Keys.onEscapePressed: { if (root.stage.listing) { root.stage.listing = false; return } const had = text !== ""; root.put(""); if (root.stage.mode === "one") root.stage.panel.focusWords(); else if (had || root.stage.mode !== "apart") root.stage.forceActiveFocus(); else root.stage.back() }
    }
    Rectangle { y: root.line - 1; width: parent.width; height: 1; color: input.activeFocus ? Theme.signal : Qt.alpha(Theme.text, 0.3) }

    Rectangle {
        id: found
        y: root.line + 6; width: parent.width
        visible: root.on
        height: list.implicitHeight + 12
        radius: Theme.corner(8)
        color: Theme.surface
        border.width: 1; border.color: Theme.outline
        MouseArea { anchors.fill: parent; hoverEnabled: true; Accessible.ignored: true }      // the sheets under it stay as they are
        Column {
            id: list
            x: 6; y: 6; width: parent.width - 12
            Repeater {
                model: root.on ? root.hits : []
                Rectangle {
                    id: hit
                    required property var modelData
                    required property int index
                    readonly property bool lit: index === Ui.settingsIndex
                    width: list.width; height: Math.max(32, name.implicitHeight + 14)
                    radius: Theme.corner(4)
                    color: lit ? Qt.alpha(Theme.signal, 0.16) : "transparent"
                    Accessible.role: Accessible.Button
                    Accessible.name: modelData.label
                    Accessible.description: where.text
                    Accessible.onPressAction: root.open(index)
                    Text { id: name; anchors { left: parent.left; leftMargin: 10; right: where.left; rightMargin: 12; verticalCenter: parent.verticalCenter } elide: Text.ElideRight; text: hit.modelData.label; color: Theme.text; font { family: Theme.font; pixelSize: Theme.sizeText } }
                    Text { id: where; width: Math.min(implicitWidth, hit.width * 0.5); elide: Text.ElideRight; anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter } text: root.placeOf(hit.modelData); color: Theme.textSecondary; font { family: Theme.font; pixelSize: Theme.sizeRead } }
                    MouseArea { anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; Accessible.ignored: true; onEntered: Ui.settingsIndex = hit.index; onClicked: root.open(hit.index) }
                }
            }
            Text {
                textFormat: Text.PlainText
                visible: root.on && root.hits.length === 0
                width: parent.width; padding: 8; wrapMode: Text.Wrap
                text: root.stage.panel.allTabsLoaded ? qsTr("Nothing is called “%1”. Try another word.").arg(Ui.settingsQuery.trim()) : qsTr("Looking…")
                color: Theme.textSecondary
                font { family: Theme.font; pixelSize: Theme.sizeText }
            }
        }
    }
}
