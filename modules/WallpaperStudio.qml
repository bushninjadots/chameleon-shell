pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.components
import qs.modules.bento
import qs.modules.wallpaper

// WallpaperStudio — visual studio for folder triage, drag-and-drop panels, Real-ESRGAN 4x, gallery-dl, and matugen.
FloatingWindow {
    id: win
    property bool showOutput: false
    readonly property string previewPath: showOutput && WallpaperStudioService.lastOutput
        ? WallpaperStudioService.lastOutput : WallpaperStudioService.selectedPath

    title: qsTr("Wallpaper Studio")
    implicitWidth: 1040
    implicitHeight: 680
    minimumSize: Qt.size(680, 480)   // FloatingWindow has minimumSize, not minimumWidth/Height
    property bool viewerFullscreen: false
    fullscreen: viewerFullscreen
    visible: Ui.wallStudioOpen
    color: Theme.base

    function toggleViewerFullscreen() { viewerController.toggleFullscreen() }
    function closeStudio() { Ui.wallStudioOpen = false }

    Connections {
        target: WallpaperStudioService
        function onOutputRevChanged() { win.showOutput = true }
        function onFolderChanged() { win.showOutput = false }
    }

    Component.onCompleted: if (!WallpaperStudioService.scanning) WallpaperStudioService.scan()
    onVisibleChanged: if (!visible) {
        Ui.wallStudioOpen = false
        Ui.wallStudioPage = ""
        viewerFullscreen = false
    }

    StudioViewerController {
        id: viewerController
        host: win
        panel: panel
        grid: grid
        actions: studioActions
    }

    AdaptiveContainer {
        id: panel
        anchors.fill: parent
        chassisProfile: "panel"
        barId: "top"
        edge: "none"
        focus: true
        Keys.onEscapePressed: viewerController.handleEscape()
        Keys.onPressed: event => viewerController.handleKey(event)

        BentoInkBackdrop { anchors.fill: parent; shown: win.visible && !win.viewerFullscreen; showAmbientOrb: false; silkOpacity: 0.16; useExternalPointer: true; extMousePos: studioInk.pointerPos; extMouseStrength: studioInk.pointerStrength; z: -1 }
        PointerInkLayer { id: studioInk; anchors.fill: parent; z: 55; active: win.visible && !win.viewerFullscreen }

        ColumnLayout {
            anchors { fill: parent; margins: win.viewerFullscreen ? 0 : 12 }
            spacing: 6

            RowLayout {
                visible: !win.viewerFullscreen
                Layout.fillWidth: true
                spacing: 6
                Text { text: qsTr("Browse"); color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.sizeMd; font.weight: Font.Bold }
                Text {
                    Layout.fillWidth: true
                    text: WallpaperStudioService.folder
                    elide: Text.ElideMiddle
                    color: Theme.textSecondary
                    font.family: Theme.font
                    font.pixelSize: Theme.sizeMd
                }
                StudioBtn { text: qsTr("Open folder…"); onClicked: WallpaperStudioService.pickFolder(false) }
                StudioBtn { text: qsTr("Refresh"); enabledBtn: !WallpaperStudioService.scanning; onClicked: WallpaperStudioService.scan() }
                Rectangle { Layout.preferredWidth: 1; Layout.preferredHeight: 20; color: Theme.hairline }
                Text { text: qsTr("Save to"); color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: Theme.sizeSm }
                Text {
                    Layout.maximumWidth: 230
                    text: WallpaperStudioService.outputDir
                    elide: Text.ElideMiddle
                    color: Theme.textSecondary
                    font.family: Theme.font; font.pixelSize: Theme.sizeSm
                }
                StudioBtn { text: qsTr("Change"); enabledBtn: !WallpaperStudioService.busy; onClicked: WallpaperStudioService.pickFolder(true) }
            }

            Text {
                visible: !win.viewerFullscreen
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                text: qsTr("Showing images from this folder. Subfolders are skipped.")
                color: Theme.textSecondary
                font.family: Theme.font
                font.pixelSize: Theme.sizeSm
            }

            RowLayout {
                visible: !win.viewerFullscreen
                Layout.fillWidth: true
                spacing: 6
                Text {
                    text: qsTr("Images")
                    color: Theme.text
                    font.family: Theme.font
                    font.pixelSize: Theme.sizeLg
                    font.weight: Font.Bold
                }
                Text {
                    text: WallpaperStudioService.searchText
                        ? qsTr("%1 of %2").arg(grid.count).arg(WallpaperStudioService.files.length)
                        : qsTr("%1").arg(WallpaperStudioService.files.length)
                    color: Theme.textSecondary
                    font.family: Theme.font
                    font.pixelSize: Theme.sizeMd
                }
                Item { Layout.fillWidth: true }
                Rectangle {
                    visible: !win.viewerFullscreen
                    Layout.preferredWidth: 210
                    Layout.preferredHeight: 28
                    color: Theme.surface
                    border.width: 1
                    border.color: searchInput.activeFocus ? Theme.signal : Theme.hairline
                    radius: Theme.corner(3)
                    TextInput {
                        id: searchInput
                        anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                        verticalAlignment: TextInput.AlignVCenter
                        color: Theme.text
                        font.family: Theme.font
                        font.pixelSize: Theme.sizeSm
                        selectByMouse: true
                        text: WallpaperStudioService.searchText
                        onTextChanged: WallpaperStudioService.searchText = text
                        Keys.onEscapePressed: {
                            if (text) text = ""
                            else grid.forceActiveFocus()
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: !searchInput.text
                            text: qsTr("Search this folder")
                            color: Theme.muted
                            font: searchInput.font
                        }
                    }
                }
                StudioBtn {
                    text: WallpaperStudioService.sortMode === "name" ? qsTr("Name")
                        : WallpaperStudioService.sortMode === "largest" ? qsTr("Largest")
                        : WallpaperStudioService.sortMode === "smallest" ? qsTr("Smallest") : qsTr("Resolution")
                    onClicked: WallpaperStudioService.sortMode = WallpaperStudioService.sortMode === "name" ? "largest"
                        : WallpaperStudioService.sortMode === "largest" ? "smallest"
                        : WallpaperStudioService.sortMode === "smallest" ? "resolution" : "name"
                }
                StudioBtn {
                    text: qsTr("−")
                    Accessible.name: qsTr("Smaller thumbnails")
                    enabledBtn: WallpaperStudioService.thumbnailWidth > 120
                    onClicked: WallpaperStudioService.thumbnailWidth = Math.max(120, WallpaperStudioService.thumbnailWidth - 40)
                }
                StudioBtn {
                    text: qsTr("+")
                    Accessible.name: qsTr("Larger thumbnails")
                    enabledBtn: WallpaperStudioService.thumbnailWidth < 320
                    onClicked: WallpaperStudioService.thumbnailWidth = Math.min(320, WallpaperStudioService.thumbnailWidth + 40)
                }
            }

            // Main body: Drop-enabled Grid + Inspector
            RowLayout {
                Layout.fillWidth: true; Layout.fillHeight: true; spacing: 10
                StudioBatchRunner { id: batchRunner }

                Rectangle {
                    visible: !win.viewerFullscreen
                    Layout.fillWidth: true; Layout.fillHeight: true; radius: Theme.corner(4)
                    color: dropArea.containsDrag ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.12)
                         : Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.55)
                    border.width: dropArea.containsDrag ? 2 : 1
                    border.color: dropArea.containsDrag || grid.activeFocus ? Theme.signal : Theme.hairline

                    GridView {
                        id: grid
                        enabled: !studioActions.reviewing
                        anchors { fill: parent; margins: 6 }
                        readonly property int columns: Math.max(1, Math.floor(width / WallpaperStudioService.thumbnailWidth))
                        cellWidth: Math.floor(width / columns)
                        cellHeight: Math.round(cellWidth * 0.70) + 24
                        clip: true
                        focus: true
                        activeFocusOnTab: count > 0
                        keyNavigationEnabled: false
                        model: WallpaperStudioService.combinedFiles
                        Accessible.name: qsTr("Folder images")
                        Accessible.description: qsTr("Use the arrow keys to select an image.")
                        onColumnsChanged: Qt.callLater(revealSelection)

                        function revealSelection() {
                            const selected = model.findIndex(image => image.path === WallpaperStudioService.selectedPath)
                            if (selected >= 0 && selected < count) positionViewAtIndex(selected, GridView.Contain)
                        }

                        function selectAt(row) {
                            if (row < 0 || row >= count) return
                            currentIndex = row
                            win.showOutput = false
                            WallpaperStudioService.selectedPath = model[row].path
                            positionViewAtIndex(row, GridView.Contain)
                        }

                        function selectRelative(delta) {
                            if (count < 1) return
                            const selected = model.findIndex(image => image.path === WallpaperStudioService.selectedPath)
                            const current = selected < 0 ? 0 : selected
                            selectAt((current + delta + count) % count)
                        }

                        Keys.onPressed: event => {
                            const selected = model.findIndex(image => image.path === WallpaperStudioService.selectedPath)
                            let next = selected
                            switch (event.key) {
                            case Qt.Key_Left: next--; break
                            case Qt.Key_Right: next++; break
                            case Qt.Key_Up: next -= columns; break
                            case Qt.Key_Down: next += columns; break
                            case Qt.Key_Home: next = 0; break
                            case Qt.Key_End: next = count - 1; break
                            case Qt.Key_PageUp: next -= columns * Math.max(1, Math.floor(height / cellHeight)); break
                            case Qt.Key_PageDown: next += columns * Math.max(1, Math.floor(height / cellHeight)); break
                            case Qt.Key_Plus:
                            case Qt.Key_Equal: studioActions.zoomBy(1.25); break
                            case Qt.Key_Minus: studioActions.zoomBy(1 / 1.25); break
                            case Qt.Key_R: studioActions.rotateView(); break
                            case Qt.Key_F: viewerController.toggleFullscreen(); break
                            case Qt.Key_0: studioActions.resetView(); break
                            case Qt.Key_Return:
                            case Qt.Key_Enter:
                            case Qt.Key_Space: next = Math.max(0, next); break
                            default: return
                            }
                            if (count > 0) selectAt(selected < 0 && event.key !== Qt.Key_End ? 0 : Math.max(0, Math.min(next, count - 1)))
                            event.accepted = true
                        }

                        delegate: StudioCard {
                            required property int index
                            required property var modelData
                            width: grid.cellWidth
                            height: grid.cellHeight
                            composing: studioActions.activePage === "compose"
                            itemData: modelData
                            selected: !win.showOutput && WallpaperStudioService.selectedPath === modelData.path
                            queuePos: WallpaperStudioService.queueIndex(modelData.path)
                            batchSelected: batchRunner.contains(modelData.path)
                            onSelectRequested: {
                                grid.forceActiveFocus()
                                grid.selectAt(index)
                            }
                            onQueueToggled: path => WallpaperStudioService.toggleQueue(path)
                            onBatchToggled: path => batchRunner.toggle(path)
                        }
                    }

                    Text {
                        visible: grid.count === 0
                        anchors.centerIn: parent
                        textFormat: Text.PlainText
                        text: WallpaperStudioService.scanning ? qsTr("Reading input folder…")
                            : WallpaperStudioService.statusError ? WallpaperStudioService.statusLine
                            : qsTr("No images here. Choose another input folder.")
                        horizontalAlignment: Text.AlignHCenter
                        color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: Theme.sizeSm
                    }

                    Rectangle {
                        visible: dropArea.containsDrag
                        anchors.centerIn: parent; width: dropHint.implicitWidth + 24; height: 32; radius: Theme.corner(4)
                        color: Theme.base; border.width: 1.5; border.color: Theme.signal
                        Text { id: dropHint; anchors.centerIn: parent; text: Ui.wallStudioPage === "figure" ? qsTr("Drop to make it the ash figure") : qsTr("Drop to choose the input folder"); color: Theme.signal; font.family: Theme.font; font.pixelSize: Theme.sizeSm; font.weight: Font.Bold }
                    }
                }

                StudioPreviewPanel {
                    id: studioActions
                    previewPath: win.previewPath
                    showOutput: win.showOutput
                    hasOutput: Boolean(WallpaperStudioService.lastOutput)
                    fullscreen: win.viewerFullscreen
                    batchRunner: batchRunner
                    dropping: dropArea.containsDrag
                    Layout.preferredWidth: win.viewerFullscreen ? 0 : Math.max(240, Math.min(330, win.width * 0.32))
                    Layout.minimumWidth: win.viewerFullscreen ? 0 : 240
                    Layout.maximumWidth: win.viewerFullscreen ? 0 : Math.max(240, Math.min(330, win.width * 0.32))
                    Layout.fillWidth: win.viewerFullscreen
                    Layout.fillHeight: true
                    onSelectedImageRequested: win.showOutput = false
                    onLastOutputRequested: win.showOutput = true
                    onPreviousRequested: grid.selectRelative(-1)
                    onNextRequested: grid.selectRelative(1)
                    onFullscreenRequested: viewerController.toggleFullscreen()
                }
            }

            // Progress & status footer
            Rectangle {
                visible: !win.viewerFullscreen
                Layout.fillWidth: true; Layout.preferredHeight: 26; radius: Theme.corner(3)
                color: Theme.surface; border.width: 1; border.color: WallpaperStudioService.statusError ? Theme.warning : Theme.hairline
                Rectangle {
                    visible: WallpaperStudioService.busy && WallpaperStudioService.progress > 0
                    height: parent.height; radius: Theme.corner(3)
                    width: Math.round(parent.width * WallpaperStudioService.progress)
                    color: Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.22)
                }
                Text {
                    anchors { left: parent.left; leftMargin: 8; right: busyTag.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                    elide: Text.ElideRight; textFormat: Text.PlainText; text: WallpaperStudioService.statusLine
                    color: WallpaperStudioService.statusError ? Theme.warning : Theme.textSecondary
                    font.family: Theme.font; font.pixelSize: Theme.sizeSm
                }
                Text {
                    id: busyTag
                    anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                    text: WallpaperStudioService.busy ? WallpaperStudioService.busyAction.toUpperCase() : WallpaperStudioService.scanning ? qsTr("Reading dimensions…") : ""
                    color: WallpaperStudioService.busy ? Theme.signal : Theme.muted
                    font.family: Theme.font; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold
                }
            }
        }

        // Drop a folder or an image to choose the input folder
        DropArea {
            id: dropArea
            anchors.fill: parent
            onEntered: event => { event.accepted = Boolean(WallpaperStudioService.droppedPath(event)) }
            onDropped: event => Ui.wallStudioPage === "figure" ? WallpaperStudioService.figureDropped(WallpaperStudioService.droppedPath(event)) : WallpaperStudioService.handleDrop(event)
        }
    }
}
