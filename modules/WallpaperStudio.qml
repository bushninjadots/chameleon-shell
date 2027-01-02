pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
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
    readonly property bool viewing: WallpaperStudioService.viewing
    property bool wide: true                 // F in the viewer: the whole screen, or only this window
    fullscreen: viewing && wide
    visible: Ui.wallStudioOpen
    color: Theme.base

    readonly property bool arranging: Ui.wallStudioPage === "compose" && WallpaperStudioService.collage.large && WallpaperStudioService.collage.ready
    onArrangingChanged: if (visible) Qt.callLater(() => arranging ? bigStage.forceActiveFocus() : grid.forceActiveFocus())
    function openViewer() { if (previewPath) { wide = true; WallpaperStudioService.viewing = true } }
    onViewingChanged: if (!viewing) Qt.callLater(() => { grid.revealSelection(); grid.forceActiveFocus() })
    function closeStudio() { Ui.wallStudioOpen = false }

    Connections {
        target: WallpaperStudioService
        function onRefreshing() { const y = grid.contentY; Qt.callLater(() => grid.contentY = Math.max(0, Math.min(y, grid.contentHeight - grid.height))) }
        function onOutputRevChanged() { win.showOutput = true }
        function onFolderChanged() { win.showOutput = false }
        function onLastOutputChanged() { if (!WallpaperStudioService.lastOutput) win.showOutput = false }
    }

    Component.onCompleted: {
        if (!WallpaperStudioService.scanning) WallpaperStudioService.scan()
        if (!viewing) grid.forceActiveFocus()
    }
    onVisibleChanged: if (!visible) {
        Ui.wallStudioOpen = false
        Ui.wallStudioPage = ""
        WallpaperStudioService.viewing = false
        WallpaperStudioService.viewingOnly = false
    }

    IdleInhibitor { window: win; enabled: win.visible && viewer.playing }     // the screen stays on during a slideshow

    // coming back to the window: a picture changed elsewhere is read again
    readonly property bool focused: panel.Window.active
    onFocusedChanged: if (focused && visible) WallpaperStudioService.scan(true)

    AdaptiveContainer {
        id: panel
        anchors.fill: parent
        chassisProfile: "panel"
        barId: "top"
        edge: "none"
        focus: true
        Keys.onEscapePressed: {
            if (studioActions.inputFocused) grid.forceActiveFocus()
            else if (studioActions.reviewing) studioActions.reviewing = false
            else if (win.arranging) WallpaperStudioService.collage.large = false
            else if (Ui.wallStudioPage) Ui.wallStudioPage = ""
            else win.closeStudio()
        }

        BentoInkBackdrop { anchors.fill: parent; shown: win.visible && !win.viewing; showAmbientOrb: false; silkOpacity: 0.16; useExternalPointer: true; extMousePos: studioInk.pointerPos; extMouseStrength: studioInk.pointerStrength; z: -1 }
        PointerInkLayer { id: studioInk; anchors.fill: parent; z: 55; active: win.visible && !win.viewing }

        ColumnLayout {
            anchors { fill: parent; margins: 12 }
            visible: !win.viewing
            spacing: 6

            StudioHeader { shownCount: grid.count; onListRequested: grid.forceActiveFocus() }

            // Main body: Drop-enabled Grid + Inspector
            RowLayout {
                Layout.fillWidth: true; Layout.fillHeight: true; spacing: 10
                Rectangle {
                    Layout.fillWidth: true; Layout.fillHeight: true; radius: Theme.corner(4)
                    color: dropArea.containsDrag ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.12)
                         : Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.55)
                    border.width: dropArea.containsDrag ? 2 : 1
                    border.color: dropArea.containsDrag || grid.activeFocus ? Theme.signal : Theme.hairline

                    GridView {
                        id: grid
                        enabled: !studioActions.reviewing && !win.arranging
                        visible: !win.arranging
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

                        function tickTo(row) {
                            const from = Math.max(0, model.findIndex(image => image.path === WallpaperStudioService.selectedPath))
                            const paths = model.slice(Math.min(from, row), Math.max(from, row) + 1).map(image => image.path)
                            const batch = WallpaperStudioService.batch
                            batch.selectVisible(batch.selectedPaths.filter(p => !paths.includes(p)).concat(paths))
                            if (!Ui.wallStudioPage) Ui.wallStudioPage = "batch"
                        }

                        function selectRelative(delta) {
                            if (count < 1) return
                            const selected = model.findIndex(image => image.path === WallpaperStudioService.selectedPath)
                            selectAt(selected < 0 ? (delta > 0 ? 0 : count - 1) : (selected + delta + count) % count)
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
                            case Qt.Key_A:
                                if (Ui.wallStudioPage !== "compose") return
                                WallpaperStudioService.collage.toggle(WallpaperStudioService.selectedPath)
                                event.accepted = true
                                return
                            case Qt.Key_F:
                            case Qt.Key_Return:
                            case Qt.Key_Enter:
                            case Qt.Key_Space:
                                if (!win.previewPath && count > 0) selectAt(0)
                                win.openViewer()
                                event.accepted = true
                                return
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
                            labelled: ["upscale", "batch", "folder"].includes(Ui.wallStudioPage)
                            ticking: Ui.wallStudioPage === "batch"
                            composing: Ui.wallStudioPage === "compose"
                            itemData: modelData
                            selected: !win.showOutput && WallpaperStudioService.selectedPath === modelData.path
                            queuePos: WallpaperStudioService.collage.indexOf(modelData.path)
                            batchSelected: WallpaperStudioService.batch.contains(modelData.path)
                            onSelectRequested: {
                                grid.forceActiveFocus()
                                grid.selectAt(index)
                            }
                            onViewRequested: { grid.selectAt(index); win.openViewer() }
                            onRangeRequested: grid.tickTo(index)
                            onQueueToggled: path => WallpaperStudioService.collage.toggle(path)
                            onBatchToggled: path => { WallpaperStudioService.batch.toggle(path); if (!Ui.wallStudioPage) Ui.wallStudioPage = "batch" }
                        }
                    }

                    CollageStage { id: bigStage; anchors { fill: parent; margins: 12 } visible: win.arranging }

                    ColumnLayout {
                        visible: grid.count === 0 && !win.arranging
                        anchors.centerIn: parent
                        width: Math.min(360, parent.width - 24)
                        readonly property bool filtered: WallpaperStudioService.searchText !== "" && WallpaperStudioService.files.length > 0
                        spacing: 10
                        StudioNote {
                            horizontalAlignment: Text.AlignHCenter
                            text: WallpaperStudioService.scanning ? qsTr("Reading the folder…")
                                : WallpaperStudioService.statusError ? WallpaperStudioService.statusLine
                                : parent.filtered ? qsTr("No picture here is called “%1”.").arg(WallpaperStudioService.searchText)
                                : qsTr("No pictures in this folder. Open another one, or drop a folder or a picture on this window.")
                        }
                        StudioBtn {
                            visible: !WallpaperStudioService.scanning
                            Layout.alignment: Qt.AlignHCenter
                            primary: true
                            text: parent.filtered ? qsTr("Clear the search") : qsTr("Open folder…")
                            onClicked: parent.filtered ? WallpaperStudioService.searchText = "" : WallpaperStudioService.pickFolder(false)
                        }
                    }

                    Rectangle {
                        visible: dropArea.containsDrag
                        anchors.centerIn: parent; width: dropHint.implicitWidth + 24; height: 32; radius: Theme.corner(4)
                        color: Theme.base; border.width: 1.5; border.color: Theme.signal
                        Text { id: dropHint; anchors.centerIn: parent; text: Ui.wallStudioPage === "figure" ? qsTr("Drop to make it the ash figure") : Ui.wallStudioPage === "compose" ? qsTr("Drop to add to the collage") : qsTr("Drop to open it here"); color: Theme.signalInk; font.family: Theme.font; font.pixelSize: Theme.sizeRead; font.weight: Font.Bold }
                    }
                }

                StudioPreviewPanel {
                    id: studioActions
                    previewPath: win.previewPath
                    room: win.height
                    showOutput: win.showOutput
                    hasOutput: Boolean(WallpaperStudioService.lastOutput)
                    batchRunner: WallpaperStudioService.batch
                    dropping: dropArea.containsDrag
                    Layout.preferredWidth: Math.max(240, Math.min(330, win.width * 0.32))
                    Layout.minimumWidth: 240
                    Layout.maximumWidth: Math.max(240, Math.min(330, win.width * 0.32))
                    Layout.fillWidth: false
                    Layout.fillHeight: true
                    onSelectedImageRequested: win.showOutput = false
                    onLastOutputRequested: win.showOutput = true
                    onViewRequested: win.openViewer()
                }
            }

            // Progress & status footer
            Rectangle {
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
                    font.family: Theme.font; font.pixelSize: Theme.sizeRead
                }
                Text {
                    id: busyTag
                    anchors { right: stopBtn.visible ? stopBtn.left : parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                    text: WallpaperStudioService.busy && WallpaperStudioService.progress > 0 ? Math.round(WallpaperStudioService.progress * 100) + "%" : WallpaperStudioService.busy ? qsTr("Working…") : WallpaperStudioService.scanning ? qsTr("Reading sizes…") : ""
                    color: WallpaperStudioService.busy ? Theme.signalInk : Theme.muted
                    font.family: Theme.font; font.pixelSize: Theme.sizeRead; font.weight: Font.Bold
                }
                StudioBtn {
                    id: stopBtn
                    anchors { right: parent.right; rightMargin: 2; verticalCenter: parent.verticalCenter }
                    visible: WallpaperStudioService.canCancel
                    height: 22
                    text: qsTr("Stop")
                    onClicked: WallpaperStudioService.cancelJob()
                }
            }
        }

        StudioViewer {
            id: viewer
            anchors.fill: parent
            visible: win.viewing
            path: win.previewPath
            entry: WallpaperStudioService.entryFor(path)
            model: WallpaperStudioService.combinedFiles
            revision: WallpaperStudioService.outputRev
            applyLabel: studioActions.applyLabel
            onMoved: delta => grid.selectRelative(delta)
            onPicked: row => grid.selectAt(row)
            onApplied: studioActions.apply()
            cropShape: studioActions.targetWidth / studioActions.targetHeight
            onFullscreenToggled: win.wide = !win.wide
        }

        // Drop a folder or an image to choose the input folder
        DropArea {
            id: dropArea
            anchors.fill: parent
            onEntered: event => { event.accepted = Boolean(WallpaperStudioService.droppedPath(event)) || (Ui.wallStudioPage === "compose" && WallpaperStudioService.droppedPictures(event).length > 0) }
            onDropped: event => Ui.wallStudioPage === "compose" && WallpaperStudioService.droppedPictures(event).length ? WallpaperStudioService.collage.add(WallpaperStudioService.droppedPictures(event)) : Ui.wallStudioPage === "figure" ? WallpaperStudioService.figureDropped(WallpaperStudioService.droppedPath(event)) : WallpaperStudioService.handleDrop(event)
        }
    }
}
