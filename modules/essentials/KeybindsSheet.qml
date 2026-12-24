pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.components
import qs.services

PanelWindow {
    id: root
    screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) || Quickshell.screens[0]
    visible: Ui.keybindsOpen
    implicitWidth: Math.min(780, (screen?.width || 812) - 32)
    implicitHeight: Math.min(560, (screen?.height || 592) - 32)
    exclusiveZone: 0
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "chameleon-keybinds"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    HyprlandFocusGrab {
        active: root.visible
        windows: [root]
        onCleared: Ui.keybindsOpen = false
    }
    Component.onCompleted: Qt.callLater(() => searchInput.forceActiveFocus())
    property string category: ""
    readonly property var matches: {
        const words = searchInput.text.toLowerCase().split(/[+\s]+/).filter(Boolean)
        const filter = KeybindsService.categories.includes(category) ? category : ""
        return KeybindsService.binds.filter(b => {
            if (filter && b.category !== filter) return false
            const haystack = [b.combo, b.description, b.category, b.submap, b.dispatcher, b.arg].join(" ").toLowerCase()
            return words.every(w => haystack.includes(w))
        })
    }

    component Label: Text {
        textFormat: Text.PlainText
        font.family: Theme.fontMono
        font.pixelSize: Theme.sizeMd
        color: Theme.text
        elide: Text.ElideRight
    }
    component Chip: Rectangle {
        id: chip
        required property string caption
        property string actionName: caption
        property bool selected: false
        signal picked()
        implicitWidth: chipText.implicitWidth + 18
        implicitHeight: 24
        radius: Theme.corner(7)
        color: selected ? Theme.signal : hit.containsMouse ? Theme.elevated : Theme.surface
        border.width: 1
        border.color: hit.activeFocus ? Theme.text : selected ? Theme.signal : Theme.hairline
        Behavior on color { ColorAnimation { duration: Theme.animMs(110) } }
        Label {
            id: chipText
            anchors.centerIn: parent
            text: chip.caption
            font.pixelSize: Theme.sizeSm
            font.bold: true
            color: chip.selected ? Theme.base : Theme.text
        }
        PanelAction {
            id: hit
            anchors.fill: parent
            label: chip.actionName
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            Accessible.selected: chip.selected
            onActivated: chip.picked()
        }
    }

    AdaptiveContainer {
        anchors.fill: parent
        barId: "top"
        radius: Theme.corner(10); chamfer: Math.min(inh("chamferSize", 0), 8)
        fillMode: inh("fill", "glass") === "none" ? "glass" : inh("fill", "glass")
        panelOpacity: inh("opacity", 0.86)
        borderMode: "hairline"
        Keys.onEscapePressed: Ui.keybindsOpen = false
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 10
            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Label {
                    text: qsTr("KEYBINDS // CHEAT SHEET")
                    font.pixelSize: Theme.sizeLg
                    font.bold: true
                    font.letterSpacing: 1
                }
                Rectangle {
                    implicitWidth: countText.implicitWidth + 16
                    implicitHeight: 20
                    color: Theme.elevated
                    radius: 10
                    Label {
                        id: countText
                        anchors.centerIn: parent
                        text: qsTr("%1 BINDS").arg(root.matches.length)
                        font.pixelSize: Theme.sizeSm
                        color: Theme.textSecondary
                    }
                }
                Item { Layout.fillWidth: true }
                Chip {
                    caption: KeybindsService.busy ? "…" : "↻"
                    actionName: qsTr("Refresh shortcuts")
                    enabled: !KeybindsService.busy
                    onPicked: KeybindsService.refresh()
                }
                Chip { caption: "ESC"; actionName: qsTr("Close shortcuts"); onPicked: Ui.keybindsOpen = false }
            }
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 36
                radius: Theme.corner(7)
                color: Theme.surface
                border.width: 1
                border.color: searchInput.activeFocus ? Theme.signal : Theme.hairline
                TextInput {
                    id: searchInput
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    verticalAlignment: TextInput.AlignVCenter
                    clip: true
                    activeFocusOnTab: true
                    font.family: Theme.font
                    font.pixelSize: Theme.sizeLg
                    color: Theme.text
                    selectionColor: Theme.signal
                    selectedTextColor: Theme.base
                    Accessible.name: qsTr("Search shortcuts")
                    Keys.onEscapePressed: Ui.keybindsOpen = false
                    Keys.onDownPressed: list.incrementCurrentIndex()
                    Keys.onUpPressed: list.decrementCurrentIndex()
                    Label {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: !searchInput.text && !searchInput.preeditText
                        text: qsTr("Search shortcuts, actions or keys…")
                        color: Theme.textSecondary
                    }
                }
            }
            Flow {
                Layout.fillWidth: true
                spacing: 4
                Repeater {
                    model: [""].concat(KeybindsService.categories)
                    delegate: Chip {
                        required property string modelData
                        caption: modelData ? modelData.toUpperCase() : qsTr("ALL")
                        selected: modelData === (KeybindsService.categories.includes(root.category) ? root.category : "")
                        onPicked: { root.category = modelData; searchInput.forceActiveFocus() }
                    }
                }
            }
            Label { visible: !!KeybindsService.error; text: KeybindsService.error; color: Theme.textSecondary }
            ListView {
                id: list
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                model: root.matches
                boundsBehavior: Flickable.StopAtBounds
                highlightMoveDuration: Theme.animMs(100)
                Controls.ScrollBar.vertical: ChameleonScrollBar {}
                onModelChanged: { currentIndex = -1; positionViewAtBeginning() }
                Label {
                    anchors.centerIn: parent
                    visible: !list.count && !KeybindsService.error
                    text: KeybindsService.busy ? qsTr("Loading shortcuts…") : qsTr("No matching shortcuts")
                    color: Theme.textSecondary
                }
                delegate: Rectangle {
                    id: entry
                    required property var modelData
                    width: list.width - 10
                    height: 36
                    radius: Theme.corner(5)
                    color: ListView.isCurrentItem || hover.hovered ? Theme.surface : "transparent"
                    HoverHandler { id: hover }
                    Accessible.role: Accessible.ListItem
                    Accessible.name: [modelData.combo, modelData.description, modelData.category].join(", ")
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 4
                        anchors.rightMargin: 4
                        spacing: 10
                        Row {
                            Layout.preferredWidth: Math.max(218, implicitWidth)
                            spacing: 4
                            Repeater {
                                model: entry.modelData.mods.concat([entry.modelData.key])
                                delegate: Rectangle {
                                    id: cap
                                    required property string modelData
                                    width: Math.min(132, Math.max(22, keyLabel.implicitWidth + 12))
                                    height: 22
                                    radius: Theme.corner(5)
                                    color: Theme.elevated
                                    border.width: 1
                                    border.color: Theme.hairline
                                    Label {
                                        id: keyLabel
                                        anchors.centerIn: parent
                                        width: parent.width - 8
                                        horizontalAlignment: Text.AlignHCenter
                                        text: cap.modelData
                                        font.bold: true
                                        font.pixelSize: Theme.sizeSm
                                        color: cap.modelData === "SUPER" ? Theme.prismPrimary : Theme.text
                                    }
                                }
                            }
                        }
                        Label { Layout.fillWidth: true; text: entry.modelData.description; textFormat: Text.PlainText }
                        Rectangle {
                            implicitWidth: categoryText.implicitWidth + 16
                            implicitHeight: 20
                            radius: 10
                            color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.06)
                            Label {
                                id: categoryText
                                anchors.centerIn: parent
                                text: entry.modelData.category
                                font.pixelSize: Theme.sizeSm
                                color: Theme.textSecondary
                            }
                        }
                    }
                }
            }
        }
    }
}
