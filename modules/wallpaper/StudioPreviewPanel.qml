pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import qs.services
import qs.modules.wallpaper

ColumnLayout {
    id: root
    property string previewPath: ""
    property bool showOutput: false
    property bool hasOutput: false
    property bool fullscreen: false
    property alias dropping: actions.dropping
    property var batchRunner
    property string fitMode: "Fit"
    property string outputTarget: "All outputs"
    property bool reviewing: false
    property real viewerZoom: 1
    property int viewerRotation: 0
    readonly property bool settingsOpen: actions.page !== ""
    readonly property bool inputFocused: actions.inputFocused
    readonly property var outputNames: ["All outputs"].concat(Quickshell.screens.map(s => s.name))
    readonly property var targetScreen: outputTarget === "All outputs"
        ? (Hyprland.focusedMonitor ? Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor.name) : Quickshell.screens[0])
        : Quickshell.screens.find(s => s.name === outputTarget)
    readonly property var targetMonitor: Hyprland.monitors.values.find(m => m.name === outputTarget)
    readonly property int targetWidth: Math.max(1, Number(targetMonitor?.width) || Number(targetScreen?.width) || WallpaperStudioService.minW)
    readonly property int targetHeight: Math.max(1, Number(targetMonitor?.height) || Number(targetScreen?.height) || WallpaperStudioService.minH)
    readonly property bool previewReady: previewImage.status === Image.Ready
    signal selectedImageRequested()
    signal lastOutputRequested()
    signal previousRequested()
    signal nextRequested()
    signal fullscreenRequested()
    onVisibleChanged: if (!visible) reviewing = false
    onPreviewPathChanged: { viewerZoom = 1; viewerRotation = 0 }

    function zoomBy(factor) { viewerZoom = Math.max(0.25, Math.min(5, viewerZoom * factor)) }
    function resetView() { viewerZoom = 1; viewerRotation = 0 }
    function rotateView() { viewerRotation = (viewerRotation + 90) % 360 }

    spacing: 6
    Layout.fillWidth: true
    Layout.fillHeight: true

    Rectangle {
        Layout.fillWidth: true
        Layout.fillHeight: root.fullscreen || !root.settingsOpen
        Layout.preferredHeight: root.fullscreen ? 0 : root.settingsOpen ? 112 : 0
        Layout.minimumHeight: root.fullscreen ? 1 : root.settingsOpen ? 96 : 150
        color: Theme.surface
        border.color: Theme.hairline
        border.width: 1
        radius: Theme.corner(4)
        clip: true

        Rectangle {
            width: root.fullscreen ? parent.width : Math.min(parent.width - 18, (parent.height - 18) * root.targetWidth / root.targetHeight)
            height: root.fullscreen ? parent.height : Math.min(parent.height - 18, (parent.width - 18) * root.targetHeight / root.targetWidth)
            anchors.centerIn: parent
            color: Theme.base
            radius: Theme.corner(4)
            clip: true

            Image {
                anchors.fill: parent
                source: root.fitMode === "Backdrop" && root.previewPath ? WallpaperStudioService.imageUrl(root.previewPath) : ""
                sourceSize.width: 700
                sourceSize.height: 650
                fillMode: Image.PreserveAspectCrop
                opacity: 0.42
                asynchronous: true
            }
            Rectangle {
                anchors.fill: parent
                visible: root.fitMode === "Backdrop"
                color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.26)
            }
            Image {
                id: previewImage
                anchors.fill: parent
                anchors.margins: root.fitMode === "Backdrop" ? 5 : 0
                source: root.previewPath ? WallpaperStudioService.imageUrl(root.previewPath)
                    + (root.showOutput && WallpaperStudioService.lastOutput ? "?r=" + WallpaperStudioService.outputRev : "") : ""
                sourceSize.width: Math.min(4096, Math.max(1000, Math.round(root.targetWidth * root.viewerZoom)))
                sourceSize.height: Math.min(4096, Math.max(1000, Math.round(root.targetHeight * root.viewerZoom)))
                fillMode: root.fitMode === "Fill" ? Image.PreserveAspectCrop : Image.PreserveAspectFit
                rotation: root.viewerRotation
                transform: Scale {
                    origin.x: previewImage.width / 2
                    origin.y: previewImage.height / 2
                    xScale: root.viewerZoom
                    yScale: root.viewerZoom
                }
                asynchronous: true
                cache: false
                Accessible.name: root.previewPath.split("/").pop()
            }
            Text {
                anchors.centerIn: parent
                visible: root.previewPath && previewImage.status !== Image.Ready
                text: previewImage.status === Image.Error ? qsTr("Preview unavailable") : qsTr("Loading preview…")
                color: Theme.textSecondary
                font.family: Theme.font
                font.pixelSize: Theme.sizeSm
            }
            Rectangle {
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 1 }
                height: root.fullscreen ? 24 : 18
                color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.86)
                Text {
                    anchors.centerIn: parent
                    textFormat: Text.PlainText
                    text: root.targetWidth + " × " + root.targetHeight + "  ·  " + root.outputTarget
                    color: Theme.textSecondary
                    font.family: Theme.font
                    font.features: Theme.fontFeatures
                    font.pixelSize: Theme.sizeXs
                }
            }
            Text {
                anchors.centerIn: parent
                visible: !root.previewPath
                text: qsTr("Choose an image to preview")
                color: Theme.textSecondary
                font.family: Theme.font
                font.pixelSize: Theme.sizeSm
            }
            Rectangle {
                anchors { left: parent.left; right: parent.right; top: parent.top }
                height: 27
                visible: root.reviewing
                color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.94)
                Text {
                    anchors.centerIn: parent
                    text: qsTr("PREVIEW · NOT APPLIED")
                    color: Theme.signal
                    font.family: Theme.font
                    font.pixelSize: Theme.sizeXs
                    font.weight: Font.Bold
                }
            }
            Rectangle {   // last, so the size strip and the image never paint over the frame
                anchors.fill: parent
                visible: !root.fullscreen
                color: "transparent"; radius: parent.radius
                border.width: 2; border.color: Theme.textSecondary
                Accessible.ignored: true
            }
        }
    }

    Text {
        Layout.fillWidth: true
        visible: !root.fullscreen && !root.settingsOpen && Boolean(WallpaperStudioService.selectedEntry)
        text: WallpaperStudioService.selectedEntry
            ? qsTr("Source: %1 × %2").arg(WallpaperStudioService.selectedEntry.w).arg(WallpaperStudioService.selectedEntry.h) : ""
        color: Theme.textSecondary
        font.family: Theme.font
        font.features: Theme.fontFeatures
        font.pixelSize: Theme.sizeSm
    }
    Text {
        Layout.fillWidth: true
        elide: Text.ElideMiddle
        textFormat: Text.PlainText
        text: root.previewPath ? root.previewPath.split("/").pop() : ""
        color: Theme.text
        font.family: Theme.font
        font.pixelSize: Theme.sizeMd
        font.weight: Font.Bold
        visible: !root.fullscreen && Boolean(text)
    }

    RowLayout {
        visible: !root.fullscreen && !root.settingsOpen
        Layout.fillWidth: true
        spacing: 3
        StudioBtn {
            text: qsTr("Output: %1").arg(root.outputTarget)
            Layout.fillWidth: true
            enabledBtn: !root.reviewing
            onClicked: {
                const i = root.outputNames.indexOf(root.outputTarget)
                root.outputTarget = root.outputNames[(i + 1) % root.outputNames.length]
            }
        }
        Repeater {
            model: [{ key: "Fit", label: "FIT" }, { key: "Fill", label: "FILL" }, { key: "Backdrop", label: "BACKDROP" }]
            StudioBtn {
                required property var modelData
                text: modelData.label
                active: root.fitMode === modelData.key
                enabledBtn: !root.reviewing
                onClicked: root.fitMode = modelData.key
            }
        }
    }
    Text {
        visible: !root.fullscreen && !root.settingsOpen
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        text: root.fitMode === "Fit" ? qsTr("Fit shows the whole image; empty space may remain.")
            : root.fitMode === "Fill" ? qsTr("Fill covers the monitor and crops the edges.")
            : qsTr("Backdrop keeps the full image over a darkened crop. Export adds the background blur.")
        color: Theme.textSecondary
        font.family: Theme.font
        font.pixelSize: Theme.sizeXs
    }

    Flow {
        visible: !root.fullscreen && !root.settingsOpen
        Layout.fillWidth: true
        spacing: 3
        StudioBtn { text: qsTr("‹ Prev"); Accessible.name: qsTr("Previous image"); onClicked: root.previousRequested() }
        StudioBtn { text: qsTr("Next ›"); Accessible.name: qsTr("Next image"); onClicked: root.nextRequested() }
        StudioBtn { text: "−"; Accessible.name: qsTr("Zoom out"); enabledBtn: root.viewerZoom > 0.25; onClicked: root.zoomBy(1 / 1.25) }
        StudioBtn { text: Math.round(root.viewerZoom * 100) + "%"; Accessible.name: qsTr("Reset zoom and rotation"); onClicked: root.resetView() }
        StudioBtn { text: "+"; Accessible.name: qsTr("Zoom in"); enabledBtn: root.viewerZoom < 5; onClicked: root.zoomBy(1.25) }
        StudioBtn { text: qsTr("Rotate"); Accessible.name: qsTr("Rotate image 90 degrees"); onClicked: root.rotateView() }
        StudioBtn { text: qsTr("Fullscreen"); Accessible.name: qsTr("Toggle fullscreen image view"); onClicked: root.fullscreenRequested() }
    }
    Text {
        visible: !root.fullscreen && !root.settingsOpen
        Layout.fillWidth: true
        text: qsTr("← / → browse · + / − zoom · R rotate · F fullscreen · 0 reset")
        color: Theme.textSecondary
        font.family: Theme.font
        font.pixelSize: Theme.sizeXs
    }

    RowLayout {
        visible: !root.fullscreen && !root.settingsOpen
        Layout.fillWidth: true
        StudioBtn {
            visible: root.hasOutput
            text: qsTr("Selected")
            active: !root.showOutput
            onClicked: root.selectedImageRequested()
        }
        StudioBtn {
            visible: root.hasOutput
            text: qsTr("Last result")
            active: root.showOutput
            onClicked: root.lastOutputRequested()
        }
        Item { Layout.fillWidth: true }
        StudioBtn {
            visible: !root.reviewing
            text: qsTr("Save copy")
            enabledBtn: !WallpaperStudioService.busy && !root.showOutput && root.previewReady
            onClicked: WallpaperStudioService.saveCopy(root.previewPath)
        }
    }
    RowLayout {
        visible: !root.settingsOpen
        Layout.fillWidth: true
        StudioBtn {
            visible: !root.reviewing
            text: qsTr("Preview")
            primary: true
            enabledBtn: root.previewReady
            onClicked: root.reviewing = true
        }
        StudioBtn {
            visible: root.reviewing
            text: qsTr("Undo")
            onClicked: root.reviewing = false
        }
        StudioBtn {
            visible: root.reviewing
            text: qsTr("Keep · Apply")
            primary: true
            enabledBtn: !WallpaperStudioService.busy
            onClicked: {
                WallpaperStudioService.applyMatugen(root.previewPath, root.fitMode, root.outputTarget, root.targetWidth, root.targetHeight)
                root.reviewing = false
            }
        }
    }
    StudioBtn {
        visible: !root.fullscreen && !root.settingsOpen && WallpaperStudioService.applyRecord
            && !WallpaperStudioService.busy
            && (!WallpaperStudioService.applyRecord.wallpaperOk || WallpaperStudioService.applyRecord.matugenResult === "failed")
        text: qsTr("Retry wallpaper and palette")
        enabledBtn: !WallpaperStudioService.busy
        onClicked: WallpaperStudioService.retryApply()
    }

    RowLayout {
        visible: !root.fullscreen
        Layout.fillWidth: true
        StudioBtn { Layout.fillWidth: true; text: qsTr("Upscale"); active: actions.page === "upscale"; onClicked: actions.togglePage("upscale") }
        StudioBtn { Layout.fillWidth: true; text: qsTr("Batch"); active: actions.page === "batch"; onClicked: actions.togglePage("batch") }
        StudioBtn { Layout.fillWidth: true; text: qsTr("Compose"); active: actions.page === "compose"; onClicked: actions.togglePage("compose") }
        StudioBtn { Layout.fillWidth: true; text: qsTr("Tools"); active: actions.page === "folder"; onClicked: actions.togglePage("folder") }
    }
    StudioBtn { visible: !root.fullscreen; Layout.fillWidth: true; text: qsTr("Ash figure"); active: actions.page === "figure"; onClicked: actions.togglePage("figure") }
    StudioInspector {
        id: actions
        batchRunner: root.batchRunner
        visible: !root.fullscreen && Boolean(page)
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.minimumHeight: 112
    }
}
