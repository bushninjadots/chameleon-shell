pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services

// StudioInspector — the Studio's tools, one page at a time: upscale, collage, several at once, folder, download, ash figure.
Flickable {
    id: root
    readonly property string page: Ui.wallStudioPage
    property var batchRunner
    property bool dropping: false            // a file hangs over the window
    readonly property var studio: WallpaperStudioService
    readonly property var entry: studio.selectedEntry
    readonly property int queued: studio.panelQueue.length
    readonly property int ticked: batchRunner ? batchRunner.selectedPaths.length : 0
    readonly property bool batching: Boolean(batchRunner && batchRunner.running)
    readonly property string screenSize: studio.minW + " × " + studio.minH
    signal resultRequested()                 // show the last result full screen
    function togglePage(next) {
        Ui.wallStudioPage = page === next ? "" : next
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

        StudioPage {
            visible: root.page === "batch"
            title: qsTr("Several at once")
            about: qsTr("Tick the pictures you want: use the box on each one, or hold Ctrl and click. Shift and click ticks a whole row.")
            RowLayout {
                Layout.fillWidth: true
                Text { Layout.fillWidth: true; text: root.ticked === 1 ? qsTr("1 picture ticked") : qsTr("%1 pictures ticked").arg(root.ticked); color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.sizeMd; font.weight: Font.Bold }
                StudioBtn {
                    text: qsTr("Tick all")
                    enabledBtn: !root.batching && root.studio.combinedFiles.length > 0
                    onClicked: root.batchRunner.selectVisible(root.studio.combinedFiles.map(image => image.path))
                }
                StudioBtn { text: qsTr("Untick all"); enabledBtn: !root.batching && root.ticked > 0; onClicked: root.batchRunner.clear() }
            }
            StudioNote {
                readonly property int failed: root.batchRunner ? root.batchRunner.failedPaths.length : 0
                text: root.batchRunner ? root.batchRunner.status : ""
                bad: failed > 0 && !root.batching
            }
            Rectangle {
                visible: root.batching
                Layout.fillWidth: true; Layout.preferredHeight: 4; radius: 2
                color: Theme.elevated
                Rectangle {
                    width: parent.width * (root.batchRunner && root.batchRunner.total > 0
                        ? (root.batchRunner.completed + root.batchRunner.itemProgress) / root.batchRunner.total : 0)
                    height: parent.height; radius: 2; color: Theme.signal
                }
            }
            StudioBtn {
                Layout.fillWidth: true; primary: true; visible: !root.batching
                text: qsTr("Copy them to the results folder")
                enabledBtn: root.ticked > 0
                onClicked: root.batchRunner.run("copy", root.batchRunner.selectedPaths)
            }
            StudioBtn {
                Layout.fillWidth: true; visible: !root.batching
                text: qsTr("Upscale them")
                hint: qsTr("Makes a larger copy of each one, with the settings of the Upscale tool")
                enabledBtn: root.ticked > 0
                onClicked: root.batchRunner.run("upscale", root.batchRunner.selectedPaths)
            }
            StudioBtn { Layout.fillWidth: true; visible: root.batching && !root.batchRunner.cancelled; text: qsTr("Stop"); onClicked: root.batchRunner.cancel() }
            StudioBtn {
                Layout.fillWidth: true
                visible: !root.batching && Boolean(root.batchRunner) && root.batchRunner.failedPaths.length > 0
                text: qsTr("Try the failed ones again")
                onClicked: root.batchRunner.retryFailed()
            }
        }

        StudioFigures { visible: root.page === "figure"; over: root.dropping; Layout.fillWidth: true }

        StudioPage {
            id: upscale
            readonly property int times: root.studio.upscaleScale
            readonly property bool tooLarge: root.studio.upscaleTooLarge(root.entry)
            visible: root.page === "upscale"
            title: qsTr("Upscale")
            about: qsTr("Makes a larger, sharper copy of a small picture. The original stays as it is.")
            StudioChoice {
                label: qsTr("What kind of picture is it?")
                options: [ { k: "realesrgan-x4plus", t: qsTr("Photo"), hint: qsTr("Photos and anything realistic") },
                    { k: "realesrgan-x4plus-anime", t: qsTr("Drawing"), hint: qsTr("Anime, drawings and flat colours") },
                    { k: "realesr-animevideov3", t: qsTr("Drawing, fast"), hint: qsTr("Quicker, with a little less detail") } ]
                current: root.studio.upscaleModel
                onPicked: key => root.studio.upscaleModel = key
            }
            StudioChoice {
                visible: root.studio.upscaleScales.length > 1
                label: qsTr("How much larger?")
                options: root.studio.upscaleScales.map(n => ({ k: n, t: n + "×" }))
                current: upscale.times
                onPicked: key => root.studio.upscaleScale = key
            }
            StudioNote {
                text: !root.entry ? qsTr("Click a picture first.")
                    : !(root.entry.w > 0) ? "" : upscale.tooLarge ? qsTr("This picture is already large (%1 × %2), so it does not need it.").arg(root.entry.w).arg(root.entry.h)
                    : qsTr("Now %1 × %2, after %3 × %4").arg(root.entry.w).arg(root.entry.h).arg(root.entry.w * upscale.times).arg(root.entry.h * upscale.times)
            }
            StudioBtn {
                Layout.fillWidth: true; primary: true
                text: root.studio.busyAction === "upscale" ? qsTr("Upscaling… %1%").arg(Math.round(root.studio.progress * 100)) : qsTr("Make it %1× larger").arg(upscale.times)
                enabledBtn: !root.studio.busy && Boolean(root.entry) && !upscale.tooLarge
                onClicked: root.studio.runUpscale(root.studio.selectedPath)
            }
            StudioBtn {
                Layout.fillWidth: true
                visible: !root.studio.busy && Boolean(root.studio.desk.origins[root.studio.lastOutput])
                text: qsTr("See before and after")
                hint: qsTr("Opens the last result full screen, with a line to drag across it")
                onClicked: { root.studio.desk.compareNext = true; root.resultRequested() }
            }
        }

        StudioPage {
            visible: root.page === "folder"
            title: qsTr("Folder")
            about: qsTr("Finds the pictures here that are large enough for a wallpaper and copies them to the results folder.")
            StudioChoice {
                label: qsTr("At least this large")
                options: [ { k: "", t: qsTr("My screen"), hint: root.studio.minOverride === "" ? root.screenSize : "" }, { k: "2560x1440", t: "2560 × 1440" }, { k: "3840x2160", t: "3840 × 2160" } ]
                current: root.studio.minOverride
                onPicked: key => root.studio.minOverride = key
            }
            StudioChoice {
                label: qsTr("Tall pictures")
                options: [ { k: false, t: qsTr("Leave out") }, { k: true, t: qsTr("Include") } ]
                current: root.studio.checkPortraitOk
                onPicked: key => root.studio.checkPortraitOk = key
            }
            StudioBtn {
                Layout.fillWidth: true; primary: true
                text: root.studio.passingCount === 1 ? qsTr("Copy the 1 that fits") : qsTr("Copy the %1 that fit").arg(root.studio.passingCount)
                enabledBtn: !root.studio.busy && !root.studio.scanning && root.studio.folder !== root.studio.outputDir && root.studio.passingCount > 0
                onClicked: root.studio.runCheck(false)
            }
            StudioBtn {
                Layout.fillWidth: true
                text: qsTr("Copy them, and upscale the small ones")
                hint: qsTr("Small pictures are made 4× larger first. This can take a while.")
                enabledBtn: !root.studio.busy && !root.studio.scanning && root.studio.files.length > 0
                onClicked: root.studio.runCheck(true)
            }
            StudioNote { visible: root.studio.folder === root.studio.outputDir; text: qsTr("You are looking at the results folder itself, so there is nothing to copy.") }
            Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.hairline }
            StudioNote { text: qsTr("Thumbnails or the wallpaper list out of date?") }
            StudioBtn { Layout.fillWidth: true; text: qsTr("Build the wallpaper list again"); enabledBtn: !root.studio.busy; onClicked: root.studio.runIndex() }
        }

        StudioPage {
            visible: root.page === "download"
            title: qsTr("Download")
            about: qsTr("Paste a link to a Pinterest board or pin. Its pictures go to the results folder.")
            Rectangle {
                Layout.fillWidth: true; Layout.preferredHeight: 28; radius: Theme.corner(3); color: Theme.base
                border.width: 1; border.color: urlIn.activeFocus ? Theme.signal : Theme.hairline
                TextInput {
                    id: urlIn
                    anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                    verticalAlignment: TextInput.AlignVCenter
                    color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.sizeSm
                    clip: true; selectByMouse: true
                    text: root.studio.galleryUrl
                    onTextChanged: root.studio.galleryUrl = text
                    onAccepted: root.studio.runGalleryDl(text)
                    Accessible.name: qsTr("Link to download")
                    Text { anchors.verticalCenter: parent.verticalCenter; visible: !urlIn.text; text: qsTr("Paste a link"); color: Theme.textSecondary; font: urlIn.font }
                }
            }
            StudioBtn { Layout.fillWidth: true; text: qsTr("Download"); primary: true; enabledBtn: !root.studio.busy && root.studio.galleryUrl.trim().length > 0; onClicked: root.studio.runGalleryDl(urlIn.text) }
        }

        StudioPage {
            visible: root.page === "compose"
            title: qsTr("Collage")
            about: qsTr("Joins 2 to 6 pictures into one wallpaper. Press + on the pictures you want, in the order you want them.")
            RowLayout {
                Layout.fillWidth: true
                Text { Layout.fillWidth: true; text: qsTr("%1 of 6 pictures").arg(root.queued); color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.sizeMd; font.weight: Font.Bold }
                StudioBtn {
                    readonly property bool inQueue: root.studio.queueIndex(root.studio.selectedPath) >= 0
                    text: inQueue ? qsTr("Take out") : qsTr("Add this one")
                    hint: inQueue ? qsTr("Takes the selected picture out of the collage") : qsTr("Adds the selected picture to the collage")
                    enabledBtn: Boolean(root.entry) && (inQueue || root.queued < 6)
                    onClicked: root.studio.toggleQueue(root.studio.selectedPath)
                }
                StudioBtn { text: qsTr("Start over"); enabledBtn: !root.studio.busy && root.queued > 0; onClicked: root.studio.clearQueue() }
            }
            StudioQueueStrip { Layout.fillWidth: true; visible: root.queued > 0 }
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: root.queued < 2 ? 48 : 150
                color: Theme.base
                border.width: 1; border.color: Theme.hairline
                radius: Theme.corner(3)
                clip: true
                Image {
                    anchors { fill: parent; margins: 1 }
                    visible: root.queued >= 2 && root.studio.panelPreviewPath.length > 0
                    source: visible ? root.studio.imageUrl(root.studio.panelPreviewPath) + "?v=" + root.studio.panelPreviewRev : ""
                    sourceSize: Qt.size(700, 300)
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    cache: false
                }
                Text {
                    anchors.centerIn: parent
                    text: root.queued < 2 ? qsTr("Add %1 more to see it here").arg(2 - root.queued)
                        : root.studio.panelPreviewPath ? "" : root.studio.panelPreviewRunning ? qsTr("Making the preview…") : qsTr("No preview available")
                    color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: Theme.sizeSm
                }
            }
            StudioChoice {
                label: qsTr("Layout")
                options: [ { k: "strips", t: qsTr("Strips") }, { k: "shards", t: qsTr("Shards") }, { k: "slice", t: qsTr("Steps") }, { k: "portal", t: qsTr("Portal") }, { k: "rails", t: qsTr("Rails") }, { k: "glitch", t: qsTr("Glitch") }, { k: "editorial", t: qsTr("Ribbons") }, { k: "diamond", t: qsTr("Diamond") }, { k: "prism", t: qsTr("Planes") } ]
                current: root.studio.panelMode
                onPicked: key => root.studio.panelMode = key
            }
            StudioChoice {
                label: qsTr("Space between pictures")
                options: [ { k: 0, t: qsTr("None") }, { k: 8, t: qsTr("Small") }, { k: 12, t: qsTr("Medium") }, { k: 20, t: qsTr("Large") } ]
                current: root.studio.panelGap
                onPicked: key => root.studio.panelGap = key
            }
            StudioChoice {
                visible: ["shards", "editorial", "prism"].includes(root.studio.panelMode)
                label: qsTr("Slant")
                options: [6, 10, 15].map(n => ({ k: n, t: n + "°" }))
                current: root.studio.panelAngle
                onPicked: key => root.studio.panelAngle = key
            }
            StudioChoice {
                label: qsTr("Line around each picture")
                options: [ { k: false, t: qsTr("Off") }, { k: true, t: qsTr("On") } ]
                current: root.studio.panelBorder
                onPicked: key => root.studio.panelBorder = key
            }
            StudioBtn {
                Layout.fillWidth: true; primary: true
                text: root.studio.busyAction === "panels" ? qsTr("Making the wallpaper…") : root.studio.busy ? qsTr("Wait for the current task") : qsTr("Make the wallpaper")
                enabledBtn: !root.studio.busy && root.queued >= 2
                onClicked: root.studio.runMakePanels()
            }
        }
    }

    WheelHandler { orientation: Qt.Vertical; acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad; target: null; onWheel: event => { const delta = event.pixelDelta.y || event.angleDelta.y / 120 * 54; root.contentY = Math.max(0, Math.min(root.contentHeight - root.height, root.contentY - delta)); event.accepted = true } }
    Rectangle { parent: root; z: 2; anchors { top: parent.top; right: parent.right; bottom: parent.bottom; rightMargin: 2; topMargin: 2; bottomMargin: 2 } width: 3; visible: root.contentHeight > root.height; color: Theme.elevated; radius: 2; Rectangle { readonly property real scrollRange: Math.max(1, root.contentHeight - root.height); width: parent.width; height: Math.min(parent.height, Math.max(24, parent.height * root.height / root.contentHeight)); y: (parent.height - height) * root.contentY / scrollRange; color: Theme.textSecondary; radius: 2 } }
}
