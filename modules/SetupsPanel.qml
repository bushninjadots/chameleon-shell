pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import qs.components

// SetupsPanel — Super+U: pick a workspace setup from ~/.config/hypr/setups.json (code, gaming, study, chill).
// Lists with `setup.py list`, launches with `setup.py <id>` (the script opens the apps and turns on its modes).
// Keyboard: ↑↓ / JK / Tab to select, Enter to launch, Esc closes.
Scope {
    id: root
    readonly property string script: Quickshell.env("HOME") + "/.config/hypr/scripts/setup.py"
    readonly property var screenNow: {
        const m = Hyprland.focusedMonitor
        return Quickshell.screens.find(s => m && s.name === m.name) || Quickshell.screens[0]
    }
    property var setups: []
    property int currentIndex: 0
    property string error: ""

    function move(d) { const n = setups.length; if (n) currentIndex = (currentIndex + d + n) % n }
    function launch(i) {
        const s = setups[i]
        if (!s) return
        Ui.setupsOpen = false
        Quickshell.execDetached(["python3", root.script, s.id])
    }

    Connections {
        target: Ui
        function onSetupsOpenChanged() {
            if (!Ui.setupsOpen) return
            root.currentIndex = 0
            lister.running = true
            keyBox.forceActiveFocus()
        }
    }
    Process {
        id: lister
        command: ["python3", root.script, "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.setups = JSON.parse(text); root.error = "" }
                catch (e) { root.setups = []; root.error = "setups.json unreadable" }
            }
        }
        onExited: code => { if (code !== 0) root.error = "setup.py failed (" + code + ")" }
    }

    component Label: ChamLabel {}

    PanelWindow {
        id: win
        visible: Ui.setupsOpen
        screen: root.screenNow
        implicitWidth: 360
        implicitHeight: Math.max(60, Math.round(frame.implicitHeight))
        exclusiveZone: 0
        color: "transparent"
        WlrLayershell.namespace: "chameleon-setups"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

        HyprlandFocusGrab { windows: [win]; active: win.visible; onCleared: Ui.setupsOpen = false }

        HudFrame {
            id: frame
            width: win.implicitWidth
            frameStyle: (ShellState.bar("top").shape || "") === "notch" ? "cockpit" : "hairline"

            ColumnLayout {
                width: frame.width - frame.padding * 2
                spacing: Theme.spaceSm
                PanelHeader {
                    Layout.fillWidth: true
                    eyebrow: "SYS.SETUPS"
                    title: qsTr("Setups")
                    onCloseRequested: Ui.setupsOpen = false
                }
                Item {
                    id: keyBox
                    Layout.fillWidth: true
                    Layout.preferredHeight: col.implicitHeight
                    focus: true
                Keys.onUpPressed: root.move(-1)
                Keys.onDownPressed: root.move(1)
                Keys.onTabPressed: root.move(1)
                Keys.onBacktabPressed: root.move(-1)
                Keys.onReturnPressed: root.launch(root.currentIndex)
                Keys.onEnterPressed: root.launch(root.currentIndex)
                Keys.onEscapePressed: Ui.setupsOpen = false
                Keys.onPressed: e => {
                    if (e.key === Qt.Key_K) { root.move(-1); e.accepted = true }
                    else if (e.key === Qt.Key_J) { root.move(1); e.accepted = true }
                }

                ColumnLayout {
                    id: col
                    width: parent.width
                    spacing: Theme.spaceXs

                    Label {
                        visible: root.error.length > 0 || root.setups.length === 0
                        text: root.error || (lister.running ? "LOADING…" : "NO SETUPS IN ~/.config/hypr/setups.json")
                        color: root.error ? Theme.warningInk : Theme.muted
                    }

                    Repeater {
                        model: root.setups
                        Rectangle {
                            id: row
                            required property var modelData
                            required property int index
                            readonly property bool selected: index === root.currentIndex
                            Layout.fillWidth: true
                            implicitHeight: 34
                            color: selected ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.14)
                                 : (rowMouse.containsMouse ? Theme.surface : Theme.base)
                            border.width: 1
                            border.color: selected ? Theme.signal : Theme.hairline
                            Rectangle { visible: row.selected; width: 2; height: parent.height; color: Theme.signal }

                            Label {
                                x: 10; anchors.verticalCenter: parent.verticalCenter
                                text: "[" + (row.index + 1) + "]"
                                color: row.selected ? Theme.signalInk : Theme.muted
                            }
                            Column {
                                x: 40; anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - 50
                                spacing: Theme.spaceXxs
                                Label { text: String(row.modelData.name || row.modelData.id).toUpperCase(); color: row.selected ? Theme.text : Theme.textSecondary }
                                Label {
                                    width: parent.width; elide: Text.ElideRight
                                    text: (row.modelData.desc || "") + ((row.modelData.modes || []).length ? "  ·  +" + row.modelData.modes.join(" +").toUpperCase() : "")
                                    color: Theme.muted; font.pixelSize: Theme.sizeXs; font.weight: Font.Normal
                                }
                            }
                            MouseArea {
                                id: rowMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onEntered: root.currentIndex = row.index
                                onClicked: root.launch(row.index)
                            }
                            Accessible.role: Accessible.Button
                            Accessible.name: "Launch setup " + String(row.modelData.name || row.modelData.id)
                            Accessible.onPressAction: root.launch(row.index)
                        }
                    }
                }
                }
                KeyHints {
                    Layout.fillWidth: true
                    hints: [{ k: "↑↓/JK", t: qsTr("choose") }, { k: "⏎", t: qsTr("launch") }, { k: "Esc", t: qsTr("close") }]
                }
            }
        }
    }
}
