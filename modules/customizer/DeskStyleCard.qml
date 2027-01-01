pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import "../../services/shadow/ShadowLook.js" as SL

// DeskStyleCard — on HOME and at the end of THEME › SHADOWS: the whole desktop in one click, as three small pictures of it (Shadows.setStyle).
CustomizerCard {
    id: card
    title: qsTr("Desktop style")
    searchWords: "preset shadows only no borders no boxes panels widgets windows frameless lines style border bar windows only"
    description: qsTr("One click for all windows, widgets, panels and the bar's border. Shapes, colours and wallpaper stay as they are.")
    badge: styles.find(s => s.v === Shadows.style)?.t ?? qsTr("Your own mix")
    readonly property var styles: [
        { v: "shadows", t: qsTr("Only shadows"), d: qsTr("No lines, no boxes") },
        { v: "boxes", t: qsTr("Boxes"), d: qsTr("Widgets in boxes, no lines") },
        { v: "borders", t: qsTr("Borders"), d: qsTr("Boxes with lines around them") } ]

    RowLayout {
        Layout.fillWidth: true
        spacing: 8
        Repeater {
            model: card.styles
            Rectangle {
                id: tile
                required property var modelData
                readonly property bool active: Shadows.style === modelData.v
                readonly property bool lines: modelData.v === "borders"
                function pick() { Shadows.setStyle(modelData.v) }
                Layout.fillWidth: true; Layout.fillHeight: true; Layout.preferredWidth: 160
                implicitHeight: scene.height + words.implicitHeight + 24
                radius: Theme.corner(8)
                color: active ? Theme.elevated : Theme.base
                border.width: active || activeFocus ? 2 : hov.containsMouse ? 1 : 0
                border.color: active || activeFocus ? Theme.signal : Theme.textSecondary
                activeFocusOnTab: true
                Accessible.role: Accessible.RadioButton
                Accessible.name: modelData.t + ". " + modelData.d
                Accessible.checked: active
                Accessible.onPressAction: pick()
                Keys.onReturnPressed: pick()
                Keys.onEnterPressed: pick()
                Keys.onSpacePressed: pick()

                // a small desktop: one window, and one widget with the time
                Rectangle {
                    id: scene
                    anchors { top: parent.top; left: parent.left; right: parent.right; margins: 8 }
                    height: 84
                    radius: Theme.corner(5)
                    clip: true
                    gradient: Gradient {
                        GradientStop { position: 0; color: Qt.tint(Theme.text, Qt.rgba(Theme.prismPrimary.r, Theme.prismPrimary.g, Theme.prismPrimary.b, 0.35)) }
                        GradientStop { position: 1; color: Qt.tint(Theme.textSecondary, Qt.rgba(Theme.prismPrimary.r, Theme.prismPrimary.g, Theme.prismPrimary.b, 0.55)) }
                    }
                    readonly property var fall: Object.assign({}, SL.resolve({ look: "soft" }, 0.7, null, true), { range: 22, near: 0, y: 5, x: 0, alpha: 0.42 })
                    SoftShadow { spec: scene.fall; of: Qt.rect(win.x, win.y, win.width, win.height); radius: win.radius }
                    SoftShadow { visible: !clock.bare; spec: scene.fall; of: Qt.rect(clock.x, clock.y, clock.width, clock.height); radius: clock.radius }
                    Rectangle {
                        id: win
                        x: parent.width * 0.09; y: 14; width: parent.width * 0.42; height: 52
                        radius: Theme.corner(4); color: Theme.surface
                        border.width: tile.lines ? 1 : 0; border.color: Theme.signal
                        Column {
                            x: 7; y: 9; spacing: 6
                            Repeater { model: [0.72, 0.5, 0.62]; Rectangle { required property real modelData; width: (win.width - 14) * modelData; height: 3; radius: 1; color: Theme.textSecondary } }
                        }
                    }
                    Rectangle {
                        id: clock
                        readonly property bool bare: tile.modelData.v === "shadows"
                        x: parent.width * 0.60; y: 22; width: parent.width * 0.31; height: 36
                        radius: Theme.corner(4); color: bare ? "transparent" : Theme.surface
                        border.width: tile.lines ? 1 : 0; border.color: Theme.signal
                        Text {
                            anchors.centerIn: parent
                            text: "12:30"
                            color: clock.bare ? Theme.base : Theme.text
                            font { family: Theme.fontMono; pixelSize: Theme.sizeText; weight: Font.Bold }
                        }
                    }
                }
                ColumnLayout {
                    id: words
                    anchors { left: parent.left; right: parent.right; top: scene.bottom; margins: 8 }
                    spacing: 1
                    CustomizerLabel { text: tile.modelData.t; color: tile.active ? Theme.signal : Theme.text; font.pixelSize: Theme.sizeRead; font.weight: Font.Bold }
                    CustomizerLabel { Layout.fillWidth: true; text: tile.modelData.d; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead; wrapMode: Text.WordWrap }
                }
                MouseArea { id: hov; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: tile.pick() }
            }
        }
    }
    CustomizerLabel { text: qsTr("Borders around"); color: Theme.textSecondary; font.pixelSize: Theme.sizeText }
    GridLayout {
        id: around
        Component.onCompleted: Ui.registerSettingsControl(around, "row", qsTr("Borders around"))
        Component.onDestruction: Ui.unregisterSettingsEntry(around)
        Layout.fillWidth: true
        columns: width < 520 ? 3 : 5; uniformCellWidths: true
        columnSpacing: 4; rowSpacing: 4
        Repeater {
            model: [ { v: "bar", t: qsTr("Bar"), d: qsTr("The bars, and what opens from them") }, { v: "frame", t: qsTr("Screen frame"), d: qsTr("The frame around the whole screen, while it is on") }, { v: "windows", t: qsTr("App windows"), d: qsTr("The windows of your apps") },
                     { v: "widgets", t: qsTr("Widgets"), d: qsTr("Desktop widgets. A border needs a box, so if none has one they get theirs back") }, { v: "panels", t: qsTr("Panels"), d: qsTr("Launcher, notifications, Settings and other panels, and the buttons in them") } ]
            CustomizerChoice {
                required property var modelData
                text: modelData.t; hint: modelData.d
                active: Shadows.lined[modelData.v]
                onPicked: Shadows.setLines(modelData.v, !active)
            }
        }
    }
    CustomizerNote { text: qsTr("Click a part to give it a border or take it away. A picture above sets all of them again.") }
    CustomizerNote { text: qsTr("Switch back any time: every widget gets the box it had. One widget alone: Desktop › Widgets, edit, and select it.") }
}
