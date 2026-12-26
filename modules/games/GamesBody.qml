pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import qs.modules.bento
import qs.modules.island

// GamesBody — the game launcher that opens from the bar's gamepad (BarPopoutStage and the standalone GamesPopup): the chosen
// game large on top, a shelf of covers below. Typing searches at once; ← → or the mouse wheel choose, Enter plays.
ColumnLayout {
    id: root
    property var popouts: null
    property bool active: true
    property bool cockpit: false
    property real screenW: popouts && popouts.width > 0 ? popouts.width : 1920
    property real maxH: popouts ? popouts.maxBodyH : 460
    readonly property real panelW: Math.min(744, screenW - 80)
    signal done()
    onDone: if (popouts) popouts.close()

    property string tab: "recent"
    readonly property var list: GameLibrary.shown(tab, field.text)
    property string chosenId: ""
    readonly property int at: Math.max(0, list.findIndex(g => g.id === chosenId))
    readonly property var game: list.length ? list[at] : null
    function choose(i) {
        if (!list.length) return
        chosenId = list[Math.max(0, Math.min(list.length - 1, i))].id
        glide.stop()
        const from = shelf.contentX
        shelf.positionViewAtIndex(at, ListView.Contain)
        if (shelf.contentX === from) return
        glide.to = shelf.contentX; shelf.contentX = from; glide.start()
    }
    property real rolled: 0                      // a touchpad sends a notch (120) in small parts
    function roll(e) {
        const d = e.angleDelta.y || e.angleDelta.x
        rolled = rolled * d < 0 ? d : rolled + d
        const n = Math.trunc(rolled / 120)
        if (n) { rolled -= n * 120; choose(at - n) }
    }
    function opened() {
        field.text = ""; GameLibrary.error = ""
        tab = GameLibrary.pins.length && !GameLibrary.games.some(g => g.last > 0) ? "pinned" : "recent"
        chosenId = GameLibrary.runId || ""
        glide.stop(); rolled = 0
        shelf.positionViewAtBeginning()
        focusSoon.restart()
    }
    onActiveChanged: if (active) opened()
    Component.onCompleted: if (active) opened()
    onListChanged: Qt.callLater(() => { glide.stop(); shelf.positionViewAtIndex(root.at, ListView.Contain) })
    Timer { id: focusSoon; interval: 60; onTriggered: if (root.active) field.forceActiveFocus() }
    Connections { target: GameLibrary; function onLaunched() { if (root.active) leave.restart() } }
    Timer { id: leave; interval: 1200; onTriggered: if (root.active) root.done() }   // it is on its way: leave the screen to it, the gamepad shows the rest
    UsersDemand { service: GameLibrary; active: root.active }

    spacing: 8

    GameHero {
        id: hero
        visible: !!root.game
        game: root.game
        Layout.fillWidth: true
        implicitHeight: Math.max(150, Math.min(236, root.maxH - 226))
        onDone: root.done()
        WheelHandler { acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad; onWheel: e => root.roll(e) }
    }
    ColumnLayout {   // nothing to show: say why, and what to do
        visible: !root.game
        Layout.fillWidth: true; Layout.topMargin: 16; Layout.bottomMargin: 8
        spacing: 8
        Item { Layout.alignment: Qt.AlignHCenter; Layout.preferredWidth: 28; Layout.preferredHeight: 28; LineIcon { width: 28; height: 28; name: "gamepad"; color: Theme.textSecondary } }
        BentoLabel {
            Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; font.pixelSize: Theme.sizeLg
            text: field.text ? qsTr("No game is called \"%1\"").arg(field.text) : root.tab === "pinned" && GameLibrary.games.length ? qsTr("Nothing pinned yet. Choose a game and press its star.")
                : !GameLibrary.checked ? qsTr("Looking for your games") : qsTr("No games found yet. Steam, Heroic, Lutris and Anker Launcher games show up on their own. For games in a folder, add that folder.")
        }
        IslandButton { visible: GameLibrary.checked && !GameLibrary.games.length; Layout.alignment: Qt.AlignHCenter; text: qsTr("ADD A FOLDER"); onActivated: root.settings() }
    }
    BentoFault { message: GameLibrary.error }

    function settings() { root.done(); Ui.settingsTab = "panels/games"; Ui.settingsOpen = true }

    RowLayout {
        Layout.fillWidth: true
        spacing: 6
        Repeater {
            model: [{ v: "recent", t: qsTr("RECENT") }, { v: "pinned", t: qsTr("PINNED") }, { v: "all", t: qsTr("ALL %1").arg(GameLibrary.games.length || "") }]
            IslandButton {
                required property var modelData
                text: modelData.t
                implicitHeight: 28
                selected: !field.text && root.tab === modelData.v
                onActivated: { field.text = ""; root.tab = modelData.v; root.chosenId = ""; field.forceActiveFocus() }
            }
        }
        Item { Layout.fillWidth: true }
        Rectangle {
            Layout.preferredWidth: 220; implicitHeight: 28
            radius: Theme.corner(6)
            color: Theme.base
            border.width: 1; border.color: field.activeFocus ? Theme.signal : Theme.hairline
            LineIcon { x: 8; anchors.verticalCenter: parent.verticalCenter; width: 13; height: 13; name: "lens"; color: Theme.textSecondary }
            TextInput {
                id: field
                anchors { fill: parent; leftMargin: 24; rightMargin: 8 }
                verticalAlignment: TextInput.AlignVCenter
                clip: true; maximumLength: 64; selectByMouse: true
                color: Theme.text; selectionColor: Theme.signal; selectedTextColor: Theme.base
                font { family: Theme.font; features: Theme.fontFeatures; pixelSize: Theme.sizeMd }
                activeFocusOnTab: true
                Accessible.role: Accessible.EditableText
                Accessible.name: qsTr("Find a game")
                onTextChanged: root.chosenId = ""
                Keys.onPressed: e => {
                    if (e.key === Qt.Key_Left) root.choose(root.at - 1)
                    else if (e.key === Qt.Key_Right) root.choose(root.at + 1)
                    else if (e.key === Qt.Key_Home) root.choose(0)
                    else if (e.key === Qt.Key_End) root.choose(root.list.length - 1)
                    else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) hero.play()
                    else if (e.key === Qt.Key_Escape && field.text) field.text = ""
                    else return
                    e.accepted = true
                }
                BentoLabel { visible: !field.text; anchors.verticalCenter: parent.verticalCenter; text: qsTr("Type to find"); font.pixelSize: Theme.sizeMd; font.weight: Font.Normal; color: Theme.textSecondary }
            }
        }
        IslandButton { implicitWidth: 28; implicitHeight: 28; label: qsTr("Game settings"); onActivated: root.settings(); LineIcon { anchors.centerIn: parent; width: 14; height: 14; name: "gear"; color: Theme.text } }
    }

    ListView {
        id: shelf
        visible: root.list.length > 0
        Layout.fillWidth: true
        implicitHeight: 150
        orientation: ListView.Horizontal
        spacing: 4
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: root.list
        delegate: GameCover {
            required property int index
            required property var modelData
            game: modelData
            chosen: root.at === index
            pinned: GameLibrary.pins.includes(modelData.id)
            playing: GameLibrary.runId === modelData.id
            onPicked: { root.chosenId = modelData.id; field.forceActiveFocus() }
            onPlayed: { root.chosenId = modelData.id; hero.play() }
        }
        onMovementStarted: glide.stop()
        NumberAnimation { id: glide; target: shelf; property: "contentX"; duration: Theme.animMs(160); easing.type: Easing.OutCubic }
        WheelHandler { acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad; onWheel: e => root.roll(e) }
    }
    KeyHints { Layout.fillWidth: true; hints: [{ k: "←→", t: qsTr("or wheel: choose") }, { k: "Enter", t: qsTr("play") }, { k: "Esc", t: qsTr("close") }] }
}
