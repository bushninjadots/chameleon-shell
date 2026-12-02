pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services

// StudioInspector — right-hand action inspector (AI upscale, folder triage, make-panels, gallery-dl, matugen & indexing).
Flickable {
    id: root
    readonly property bool inputFocused: urlIn.activeFocus
    contentWidth: width
    contentHeight: col.implicitHeight + 8
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    ColumnLayout {
        id: col
        width: root.width
        spacing: 8

        // 01. AI Upscale (Real-ESRGAN)
        Rectangle {
            Layout.fillWidth: true; implicitHeight: upCol.implicitHeight + 14
            radius: 4; color: Theme.surface; border.width: 1; border.color: Theme.hairline
            ColumnLayout {
                id: upCol
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 7 }
                spacing: 5
                RowLayout {
                    Layout.fillWidth: true
                    Text { text: "01 // AI UPSCALE (REALESRGAN)"; color: Theme.signal; font.family: Theme.font; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold }
                    Item { Layout.fillWidth: true }
                    StudioBtn {
                        text: WallpaperStudioService.outToWallpapers ? "OUT: WALLPAPERS" : "OUT: PASSED/"
                        active: WallpaperStudioService.outToWallpapers
                        onClicked: WallpaperStudioService.outToWallpapers = !WallpaperStudioService.outToWallpapers
                    }
                }
                RowLayout {
                    Layout.fillWidth: true; spacing: 7
                    Rectangle {
                        width: 88; height: 54; radius: 3; color: Theme.base; border.width: 1; border.color: Theme.hairline; clip: true
                        Image {
                            anchors.fill: parent; asynchronous: true; cache: true
                            source: WallpaperStudioService.selectedPath ? ("file://" + WallpaperStudioService.selectedPath) : ""
                            sourceSize.width: 180; fillMode: Image.PreserveAspectCrop
                        }
                    }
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
                        enabledBtn: !WallpaperStudioService.busy && Boolean(WallpaperStudioService.selectedPath)
                        onClicked: WallpaperStudioService.runUpscale(WallpaperStudioService.selectedPath)
                    }
                    StudioBtn {
                        text: "APPLY + MATUGEN"; accent: Theme.nominal
                        enabledBtn: !WallpaperStudioService.busy && Boolean(WallpaperStudioService.selectedPath)
                        onClicked: WallpaperStudioService.applyMatugen(WallpaperStudioService.selectedPath)
                    }
                }
            }
        }

        // 02. Folder Triage (check-wallpapers.sh)
        Rectangle {
            Layout.fillWidth: true; implicitHeight: chkCol.implicitHeight + 14
            radius: 4; color: Theme.surface; border.width: 1; border.color: Theme.hairline
            ColumnLayout {
                id: chkCol
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 7 }
                spacing: 5
                RowLayout {
                    Layout.fillWidth: true; spacing: 4
                    Text { text: "02 // FOLDER CHECK"; color: Theme.nominal; font.family: Theme.font; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold }
                    Item { Layout.fillWidth: true }
                    StudioBtn {
                        text: WallpaperStudioService.minOverride === "" ? "AUTO" : WallpaperStudioService.minOverride
                        onClicked: WallpaperStudioService.minOverride = WallpaperStudioService.minOverride === "" ? "2560x1440"
                            : WallpaperStudioService.minOverride === "2560x1440" ? "3840x2160" : ""
                    }
                    StudioBtn { text: WallpaperStudioService.checkPortraitOk ? "PORT:OK" : "LAND"; active: WallpaperStudioService.checkPortraitOk; onClicked: WallpaperStudioService.checkPortraitOk = !WallpaperStudioService.checkPortraitOk }
                    StudioBtn { text: WallpaperStudioService.checkCopy ? "COPY" : "MOVE"; active: WallpaperStudioService.checkCopy; onClicked: WallpaperStudioService.checkCopy = !WallpaperStudioService.checkCopy }
                }
                RowLayout {
                    Layout.fillWidth: true; spacing: 5
                    StudioBtn { Layout.fillWidth: true; text: "DRY CHECK"; enabledBtn: !WallpaperStudioService.busy; onClicked: WallpaperStudioService.runCheck(true, false) }
                    StudioBtn { Layout.fillWidth: true; text: "CHECK → PASSED"; accent: Theme.nominal; active: true; enabledBtn: !WallpaperStudioService.busy; onClicked: WallpaperStudioService.runCheck(false, false) }
                }
                RowLayout {
                    Layout.fillWidth: true; spacing: 5
                    StudioBtn { Layout.fillWidth: true; text: "CHECK + 4X UPSCALE"; enabledBtn: !WallpaperStudioService.busy; onClicked: WallpaperStudioService.runCheck(false, true) }
                    StudioBtn {
                        Layout.fillWidth: true; accent: Theme.nominal
                        text: "IMPORT PASSED (" + WallpaperStudioService.passedCount + ")"
                        enabledBtn: !WallpaperStudioService.busy && WallpaperStudioService.passedCount > 0
                        onClicked: WallpaperStudioService.importPassed()
                    }
                }
            }
        }

        // 03. Make Panels (strips / shards / slice)
        Rectangle {
            Layout.fillWidth: true; implicitHeight: panCol.implicitHeight + 14
            radius: 4; color: Theme.surface; border.width: 1; border.color: Theme.hairline
            ColumnLayout {
                id: panCol
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 7 }
                spacing: 5
                RowLayout {
                    Layout.fillWidth: true
                    Text { text: "03 // MAKE PANELS (" + WallpaperStudioService.panelQueue.length + "/6)"; color: Theme.decor; font.family: Theme.font; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold }
                    Item { Layout.fillWidth: true }
                    StudioBtn { text: "CLEAR"; enabledBtn: !WallpaperStudioService.busy && WallpaperStudioService.panelQueue.length > 0; onClicked: WallpaperStudioService.clearQueue() }
                }
                Row {
                    spacing: 4; height: 32; visible: WallpaperStudioService.panelQueue.length > 0
                    Repeater {
                        model: WallpaperStudioService.panelQueue
                        Rectangle {
                            required property string modelData
                            width: 32; height: 32; radius: 2; color: Theme.base; border.width: 1; border.color: Theme.decor; clip: true
                            Image { anchors.fill: parent; source: "file://" + modelData; sourceSize.width: 72; fillMode: Image.PreserveAspectCrop; asynchronous: true }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: WallpaperStudioService.toggleQueue(modelData) }
                        }
                    }
                }
                Text {
                    visible: WallpaperStudioService.panelQueue.length < 2
                    text: "Drag 2–6 images in or click + on cards to compose strips/shards/slice."
                    color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: Theme.sizeXs; wrapMode: Text.WordWrap; Layout.fillWidth: true
                }
                Row {
                    spacing: 3
                    Repeater {
                        model: [ { k: "strips", t: "STRIPS" }, { k: "shards", t: "SHARDS" }, { k: "slice", t: "SLICE" } ]
                        StudioBtn {
                            required property var modelData
                            text: modelData.t; active: WallpaperStudioService.panelMode === modelData.k; accent: Theme.decor
                            onClicked: WallpaperStudioService.panelMode = modelData.k
                        }
                    }
                    StudioBtn { text: "GAP " + WallpaperStudioService.panelGap; onClicked: WallpaperStudioService.panelGap = WallpaperStudioService.panelGap === 0 ? 8 : WallpaperStudioService.panelGap === 8 ? 12 : WallpaperStudioService.panelGap === 12 ? 20 : 0 }
                    StudioBtn { visible: WallpaperStudioService.panelMode === "shards"; text: WallpaperStudioService.panelAngle + "°"; onClicked: WallpaperStudioService.panelAngle = WallpaperStudioService.panelAngle === 6 ? 10 : WallpaperStudioService.panelAngle === 10 ? 15 : 6 }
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
                        source: visible ? "file://" + WallpaperStudioService.panelPreviewPath + "?v=" + WallpaperStudioService.panelPreviewRev : ""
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
                    Layout.fillWidth: true; primary: true; accent: Theme.decor
                    text: WallpaperStudioService.busyAction === "panels" ? "COMPOSING PANEL…" : ("COMPOSE " + WallpaperStudioService.panelMode.toUpperCase())
                    enabledBtn: !WallpaperStudioService.busy && WallpaperStudioService.panelQueue.length >= 2
                    onClicked: WallpaperStudioService.runMakePanels()
                }
            }
        }

        // 04. Pinterest Fetch (gallery-dl) & Wallpaper Cache Index
        Rectangle {
            Layout.fillWidth: true; implicitHeight: netCol.implicitHeight + 14
            radius: 4; color: Theme.surface; border.width: 1; border.color: Theme.hairline
            ColumnLayout {
                id: netCol
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 7 }
                spacing: 5
                Text { text: "04 // FETCH (GALLERY-DL) & CACHE INDEX"; color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold }
                RowLayout {
                    Layout.fillWidth: true; spacing: 5
                    Rectangle {
                        Layout.fillWidth: true; height: 22; radius: 3; color: Theme.base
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
                    StudioBtn { text: "FETCH"; primary: true; accent: Theme.signal; enabledBtn: !WallpaperStudioService.busy && WallpaperStudioService.galleryUrl.trim().length > 0; onClicked: WallpaperStudioService.runGalleryDl(urlIn.text) }
                }
                StudioBtn { Layout.fillWidth: true; text: "INDEX COLORS + REBUILD THUMBS (WALLPAPERS/)"; enabledBtn: !WallpaperStudioService.busy; onClicked: WallpaperStudioService.runIndex() }
            }
        }

        // Output Preview
        Rectangle {
            visible: WallpaperStudioService.lastOutput !== ""
            Layout.fillWidth: true; implicitHeight: outCol.implicitHeight + 12
            radius: 4; color: Theme.elevated; border.width: 1; border.color: Theme.nominal
            ColumnLayout {
                id: outCol
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 6 }
                spacing: 5
                Rectangle {
                    Layout.fillWidth: true; height: 102; radius: 3; color: Theme.base; clip: true
                    Image {
                        anchors.fill: parent; asynchronous: true; cache: false
                        source: WallpaperStudioService.lastOutput ? ("file://" + WallpaperStudioService.lastOutput + "?r=" + WallpaperStudioService.outputRev) : ""
                        sourceSize.width: 440; fillMode: Image.PreserveAspectCrop
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    Text { Layout.fillWidth: true; elide: Text.ElideMiddle; text: WallpaperStudioService.lastOutput.split("/").pop(); color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.sizeXs }
                    StudioBtn { text: "APPLY NOW"; primary: true; accent: Theme.nominal; onClicked: WallpaperStudioService.applyMatugen(WallpaperStudioService.lastOutput) }
                }
            }
        }
    }
}
