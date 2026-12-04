pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import qs.modules.wallpaper

// WallpaperStudio — visual studio for folder triage, drag-and-drop panels, Real-ESRGAN 4x, gallery-dl, and matugen.
Window {
    id: win
    title: qsTr("Wallpaper Studio")
    width: 1040
    height: 680
    minimumWidth: 680
    minimumHeight: 480
    visible: Ui.wallStudioOpen
    color: Theme.base

    Component.onCompleted: WallpaperStudioService.scan()
    onClosing: Qt.callLater(() => { Ui.wallStudioOpen = false })

    AdaptiveContainer {
        id: panel
        anchors.fill: parent
        chassisProfile: "panel"
        barId: "top"
        edge: "none"
        focus: true
        Keys.onEscapePressed: {
            if (pathIn.activeFocus || inspector.inputFocused) panel.forceActiveFocus()
            else Ui.wallStudioOpen = false
        }

        ColumnLayout {
            anchors { fill: parent; margins: 12 }
            spacing: 7

            // Header bar
            RowLayout {
                Layout.fillWidth: true; spacing: 6
                Text { text: "[ WALL.STUDIO ]"; color: Theme.signal; font.family: Theme.font; font.pixelSize: Theme.sizeMd; font.weight: Font.Bold }
                Text { text: "MIN " + WallpaperStudioService.minW + "×" + WallpaperStudioService.minH; color: Theme.textSecondary; font.family: Theme.font; font.features: Theme.fontFeatures; font.pixelSize: Theme.sizeXs }
                Item { Layout.fillWidth: true }
                StudioBtn { text: "PICTURES"; active: WallpaperStudioService.folder === WallpaperStudioService.home + "/Pictures"; onClicked: WallpaperStudioService.setFolder("~/Pictures") }
                StudioBtn { text: "DOWNLOADS"; active: WallpaperStudioService.folder === WallpaperStudioService.home + "/Downloads"; onClicked: WallpaperStudioService.setFolder("~/Downloads") }
                StudioBtn { text: "INCOMING"; active: WallpaperStudioService.folder === WallpaperStudioService.incomingDir; onClicked: WallpaperStudioService.setFolder(WallpaperStudioService.incomingDir) }
                StudioBtn { text: "WALLPAPERS"; active: WallpaperStudioService.folder === WallpaperStudioService.wallDir; onClicked: WallpaperStudioService.setFolder(WallpaperStudioService.wallDir) }
                StudioBtn { text: "FOLDER…"; accent: Theme.decor; onClicked: WallpaperStudioService.pickFolder() }
                StudioBtn { text: "+ FILES…"; accent: Theme.nominal; onClicked: WallpaperStudioService.pickFiles() }
                StudioBtn { text: "SCAN"; onClicked: WallpaperStudioService.scan() }
                StudioBtn { text: "✕"; onClicked: win.close() }
            }

            // Editable source folder path + filter chips
            RowLayout {
                Layout.fillWidth: true; spacing: 6
                Rectangle {
                    Layout.fillWidth: true; height: 22; radius: 3; color: Theme.surface
                    border.width: 1; border.color: pathIn.activeFocus ? Theme.signal : Theme.hairline
                    TextInput {
                        id: pathIn
                        anchors { fill: parent; leftMargin: 7; rightMargin: 7 }
                        verticalAlignment: TextInput.AlignVCenter
                        color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.sizeSm
                        clip: true; selectByMouse: true
                        text: WallpaperStudioService.folder
                        onAccepted: WallpaperStudioService.setFolder(text)
                        Connections {
                            target: WallpaperStudioService
                            function onFolderChanged() { if (!pathIn.activeFocus) pathIn.text = WallpaperStudioService.folder }
                        }
                    }
                }
                StudioBtn {
                    visible: pathIn.text !== WallpaperStudioService.folder
                    text: "GO"; primary: true; accent: Theme.signal
                    onClicked: WallpaperStudioService.setFolder(pathIn.text)
                }
                Repeater {
                    model: [ { k: "all", t: "ALL" }, { k: "dropped", t: "DROPPED" }, { k: "pass", t: "PASS" }, { k: "upscalable", t: "4X" }, { k: "portrait", t: "PORT" }, { k: "small", t: "SMAL" } ]
                    StudioBtn {
                        required property var modelData
                        text: modelData.k === "dropped" && WallpaperStudioService.droppedFiles.length > 0 ? ("DROP (" + WallpaperStudioService.droppedFiles.length + ")") : modelData.t
                        active: WallpaperStudioService.filterMode === modelData.k
                        onClicked: WallpaperStudioService.filterMode = modelData.k
                    }
                }
                StudioBtn {
                    visible: WallpaperStudioService.droppedFiles.length > 0
                    text: "CLR DROP"; accent: Theme.warning
                    onClicked: WallpaperStudioService.clearDrops()
                }
            }

            // Main body: Drop-enabled Grid + Inspector
            RowLayout {
                Layout.fillWidth: true; Layout.fillHeight: true; spacing: 10

                Rectangle {
                    Layout.fillWidth: true; Layout.fillHeight: true; radius: 4
                    color: dropArea.containsDrag ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.12)
                         : Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.55)
                    border.width: dropArea.containsDrag ? 2 : 1
                    border.color: dropArea.containsDrag ? Theme.signal : Theme.hairline

                    GridView {
                        id: grid
                        anchors { fill: parent; margins: 6 }
                        cellWidth: 150; cellHeight: 102
                        clip: true
                        model: WallpaperStudioService.filteredFiles
                        delegate: StudioCard {
                            required property var modelData
                            itemData: modelData
                            selected: WallpaperStudioService.selectedPath === modelData.path
                            queuePos: WallpaperStudioService.queueIndex(modelData.path)
                            onSelectRequested: path => WallpaperStudioService.selectedPath = path
                            onQueueToggled: path => WallpaperStudioService.toggleQueue(path)
                        }
                    }

                    Text {
                        visible: WallpaperStudioService.filteredFiles.length === 0 && !WallpaperStudioService.scanning
                        anchors.centerIn: parent
                        text: WallpaperStudioService.combinedFiles.length === 0
                            ? "Drag & drop images, a folder, or a Pinterest URL here.\nOr pick a folder / click + FILES above."
                            : "No images match this filter."
                        horizontalAlignment: Text.AlignHCenter
                        color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: Theme.sizeSm
                    }

                    Rectangle {
                        visible: dropArea.containsDrag
                        anchors.centerIn: parent; width: dropHint.implicitWidth + 24; height: 32; radius: 4
                        color: Theme.base; border.width: 1.5; border.color: Theme.signal
                        Text { id: dropHint; anchors.centerIn: parent; text: "RELEASE TO LOAD IMAGES / FOLDER"; color: Theme.signal; font.family: Theme.font; font.pixelSize: Theme.sizeSm; font.weight: Font.Bold }
                    }
                }

                StudioInspector {
                    id: inspector
                    Layout.preferredWidth: 348
                    Layout.fillHeight: true
                }
            }

            // Progress & status footer
            Rectangle {
                Layout.fillWidth: true; height: 24; radius: 3
                color: Theme.surface; border.width: 1; border.color: WallpaperStudioService.statusError ? Theme.warning : Theme.hairline
                Rectangle {
                    visible: WallpaperStudioService.busy && WallpaperStudioService.progress > 0
                    height: parent.height; radius: 3
                    width: Math.round(parent.width * WallpaperStudioService.progress)
                    color: Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.22)
                }
                Text {
                    anchors { left: parent.left; leftMargin: 8; right: busyTag.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                    elide: Text.ElideRight; text: WallpaperStudioService.statusLine
                    color: WallpaperStudioService.statusError ? Theme.warning : Theme.textSecondary
                    font.family: Theme.font; font.pixelSize: Theme.sizeXs
                }
                Text {
                    id: busyTag
                    anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                    text: WallpaperStudioService.busy ? WallpaperStudioService.busyAction.toUpperCase() : (WallpaperStudioService.filteredFiles.length + " SHOWN")
                    color: WallpaperStudioService.busy ? Theme.signal : Theme.muted
                    font.family: Theme.font; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold
                }
            }
        }

        // Full-panel DropArea accepts external file drops, folder drops, and URLs
        DropArea {
            id: dropArea
            anchors.fill: parent
            onEntered: event => { event.accepted = WallpaperStudioService.acceptsDrop(event) }
            onDropped: event => WallpaperStudioService.handleDrop(event)
        }
    }
}
