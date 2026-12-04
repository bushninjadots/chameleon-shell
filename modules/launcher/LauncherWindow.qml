pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import qs.components

PanelWindow {
    required property var launcher
    // the launcher root drives focus and scrolling on these
    property alias searchField: searchInput
    property alias resultList: listView
    id: win
    visible: Ui.launcherOpen
    screen: win.launcher.screenNow
    anchors { top: true }
    margins.top: Math.round((screen ? screen.height : 1080) * 0.16)
    implicitWidth: 460
    implicitHeight: Math.max(88, Math.round(frame.implicitHeight))
    exclusiveZone: 0
    color: "transparent"
    WlrLayershell.namespace: "chameleon-launcher"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    property double openedAt: 0             // a grab cleared right after (re)opening is swallowed
    onVisibleChanged: if (visible) openedAt = Date.now()

    HyprlandFocusGrab {
        windows: [win]
        active: win.visible
        // opening straight after slurp can clear the fresh grab: do not close the launcher for that
        onCleared: if (Date.now() - win.openedAt > 250) Ui.launcherOpen = false
    }

    HudFrame {
        id: frame
        Keys.onEscapePressed: {
            if (win.launcher.query.length > 0) win.launcher.query = ""
            else Ui.launcherOpen = false
        }
        width: win.implicitWidth
        tagText: win.launcher.clipMode ? "CLIP.HIST // BUFFER" : "APP.LAUNCH // EXEC"
        frameStyle: win.launcher.cockpit ? "cockpit" : "hairline"
        showFooter: true
        footerText: win.launcher.clipMode
                  ? (win.launcher.results.length + " ITEMS  ·  ENTER COPY  ·  DEL REMOVE  ·  ESC")
                  : (win.launcher.results.filter(r => !r.smart).length + " APPS  ·  UP/DOWN NAV  ·  ENTER RUN  ·  ALT+ENTER WEB  ·  ESC")

        ColumnLayout {
            width: frame.width - frame.padding * 2
            spacing: 6

            // Search input + compact mode switch ([APPS] [CLIP])
            RowLayout {
                Layout.fillWidth: true
                spacing: 4

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 26
                    color: Theme.base
                    border.width: 1
                    border.color: searchInput.activeFocus ? Theme.signal : Theme.hairline

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        spacing: 6

                        LauncherLabel { text: win.launcher.clipMode ? "#" : ">"; color: Theme.signal; font.pixelSize: Theme.sizeMd }

                        TextInput {
                            id: searchInput
                            Layout.fillWidth: true
                            color: Theme.text
                            selectionColor: Theme.signal
                            selectedTextColor: Theme.base
                            font.family: Theme.font
                            font.features: Theme.fontFeatures
                            font.pixelSize: Theme.sizeMd
                            clip: true
                            text: win.launcher.query
                            onTextChanged: win.launcher.query = text

                            Keys.onUpPressed: win.launcher.moveSelection(-1)
                            Keys.onDownPressed: win.launcher.moveSelection(1)
                            Keys.onTabPressed: (e) => {
                                if (e.modifiers & Qt.ControlModifier) win.launcher.switchMode(win.launcher.clipMode ? "apps" : "clip")
                                else win.launcher.moveSelection(1)
                            }
                            Keys.onBacktabPressed: win.launcher.moveSelection(-1)
                            Keys.onReturnPressed: (e) => { if (e.modifiers & Qt.AltModifier) win.launcher.openWebQuery(); else win.launcher.launchIndex(win.launcher.currentIndex) }
                            Keys.onEnterPressed: (e) => { if (e.modifiers & Qt.AltModifier) win.launcher.openWebQuery(); else win.launcher.launchIndex(win.launcher.currentIndex) }
                            Keys.onEscapePressed: {
                                if (win.launcher.query.length > 0) win.launcher.query = ""
                                else Ui.launcherOpen = false
                            }
                            Keys.onPressed: (e) => {
                                if ((e.modifiers & Qt.AltModifier) && e.key >= Qt.Key_1 && e.key <= Qt.Key_3) { win.launcher.smart(e.key - Qt.Key_0); e.accepted = true }
                                else if ((e.modifiers & Qt.ControlModifier) && e.key === Qt.Key_J) { win.launcher.moveSelection(1); e.accepted = true }
                                else if ((e.modifiers & Qt.ControlModifier) && e.key === Qt.Key_K) { win.launcher.moveSelection(-1); e.accepted = true }
                                // Delete edits the field; in clip mode Shift+Delete, or Delete with the caret at the end and no selection, removes the clip instead
                                else if (win.launcher.clipMode && e.key === Qt.Key_Delete
                                         && ((e.modifiers & Qt.ShiftModifier) || (searchInput.selectedText.length === 0 && searchInput.cursorPosition === searchInput.text.length))) {
                                    win.launcher.deleteClipAt(win.launcher.currentIndex); e.accepted = true
                                }
                            }

                            Text {
                                visible: searchInput.text.length === 0
                                text: win.launcher.clipMode ? "FILTER CLIPBOARD..." : "SEARCH APPLICATIONS..."
                                color: Theme.textSecondary
                                font.family: Theme.font
                                font.pixelSize: Theme.sizeSm
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        LauncherLabel {
                            visible: win.launcher.query.length > 0
                            text: "✕"
                            color: Theme.textSecondary
                            font.pixelSize: Theme.sizeXs
                            PanelAction {
                                label: qsTr("Clear search")
                                anchors.fill: parent
                                anchors.margins: -4
                                cursorShape: Qt.PointingHandCursor
                                onActivated: { win.launcher.query = ""; searchInput.forceActiveFocus() }
                            }
                        }

                        LauncherSmartActions { launcher: win.launcher; visible: !win.launcher.clipMode }
                    }
                }

                // Mode chips
                Repeater {
                    model: [ { m: "apps", t: "APPS" }, { m: "clip", t: "CLIP" } ]
                    Rectangle {
                        id: mChip
                        required property var modelData
                        readonly property bool active: Ui.launcherMode === modelData.m
                        implicitWidth: 38
                        implicitHeight: 26
                        color: active ? Theme.signal : (mcMouse.containsMouse ? Theme.surface : Theme.base)
                        border.width: 1
                        border.color: active ? Theme.signal : Theme.hairline

                        LauncherLabel {
                            anchors.centerIn: parent
                            text: mChip.modelData.t
                            color: mChip.active ? Theme.base : Theme.textSecondary
                            font.pixelSize: Theme.sizeXs
                        }

                        PanelAction {
                            label: qsTr("Switch launcher mode")
                            id: mcMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onActivated: win.launcher.switchMode(mChip.modelData.m)
                        }
                    }
                }
            }

            // Lens: the still that was just captured, above its QR / OCR rows
            LauncherLensPreview {
                Layout.fillWidth: true
                visible: !win.launcher.clipMode && CaptureService.rows.length > 0 && CaptureService.lensFile.length > 0
            }

            // Results list (max 8 visible rows = 208px)
            Item {
                Layout.fillWidth: true
                implicitHeight: win.launcher.results.length > 0
                              ? Math.min(208, win.launcher.results.length * 26)
                              : 36

                LauncherLabel {
                    visible: win.launcher.results.length === 0
                    anchors.centerIn: parent
                    text: win.launcher.clipMode ? "CLIPBOARD HISTORY EMPTY" : "NO MATCHING APPLICATIONS"
                    color: Theme.muted
                    font.pixelSize: Theme.sizeXs
                    font.weight: Font.Medium
                }

                ListView {
                    id: listView
                    visible: win.launcher.results.length > 0
                    anchors.fill: parent
                    clip: true
                    spacing: 2
                    boundsBehavior: Flickable.StopAtBounds
                    model: win.launcher.results

                    delegate: Rectangle {
                        id: rowItem
                        required property var modelData
                        required property int index
                        readonly property bool selected: index === win.launcher.currentIndex
                        readonly property string iconUrl: (!win.launcher.clipMode && modelData.icon) ? Quickshell.iconPath(modelData.icon, true) : ""

                        width: listView.width
                        height: 24
                        Accessible.role: Accessible.ListItem
                        Accessible.name: win.launcher.clipMode ? String(rowItem.modelData.preview || "Clipboard entry") : String(rowItem.modelData.name || rowItem.modelData.title || "Application")
                        Accessible.onPressAction: win.launcher.launchIndex(rowItem.index)
                        color: selected
                             ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.14)
                             : (rowMouse.containsMouse ? Theme.surface : "transparent")
                        border.width: selected ? 1 : 0
                        border.color: Theme.signal

                        Rectangle {
                            visible: rowItem.selected
                            x: 0; y: 0; width: 2; height: parent.height
                            color: Theme.signal
                        }

                        MouseArea {
                            id: rowMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: win.launcher.currentIndex = rowItem.index
                            onClicked: win.launcher.launchIndex(rowItem.index)
                        }

                        // ── App row layout ──
                        RowLayout {
                            visible: !win.launcher.clipMode
                            anchors.fill: parent
                            anchors.leftMargin: 7
                            anchors.rightMargin: 7
                            spacing: 7

                            Image {
                                id: appImg
                                visible: rowItem.iconUrl.length > 0 && status === Image.Ready
                                source: rowItem.iconUrl
                                sourceSize: Qt.size(16, 16)
                                Layout.preferredWidth: 16; Layout.preferredHeight: 16
                                smooth: true
                            }

                            Rectangle {
                                visible: !appImg.visible
                                Layout.preferredWidth: rowItem.modelData.command ? 44 : (rowItem.modelData.smart ? 30 : 14); Layout.preferredHeight: 14
                                color: Theme.elevated
                                border.width: 1; border.color: Theme.hairline
                                LauncherLabel {
                                    anchors.centerIn: parent
                                    text: rowItem.modelData.smart ? rowItem.modelData.kind : (rowItem.modelData.name || "?").charAt(0).toUpperCase()
                                    color: rowItem.modelData.kind === "WARN" ? Theme.warning : Theme.muted
                                    font.pixelSize: Theme.sizeXs
                                }
                            }

                            LauncherLabel {
                                text: rowItem.modelData.name || ""
                                color: rowItem.modelData.kind === "WARN" ? Theme.warning : rowItem.selected ? Theme.text : Theme.textSecondary
                                font.pixelSize: Theme.sizeSm
                                font.weight: rowItem.selected ? Font.Bold : Font.Medium
                                elide: Text.ElideRight
                                Layout.maximumWidth: rowItem.modelData.smart ? 380 : 200
                            }

                            LauncherLabel {
                                Layout.fillWidth: true
                                text: rowItem.modelData.command ? (rowItem.modelData.sub || "") : (rowItem.modelData.smart ? "" : (rowItem.modelData.sub || ""))
                                color: Theme.muted
                                font.pixelSize: Theme.sizeXs
                                font.weight: Font.Medium
                                elide: Text.ElideRight
                            }

                            LauncherLabel {
                                visible: rowItem.selected
                                text: "ENTER"
                                color: Theme.signal
                                font.pixelSize: Theme.sizeXs
                            }
                        }

                        // ── Clipboard row layout ──
                        RowLayout {
                            visible: win.launcher.clipMode
                            anchors.fill: parent
                            anchors.leftMargin: 7
                            anchors.rightMargin: 6
                            spacing: 6

                            Rectangle {
                                visible: rowItem.modelData.isImage === true
                                implicitWidth: 26
                                implicitHeight: 14
                                color: Theme.nominal
                                LauncherLabel { anchors.centerIn: parent; text: "IMG"; color: Theme.base; font.pixelSize: Theme.sizeXs }
                            }

                            LauncherLabel {
                                visible: rowItem.modelData.isImage !== true
                                text: "#" + String(rowItem.modelData.id || "")
                                color: Theme.muted
                                font.pixelSize: Theme.sizeXs
                                font.weight: Font.Medium
                                Layout.preferredWidth: 30
                            }

                            LauncherLabel {
                                Layout.fillWidth: true
                                text: rowItem.modelData.text || ""
                                color: rowItem.selected ? Theme.text : Theme.textSecondary
                                font.pixelSize: Theme.sizeSm
                                font.weight: rowItem.selected ? Font.Bold : Font.Medium
                                elide: Text.ElideRight
                            }

                            LauncherLabel {
                                visible: rowItem.selected || rowMouse.containsMouse
                                text: "✕"
                                color: Theme.textSecondary
                                font.pixelSize: Theme.sizeXs
                                PanelAction {
                                    label: qsTr("Delete clipboard item")
                                    anchors.fill: parent
                                    anchors.margins: -4
                                    cursorShape: Qt.PointingHandCursor
                                    onActivated: win.launcher.deleteClipAt(rowItem.index)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // The field's `text: query` binding is broken by the first keystroke; mirror resets back in.
    Connections {
        target: win.launcher
        function onQueryChanged() {
            if (searchInput.text !== win.launcher.query) searchInput.text = win.launcher.query
        }
    }
}
