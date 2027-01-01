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
    property alias dropping: actions.dropping
    property var batchRunner
    readonly property var desk: WallpaperStudioService.desk
    readonly property string fitMode: desk.fitMode
    property string outputTarget: "All outputs"
    property bool reviewing: false
    property real room: 1000                 // the window height; in a short one the explanations give way to the buttons
    readonly property bool compact: room < (outputNames.length > 2 ? 740 : 640)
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
    signal viewRequested()
    onVisibleChanged: if (!visible) reviewing = false
    onPreviewPathChanged: reviewing = false
    readonly property string applyLabel: qsTr("%1 · %2").arg(fitMode).arg(outputTarget === "All outputs" ? qsTr("all screens") : outputTarget)
    function apply() { WallpaperStudioService.applyMatugen(previewPath, fitMode, outputTarget, targetWidth, targetHeight); reviewing = false }

    spacing: 6
    Layout.fillWidth: true
    Layout.fillHeight: true

    Rectangle {
        visible: actions.page !== "compose"      // the collage has a preview of its own
        Layout.fillWidth: true
        Layout.fillHeight: !root.settingsOpen
        Layout.preferredHeight: root.settingsOpen ? 112 : 0
        Layout.minimumHeight: root.settingsOpen ? 96 : root.compact ? 84 : 150
        color: Theme.surface
        border.color: Theme.outline
        border.width: 1
        radius: Theme.corner(4)
        clip: true

        Rectangle {
            width: Math.min(parent.width - 18, (parent.height - 18) * root.targetWidth / root.targetHeight)
            height: Math.min(parent.height - 18, (parent.width - 18) * root.targetHeight / root.targetWidth)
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
                autoTransform: true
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
                source: root.visible && root.previewPath ? WallpaperStudioService.imageUrl(root.previewPath)
                    + (root.showOutput && WallpaperStudioService.lastOutput ? "?r=" + WallpaperStudioService.outputRev : "") : ""
                sourceSize: Qt.size(1000, 1000)
                autoTransform: true
                fillMode: root.fitMode === "Fill" ? Image.PreserveAspectCrop : Image.PreserveAspectFit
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
                font.pixelSize: Theme.sizeRead
            }
            Rectangle {
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 1 }
                height: 18
                color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.86)
                Text {
                    anchors.centerIn: parent
                    textFormat: Text.PlainText
                    text: root.compact ? root.targetWidth + " × " + root.targetHeight : qsTr("On your screen (%1 × %2)").arg(root.targetWidth).arg(root.targetHeight)
                    color: Theme.textSecondary
                    font.family: Theme.font
                    font.features: Theme.fontFeatures
                    font.pixelSize: Theme.sizeRead
                }
            }
            Text {
                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: 6 }
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                visible: !root.previewPath
                text: qsTr("Click a picture to see it here")
                color: Theme.textSecondary
                font.family: Theme.font
                font.pixelSize: Theme.sizeRead
            }
            Rectangle {
                anchors { left: parent.left; right: parent.right; top: parent.top }
                height: 27
                visible: root.reviewing
                color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.94)
                Text {
                    anchors.centerIn: parent
                    text: qsTr("It will look like this")
                    color: Theme.signal
                    font.family: Theme.font
                    font.pixelSize: Theme.sizeRead
                    font.weight: Font.Bold
                }
            }
            MouseArea {
                anchors.fill: parent
                enabled: Boolean(root.previewPath)
                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                onDoubleClicked: root.viewRequested()
            }
            Rectangle {   // last, so the size strip and the image never paint over the frame
                anchors.fill: parent
                color: "transparent"; radius: parent.radius
                border.width: 2; border.color: Theme.textSecondary
                Accessible.ignored: true
            }
        }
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
        visible: Boolean(text) && actions.page !== "compose"
    }
    Text {
        Layout.fillWidth: true
        visible: !root.settingsOpen && !root.compact && (WallpaperStudioService.selectedEntry?.w ?? 0) > 0
        text: WallpaperStudioService.selectedEntry
            ? qsTr("Picture size: %1 × %2").arg(WallpaperStudioService.selectedEntry.w).arg(WallpaperStudioService.selectedEntry.h) : ""
        color: Theme.textSecondary
        font.family: Theme.font
        font.features: Theme.fontFeatures
        font.pixelSize: Theme.sizeRead
    }

    StudioChoice {
        visible: !root.settingsOpen
        label: root.compact ? "" : qsTr("How it fills the screen")
        options: [ { k: "Fit", t: qsTr("Whole picture") }, { k: "Fill", t: qsTr("Fill") }, { k: "Backdrop", t: qsTr("Backdrop") } ]
        current: root.fitMode
        enabledChoice: !root.reviewing
        onPicked: key => root.desk.fitMode = key
    }
    StudioNote {
        visible: !root.settingsOpen && !root.compact
        text: root.fitMode === "Fit" ? qsTr("Nothing is cut off. Empty space may stay at the sides.")
            : root.fitMode === "Fill" ? qsTr("No empty space. The edges may be cut off.")
            : qsTr("The whole picture, with a blurred copy of it behind.")
    }
    StudioChoice {
        visible: !root.settingsOpen && root.outputNames.length > 2
        label: root.compact ? "" : qsTr("Which screen")
        options: root.outputNames.map(n => ({ k: n, t: n === "All outputs" ? qsTr("All") : n }))
        current: root.outputTarget
        enabledChoice: !root.reviewing
        onPicked: key => root.outputTarget = key
    }

    RowLayout {
        visible: !root.settingsOpen && root.hasOutput
        Layout.fillWidth: true
        spacing: 4
        StudioBtn { Layout.fillWidth: true; text: qsTr("Selected picture"); active: !root.showOutput; onClicked: root.selectedImageRequested() }
        StudioBtn { Layout.fillWidth: true; text: qsTr("Last result"); hint: qsTr("The last picture you made here"); active: root.showOutput; onClicked: root.lastOutputRequested() }
    }
    RowLayout {
        visible: !root.settingsOpen && !root.reviewing
        Layout.fillWidth: true
        spacing: 4
        StudioBtn {
            Layout.fillWidth: true
            text: qsTr("View full screen")
            hint: qsTr("Or double-click a picture. Rotate, crop and details are in there too.")
            enabledBtn: Boolean(root.previewPath)
            onClicked: root.viewRequested()
        }
        StudioBtn {
            Layout.fillWidth: true
            text: qsTr("Save a copy")
            hint: qsTr("Copies the picture to the results folder")
            enabledBtn: !WallpaperStudioService.busy && !root.showOutput && root.previewReady
            onClicked: WallpaperStudioService.saveCopy(root.previewPath)
        }
    }
    RowLayout {
        visible: !root.settingsOpen
        Layout.fillWidth: true
        StudioBtn {
            visible: !root.reviewing
            text: qsTr("Set as wallpaper")
            Layout.fillWidth: true
            primary: true
            enabledBtn: root.previewReady
            onClicked: root.reviewing = true
        }
        StudioBtn {
            visible: root.reviewing
            text: qsTr("Cancel")
            onClicked: root.reviewing = false
        }
        StudioBtn {
            visible: root.reviewing
            text: qsTr("Set wallpaper")
            Layout.fillWidth: true
            primary: true
            enabledBtn: !WallpaperStudioService.busy
            onClicked: root.apply()
        }
    }
    StudioBtn {
        readonly property var record: WallpaperStudioService.applyRecord
        visible: !root.settingsOpen && !root.reviewing && Boolean(record && record.wallpaperOk && record.previous)
        Layout.fillWidth: true
        text: qsTr("Put the old wallpaper back")
        enabledBtn: !WallpaperStudioService.busy
        onClicked: WallpaperStudioService.undoApply()
    }
    StudioBtn {
        visible: !root.settingsOpen && WallpaperStudioService.applyRecord
            && !WallpaperStudioService.busy
            && (!WallpaperStudioService.applyRecord.wallpaperOk || WallpaperStudioService.applyRecord.matugenResult === "failed")
        text: qsTr("Try again")
        enabledBtn: !WallpaperStudioService.busy
        onClicked: WallpaperStudioService.retryApply()
    }

    Rectangle { visible: !root.settingsOpen; Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.hairline }
    GridLayout {
        Layout.fillWidth: true
        columns: 3; columnSpacing: 4; rowSpacing: 4
        uniformCellWidths: true
        Repeater {
            model: [
                { k: "upscale", t: qsTr("Upscale"), h: qsTr("Make a small picture larger and sharper") },
                { k: "compose", t: qsTr("Collage"), h: qsTr("Join 2 to 6 pictures into one wallpaper") },
                { k: "batch", t: qsTr("Several"), h: qsTr("Copy or upscale several pictures at once") },
                { k: "folder", t: qsTr("Folder"), h: qsTr("Pick out the pictures that are large enough") },
                { k: "download", t: qsTr("Download"), h: qsTr("Get pictures from a Pinterest link") },
                { k: "figure", t: qsTr("Ash figure"), h: qsTr("Turn a picture into the figure in the ash") } ]
            StudioBtn {
                required property var modelData
                Layout.fillWidth: true
                text: modelData.t; hint: modelData.h
                active: actions.page === modelData.k
                onClicked: actions.togglePage(modelData.k)
            }
        }
    }
    StudioInspector {
        id: actions
        batchRunner: root.batchRunner
        onResultRequested: { root.lastOutputRequested(); root.viewRequested() }
        visible: Boolean(page)
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.minimumHeight: 112
    }
}
