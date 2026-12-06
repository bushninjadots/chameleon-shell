pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// CanvasSearchBar — Chameleon HudFrame + Launcher/Deck ">" search bar integrated into the top of the Spatial Canvas.
Item {
    id: bar

    required property Item host
    readonly property bool resultsOpen: host.query.trim().length > 0 || host.searchTab !== "ALL"
    readonly property alias inputFocused: searchInput.activeFocus
    readonly property var visibleMatches: (host.matches || []).slice(0, 6)
    readonly property string modeLabel: host.editMode ? qsTr("WS.CANVAS // EDIT & LIVE TILING")
                                      : host.hudOpen ? qsTr("WS.CANVAS // CONTROLS HUD")
                                      : qsTr("WS.CANVAS // OVERVIEW")
    function focusInput() { searchInput.forceActiveFocus() }
    function blurInput() { host.forceActiveFocus() }

    width: Math.min(920, Math.max(540, parent ? parent.width - 48 : 920))
    implicitHeight: mainCol.implicitHeight + 20
    height: implicitHeight

    CanvasSurface {
        anchors.fill: parent
        active: searchInput.activeFocus || bar.resultsOpen || host.editMode || host.hudOpen
        bgAlpha: 0.94
    }

    // Centered top 2px signal accent tick matching HudFrame / Deck look
    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        y: 0; width: 28; height: 2
        color: Theme.signal
    }

    ColumnLayout {
        id: mainCol
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12; topMargin: 8 }
        spacing: 7

        // Header tag + output monitor meta
        RowLayout {
            Layout.fillWidth: true
            Text {
                text: bar.modeLabel
                font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold; font.letterSpacing: 1.4
                color: Theme.signal
            }
            Item { Layout.fillWidth: true }
            Text {
                text: host.outputMeta
                font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs; font.letterSpacing: 1
                color: Theme.textSecondary
            }
        }

        // Prompt box + mode tabs + canvas quick tools
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 30
                color: Theme.base
                border.width: host.faultline ? 0 : 1
                border.color: searchInput.activeFocus ? Theme.signal : Theme.hairline

                Rectangle {
                    visible: host.faultline
                    x: 0; y: 0; width: 2; height: parent.height
                    color: Theme.signal
                }

                RowLayout {
                    anchors { fill: parent; leftMargin: 9; rightMargin: 9 }
                    spacing: 6

                    Text {
                        text: ">"
                        font.family: Theme.fontMono; font.pixelSize: Theme.sizeMd; font.weight: Font.Bold
                        color: Theme.signal
                    }

                    TextInput {
                        id: searchInput
                        Layout.fillWidth: true
                        color: Theme.text
                        selectionColor: Theme.signal
                        selectedTextColor: Theme.base
                        font.family: Theme.fontMono; font.pixelSize: Theme.sizeMd
                        clip: true
                        text: host.query
                        onTextChanged: if (host.query !== text) host.query = text
                        Accessible.role: Accessible.EditableText
                        Accessible.name: qsTr("Search workspaces, windows, apps and commands")

                        Keys.onPressed: e => {
                            if (host.handleKey(e, true)) e.accepted = true
                        }

                        Text {
                            visible: searchInput.text.length === 0
                            anchors.verticalCenter: parent.verticalCenter
                            text: qsTr("/ TO SEARCH WORKSPACES, WINDOWS, APPS...")
                            color: Theme.textSecondary
                            font.family: Theme.fontMono; font.pixelSize: Theme.sizeSm
                        }
                    }

                    Text {
                        visible: host.query.length > 0 || host.searchTab !== "ALL"
                        text: bar.visibleMatches.length > 0 ? qsTr("%1 HIT").arg(host.matches.length) + (host.matches.length === 1 ? "" : "S") : qsTr("NONE")
                        font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs; font.letterSpacing: 0.8
                        color: bar.visibleMatches.length > 0 ? Theme.signal : Theme.warning
                    }
                }
            }

            // Solid-signal mode tabs: ALL | WIN | APPS | CMD
            Repeater {
                model: ["ALL", "WIN", "APPS", "CMD"]
                Rectangle {
                    id: tabBtn
                    required property string modelData
                    readonly property bool on: bar.host.searchTab === modelData
                    Layout.preferredWidth: tabTxt.implicitWidth + 14
                    Layout.preferredHeight: 24
                    color: on ? Theme.signal : Theme.elevated
                    border.width: bar.host.faultline ? 0 : 1
                    border.color: on ? Theme.signal : Theme.hairline
                    Text {
                        id: tabTxt
                        anchors.centerIn: parent
                        text: tabBtn.modelData
                        font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold; font.letterSpacing: 0.8
                        color: tabBtn.on ? Theme.base : (tabMa.containsMouse ? Theme.text : Theme.textSecondary)
                    }
                    MouseArea {
                        id: tabMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        Accessible.role: Accessible.Button
                        Accessible.name: qsTr("Filter ") + tabBtn.modelData
                        Accessible.onPressAction: bar.host.setSearchTab(tabBtn.modelData)
                        onClicked: bar.host.setSearchTab(tabBtn.modelData)
                    }
                }
            }

            Rectangle { Layout.preferredWidth: 1; Layout.preferredHeight: 22; color: Theme.hairline }

            // Quick tool buttons using Chameleon LineIcons
            Repeater {
                model: [
                    { id: "lens", icon: "region", label: "LENS", active: false },
                    { id: "hud", icon: "gear", label: "HUD", active: bar.host.hudOpen },
                    { id: "edit", icon: "panels", label: "EDIT", active: bar.host.editMode },
                    { id: "fold", icon: "minus", label: "FOLD", active: bar.host.folded }
                ]
                Rectangle {
                    id: toolBtn
                    required property var modelData
                    readonly property bool on: modelData.active
                    Layout.preferredWidth: 46
                    Layout.preferredHeight: 30
                    color: on ? Theme.signal : (toolMa.containsMouse ? Theme.elevated : "transparent")
                    border.width: bar.host.faultline ? 0 : 1
                    border.color: on || toolMa.containsMouse ? Theme.signal : Theme.hairline
                    Column {
                        anchors.centerIn: parent
                        spacing: 1
                        LineIcon {
                            anchors.horizontalCenter: parent.horizontalCenter
                            name: toolBtn.modelData.icon
                            width: 12; height: 12
                            color: toolBtn.on ? Theme.base : (toolMa.containsMouse ? Theme.signal : Theme.text)
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: toolBtn.modelData.label
                            font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs * 0.78; font.weight: Font.Bold; font.letterSpacing: 0.6
                            color: toolBtn.on ? Theme.base : Theme.textSecondary
                        }
                    }
                    MouseArea {
                        id: toolMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        Accessible.role: Accessible.Button
                        Accessible.name: toolBtn.modelData.label
                        Accessible.onPressAction: bar.host.runCommand(toolBtn.modelData.id)
                        onClicked: bar.host.runCommand(toolBtn.modelData.id)
                    }
                }
            }
        }

        // Inline search results (max 6 visible rows)
        ColumnLayout {
            visible: bar.resultsOpen
            Layout.fillWidth: true
            spacing: 2

            Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.hairline }

            Repeater {
                model: bar.visibleMatches
                Rectangle {
                    id: resRow
                    required property var modelData
                    required property int index
                    readonly property bool sel: index === Math.min(bar.host.selIdx, Math.max(0, bar.visibleMatches.length - 1))
                    Layout.fillWidth: true
                    Layout.preferredHeight: 26
                    color: sel ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.14)
                         : (resMa.containsMouse ? Theme.elevated : "transparent")

                    Rectangle {
                        visible: resRow.sel
                        x: 0; y: 4; width: 2; height: parent.height - 8
                        color: Theme.signal
                    }

                    RowLayout {
                        anchors { fill: parent; leftMargin: 10; rightMargin: 8 }
                        spacing: 10
                        Text {
                            Layout.preferredWidth: 34
                            text: resRow.modelData.badge
                            font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold
                            color: resRow.sel ? Theme.signal : Theme.textSecondary
                        }
                        Text {
                            Layout.fillWidth: true
                            text: resRow.modelData.primary
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            font.family: Theme.font; font.pixelSize: Theme.sizeSm
                            color: resRow.sel ? Theme.text : Theme.textSecondary
                        }
                        Text {
                            text: resRow.modelData.secondary
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs
                            color: Theme.muted
                        }
                    }

                    MouseArea {
                        id: resMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { bar.host.selIdx = resRow.index; bar.host.activateMatch(resRow.modelData) }
                    }
                }
            }
        }

        // Keybind hint footer matching LauncherWindow style
        Text {
            Layout.fillWidth: true
            text: host.footerHint
            textFormat: Text.PlainText
            elide: Text.ElideRight
            font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs; font.letterSpacing: 1
            color: Theme.muted
        }
    }
}
