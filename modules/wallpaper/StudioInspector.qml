pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services

// StudioInspector — right-hand action inspector (AI upscale, folder triage, make-panels, gallery-dl, matugen & indexing).
Flickable {
    id: root
    property string page: ""
    property var batchRunner
    function togglePage(next) {
        page = page === next ? "" : next
        contentY = 0
    }

    readonly property bool inputFocused: urlIn.activeFocus
    contentWidth: width
    contentHeight: col.height + 8
    clip: true
    interactive: true
    boundsBehavior: Flickable.StopAtBounds

    ColumnLayout {
        id: col
        width: root.width
        height: implicitHeight
        spacing: 8

        Rectangle {
            visible: root.page === "batch"
            Layout.fillWidth: true; implicitHeight: batchCol.implicitHeight + 14
            radius: 4; color: Theme.surface; border.width: 1; border.color: Theme.hairline
            ColumnLayout {
                id: batchCol
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 7 }
                spacing: 5
                Flow {
                    Layout.fillWidth: true
                    spacing: 4
                    Text {
                        text: qsTr("Batch · %1 selected").arg(root.batchRunner ? root.batchRunner.selectedPaths.length : 0)
                        color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.sizeMd; font.weight: Font.Bold
                    }
                    StudioBtn {
                        text: qsTr("Select visible")
                        enabledBtn: root.batchRunner && !root.batchRunner.running && WallpaperStudioService.combinedFiles.length > 0
                        onClicked: root.batchRunner.selectVisible(WallpaperStudioService.combinedFiles.map(image => image.path))
                    }
                    StudioBtn {
                        text: qsTr("Clear")
                        enabledBtn: root.batchRunner && !root.batchRunner.running && root.batchRunner.selectedPaths.length > 0
                        onClicked: root.batchRunner.clear()
                    }
                }
                Text {
                    Layout.fillWidth: true
                    text: root.batchRunner && root.batchRunner.running ? root.batchRunner.status
                        : root.batchRunner && root.batchRunner.failedPaths.length
                            ? qsTr("%1 failed · retry is available").arg(root.batchRunner.failedPaths.length)
                            : qsTr("Select images with + on each thumbnail.")
                    color: root.batchRunner && root.batchRunner.failedPaths.length ? Theme.warning : Theme.textSecondary
                    font.family: Theme.font; font.pixelSize: Theme.sizeXs; elide: Text.ElideMiddle
                }
                Rectangle {
                    visible: root.batchRunner && root.batchRunner.running
                    Layout.fillWidth: true; Layout.preferredHeight: 4; radius: 2
                    color: Theme.elevated
                    Rectangle {
                        width: parent.width * (root.batchRunner && root.batchRunner.total > 0
                            ? (root.batchRunner.completed + root.batchRunner.itemProgress) / root.batchRunner.total : 0)
                        height: parent.height; radius: 2; color: Theme.signal
                    }
                }
                Flow {
                    Layout.fillWidth: true; spacing: 4
                    StudioBtn {
                        text: root.batchRunner && root.batchRunner.running ? qsTr("Working…") : qsTr("Copy selected")
                        primary: true
                        enabledBtn: root.batchRunner && !root.batchRunner.running && root.batchRunner.selectedPaths.length > 0
                        onClicked: root.batchRunner.run("copy", root.batchRunner.selectedPaths)
                    }
                    StudioBtn {
                        text: qsTr("Upscale selected")
                        enabledBtn: root.batchRunner && !root.batchRunner.running && root.batchRunner.selectedPaths.length > 0
                        onClicked: root.batchRunner.run("upscale", root.batchRunner.selectedPaths)
                    }
                    StudioBtn {
                        text: qsTr("Cancel")
                        visible: root.batchRunner && root.batchRunner.running && !root.batchRunner.cancelled
                        onClicked: root.batchRunner.cancel()
                    }
                    StudioBtn {
                        text: qsTr("Retry failed")
                        visible: root.batchRunner && !root.batchRunner.running && root.batchRunner.failedPaths.length > 0
                        onClicked: root.batchRunner.retryFailed()
                    }
                }
            }
        }

        Rectangle {
            visible: root.page === "upscale"
            Layout.fillWidth: true; implicitHeight: upCol.implicitHeight + 14
            radius: 4; color: Theme.surface; border.width: 1; border.color: Theme.hairline
            ColumnLayout {
                id: upCol
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 7 }
                spacing: 5
                RowLayout {
                    Layout.fillWidth: true
                    Text { text: qsTr("Upscale selected image"); color: Theme.signal; font.family: Theme.font; font.pixelSize: Theme.sizeMd; font.weight: Font.Bold }
                }
                RowLayout {
                    Layout.fillWidth: true; spacing: 7
                    ColumnLayout {
                        Layout.fillWidth: true; spacing: 3
                        Text {
                            Layout.fillWidth: true; elide: Text.ElideMiddle
                            text: WallpaperStudioService.selectedEntry ? WallpaperStudioService.selectedEntry.name : "Select or drop an image"
                            color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.sizeSm; font.weight: Font.Bold
                        }
                        Text {
                            readonly property var e: WallpaperStudioService.selectedEntry
                            readonly property int sc: WallpaperStudioService.upscaleScale
                            text: e ? (e.w + "×" + e.h + " → " + (e.w * sc) + "×" + (e.h * sc) + " (" + sc + "x)") : "Target >= " + WallpaperStudioService.minW + "×" + WallpaperStudioService.minH
                            color: Theme.textSecondary; font.family: Theme.font; font.features: Theme.fontFeatures; font.pixelSize: Theme.sizeXs
                        }
                        Row {
                            spacing: 3
                            Repeater {
                                model: [ { k: "realesrgan-x4plus", t: "PHOTO" }, { k: "realesrgan-x4plus-anime", t: "ANIME" }, { k: "realesr-animevideov3", t: "FAST" } ]
                                StudioBtn {
                                    required property var modelData
                                    text: modelData.t; active: WallpaperStudioService.upscaleModel === modelData.k
                                    onClicked: WallpaperStudioService.upscaleModel = modelData.k
                                }
                            }
                            StudioBtn {
                                text: WallpaperStudioService.upscaleScale + "X"
                                active: true
                                onClicked: WallpaperStudioService.upscaleScale = WallpaperStudioService.upscaleScale === 4 ? 2 : WallpaperStudioService.upscaleScale === 2 ? 3 : 4
                            }
                        }
                    }
                }
                RowLayout {
                    Layout.fillWidth: true; spacing: 5
                    StudioBtn {
                        Layout.fillWidth: true; primary: true; accent: Theme.signal
                        text: WallpaperStudioService.busyAction === "upscale" ? ("UPSCALING " + Math.round(WallpaperStudioService.progress * 100) + "%") : ("UPSCALE " + WallpaperStudioService.upscaleScale + "X")
                        enabledBtn: !WallpaperStudioService.busy && Boolean(WallpaperStudioService.selectedEntry)
                        onClicked: WallpaperStudioService.runUpscale(WallpaperStudioService.selectedPath)
                    }

                }
            }
        }

        Rectangle {
            visible: root.page === "folder"
            Layout.fillWidth: true; implicitHeight: chkCol.implicitHeight + 14
            radius: 4; color: Theme.surface; border.width: 1; border.color: Theme.hairline
            ColumnLayout {
                id: chkCol
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 7 }
                spacing: 5
                Text { text: qsTr("Export input folder"); color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.sizeMd; font.weight: Font.Bold }
                RowLayout {
                    Layout.fillWidth: true
                    StudioBtn {
                        text: WallpaperStudioService.minOverride === "" ? qsTr("Target: display size") : WallpaperStudioService.minOverride
                        onClicked: WallpaperStudioService.minOverride = WallpaperStudioService.minOverride === "" ? "2560x1440"
                            : WallpaperStudioService.minOverride === "2560x1440" ? "3840x2160" : ""
                    }
                    StudioBtn {
                        text: WallpaperStudioService.checkPortraitOk ? qsTr("Portraits allowed") : qsTr("Landscape only")
                        active: WallpaperStudioService.checkPortraitOk
                        onClicked: WallpaperStudioService.checkPortraitOk = !WallpaperStudioService.checkPortraitOk
                    }
                }
                StudioBtn {
                    text: qsTr("Copy qualifying images (%1)").arg(WallpaperStudioService.passingCount)
                    enabledBtn: !WallpaperStudioService.busy && !WallpaperStudioService.scanning && WallpaperStudioService.folder !== WallpaperStudioService.outputDir && WallpaperStudioService.passingCount > 0
                    Layout.fillWidth: true
                    onClicked: WallpaperStudioService.runCheck(false)
                }
                StudioBtn {
                    text: qsTr("Export with 4× upscale")
                    enabledBtn: !WallpaperStudioService.busy && !WallpaperStudioService.scanning && WallpaperStudioService.files.length > 0
                    Layout.fillWidth: true
                    onClicked: WallpaperStudioService.runCheck(true)
                }
            }
        }

        Rectangle {
            visible: root.page === "compose"
            Layout.fillWidth: true; implicitHeight: panCol.implicitHeight + 14
            radius: 4; color: Theme.surface; border.width: 1; border.color: Theme.hairline
            ColumnLayout {
                id: panCol
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 7 }
                spacing: 5
                RowLayout {
                    Layout.fillWidth: true
                    Text { text: qsTr("Composition (%1 of 6)").arg(WallpaperStudioService.panelQueue.length); color: Theme.decor; font.family: Theme.font; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold }
                    Item { Layout.fillWidth: true }
                    StudioBtn { text: "CLEAR"; enabledBtn: !WallpaperStudioService.busy && WallpaperStudioService.panelQueue.length > 0; onClicked: WallpaperStudioService.clearQueue() }
                }
                StudioBtn {
                    readonly property bool inQueue: WallpaperStudioService.queueIndex(WallpaperStudioService.selectedPath) >= 0
                    text: inQueue ? qsTr("Remove selected image") : WallpaperStudioService.panelQueue.length >= 6 ? qsTr("Composition full") : qsTr("Add selected image")
                    enabledBtn: Boolean(WallpaperStudioService.selectedEntry) && (inQueue || WallpaperStudioService.panelQueue.length < 6)
                    onClicked: WallpaperStudioService.toggleQueue(WallpaperStudioService.selectedPath)
                }
                Row {
                    spacing: 4; Layout.preferredHeight: 32; visible: WallpaperStudioService.panelQueue.length > 0
                    Repeater {
                        model: WallpaperStudioService.panelQueue
                        Rectangle {
                            required property string modelData
                            width: 32; height: 32; radius: 2; color: Theme.base; border.width: 1; border.color: Theme.decor; clip: true
                            Image { anchors.fill: parent; source: WallpaperStudioService.imageUrl(modelData); sourceSize.width: 72; sourceSize.height: 72; fillMode: Image.PreserveAspectCrop; asynchronous: true }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: WallpaperStudioService.toggleQueue(modelData) }
                        }
                    }
                }
                Text {
                    visible: WallpaperStudioService.panelQueue.length < 2
                    text: qsTr("Queue 2–6 images with + or Add selected image to build.")
                    color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: Theme.sizeXs; wrapMode: Text.WordWrap; Layout.fillWidth: true
                }
                Flow {
                    Layout.fillWidth: true
                    spacing: 3
                    Repeater {
                        model: [ { k: "strips", t: "STRIPS" }, { k: "shards", t: "SHARDS" }, { k: "slice", t: "STEPPED" }, { k: "portal", t: "PORTAL" }, { k: "rails", t: "RAILS" }, { k: "glitch", t: "GLITCH" }, { k: "editorial", t: "RIBBONS" }, { k: "diamond", t: "DIAMOND" }, { k: "prism", t: "PLANES" } ]
                        StudioBtn {
                            required property var modelData
                            text: modelData.t; active: WallpaperStudioService.panelMode === modelData.k; accent: Theme.decor
                            onClicked: WallpaperStudioService.panelMode = modelData.k
                        }
                    }
                    StudioBtn { text: "GAP " + WallpaperStudioService.panelGap; onClicked: WallpaperStudioService.panelGap = WallpaperStudioService.panelGap === 0 ? 8 : WallpaperStudioService.panelGap === 8 ? 12 : WallpaperStudioService.panelGap === 12 ? 20 : 0 }
                    StudioBtn { visible: ["shards", "editorial", "prism"].includes(WallpaperStudioService.panelMode); text: WallpaperStudioService.panelAngle + "°"; onClicked: WallpaperStudioService.panelAngle = WallpaperStudioService.panelAngle === 6 ? 10 : WallpaperStudioService.panelAngle === 10 ? 15 : 6 }
                    StudioBtn { text: WallpaperStudioService.panelBorder ? "EDGE" : "FLAT"; active: WallpaperStudioService.panelBorder; onClicked: WallpaperStudioService.panelBorder = !WallpaperStudioService.panelBorder }
                }
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 150
                    color: Theme.base
                    border.width: 1
                    border.color: Theme.hairline
                    radius: 3
                    clip: true
                    Image {
                        anchors.fill: parent
                        anchors.margins: 1
                        visible: WallpaperStudioService.panelQueue.length >= 2 && WallpaperStudioService.panelPreviewPath.length > 0
                        source: visible ? WallpaperStudioService.imageUrl(WallpaperStudioService.panelPreviewPath) + "?v=" + WallpaperStudioService.panelPreviewRev : ""
                        sourceSize.width: 700
                        sourceSize.height: 300
                        fillMode: Image.PreserveAspectFit
                        asynchronous: true
                        cache: false
                    }
                    Text {
                        anchors.centerIn: parent
                        visible: WallpaperStudioService.panelQueue.length < 2
                        text: "QUEUE 2+ IMAGES TO PREVIEW"
                        color: Theme.textSecondary
                        font.family: Theme.font
                        font.pixelSize: Theme.sizeXs
                    }
                    Text {
                        anchors.centerIn: parent
                        visible: WallpaperStudioService.panelQueue.length >= 2 && WallpaperStudioService.panelPreviewRunning && !WallpaperStudioService.panelPreviewPath
                        text: "BUILDING PREVIEW…"
                        color: Theme.textSecondary
                        font.family: Theme.font
                        font.pixelSize: Theme.sizeXs
                    }
                    Text {
                        anchors.centerIn: parent
                        visible: WallpaperStudioService.panelQueue.length >= 2 && !WallpaperStudioService.panelPreviewRunning && !WallpaperStudioService.panelPreviewPath
                        text: "PREVIEW UNAVAILABLE"
                        color: Theme.textSecondary
                        font.family: Theme.font
                        font.pixelSize: Theme.sizeXs
                    }
                }
                StudioBtn {
                    primary: true
                    accent: Theme.decor
                    text: WallpaperStudioService.busyAction === "panels" ? qsTr("BUILDING WALLPAPER…")
                        : WallpaperStudioService.busy ? qsTr("WAIT FOR CURRENT TASK")
                        : WallpaperStudioService.panelQueue.length < 2 ? qsTr("ADD 2+ IMAGES")
                        : qsTr("BUILD %1").arg(WallpaperStudioService.panelMode.toUpperCase())
                    enabledBtn: !WallpaperStudioService.busy && WallpaperStudioService.panelQueue.length >= 2
                    Layout.fillWidth: true
                    onClicked: WallpaperStudioService.runMakePanels()
                }
            }
        }

        Rectangle {
            visible: root.page === "folder"
            Layout.fillWidth: true; implicitHeight: netCol.implicitHeight + 14
            radius: 4; color: Theme.surface; border.width: 1; border.color: Theme.hairline
            ColumnLayout {
                id: netCol
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 7 }
                spacing: 5
                Text { text: qsTr("Download images to output"); color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold }
                RowLayout {
                    Layout.fillWidth: true; spacing: 5
                    Rectangle {
                        Layout.fillWidth: true; Layout.preferredHeight: 22; radius: 3; color: Theme.base
                        border.width: 1; border.color: urlIn.activeFocus ? Theme.signal : Theme.hairline
                        TextInput {
                            id: urlIn
                            anchors { fill: parent; leftMargin: 6; rightMargin: 6 }
                            verticalAlignment: TextInput.AlignVCenter
                            color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.sizeXs
                            clip: true; selectByMouse: true
                            text: WallpaperStudioService.galleryUrl
                            onTextChanged: WallpaperStudioService.galleryUrl = text
                            onAccepted: WallpaperStudioService.runGalleryDl(text)
                            Text { anchors.verticalCenter: parent.verticalCenter; visible: !urlIn.text; text: "Paste or drop Pinterest board/pin URL…"; color: Theme.muted; font.family: Theme.font; font.pixelSize: Theme.sizeXs }
                        }
                    }
                    StudioBtn { text: qsTr("Download"); primary: true; accent: Theme.signal; enabledBtn: !WallpaperStudioService.busy && WallpaperStudioService.galleryUrl.trim().length > 0; onClicked: WallpaperStudioService.runGalleryDl(urlIn.text) }
                }
                StudioBtn { Layout.fillWidth: true; text: qsTr("Rebuild wallpaper index & thumbnails"); enabledBtn: !WallpaperStudioService.busy; onClicked: WallpaperStudioService.runIndex() }
            }
        }

    }

    WheelHandler { orientation: Qt.Vertical; acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad; target: null; onWheel: event => { const delta = event.pixelDelta.y || event.angleDelta.y / 120 * 54; root.contentY = Math.max(0, Math.min(root.contentHeight - root.height, root.contentY - delta)); event.accepted = true } }
    Rectangle { parent: root; z: 2; anchors { top: parent.top; right: parent.right; bottom: parent.bottom; rightMargin: 2; topMargin: 2; bottomMargin: 2 } width: 3; visible: root.contentHeight > root.height; color: Theme.elevated; radius: 2; Rectangle { readonly property real scrollRange: Math.max(1, root.contentHeight - root.height); width: parent.width; height: Math.min(parent.height, Math.max(24, parent.height * root.height / root.contentHeight)); y: (parent.height - height) * root.contentY / scrollRange; color: Theme.textSecondary; radius: 2 } }
}
