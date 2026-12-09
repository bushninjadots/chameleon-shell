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
    property var batchRunner
    property string fitMode: "Fit"
    property string outputTarget: "All outputs"
    property bool reviewing: false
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
    onVisibleChanged: if (!visible) reviewing = false

    spacing: 6
    Layout.fillWidth: true
    Layout.fillHeight: true

    Rectangle {
        Layout.fillWidth: true
        Layout.fillHeight: !root.settingsOpen
        Layout.preferredHeight: root.settingsOpen ? 112 : 0
        Layout.minimumHeight: root.settingsOpen ? 96 : 150
        color: Theme.surface
        border.color: Theme.hairline
        border.width: 1
        radius: 4
        clip: true

        Rectangle {
            width: Math.min(parent.width - 18, (parent.height - 18) * root.targetWidth / root.targetHeight)
            height: Math.min(parent.height - 18, (parent.width - 18) * root.targetHeight / root.targetWidth)
            anchors.centerIn: parent
            color: Theme.base
            border.color: Theme.textSecondary
            border.width: 2
            radius: 4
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
                sourceSize.width: 1000
                sourceSize.height: 1000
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
                font.pixelSize: Theme.sizeSm
            }
            Rectangle {
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: 18
                color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.86)
                Text {
                    anchors.centerIn: parent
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
        }
    }

    Text {
        Layout.fillWidth: true
        visible: !root.settingsOpen && Boolean(WallpaperStudioService.selectedEntry)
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
        text: root.previewPath ? root.previewPath.split("/").pop() : ""
        color: Theme.text
        font.family: Theme.font
        font.pixelSize: Theme.sizeMd
        font.weight: Font.Bold
        visible: Boolean(text)
    }

    RowLayout {
        visible: !root.settingsOpen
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
        visible: !root.settingsOpen
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        text: root.fitMode === "Fit" ? qsTr("Fit shows the whole image; empty space may remain.")
            : root.fitMode === "Fill" ? qsTr("Fill covers the monitor and crops the edges.")
            : qsTr("Backdrop keeps the full image over a darkened crop. Export adds the background blur.")
        color: Theme.textSecondary
        font.family: Theme.font
        font.pixelSize: Theme.sizeXs
    }

    RowLayout {
        visible: !root.settingsOpen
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

    RowLayout {
        Layout.fillWidth: true
        StudioBtn { Layout.fillWidth: true; text: qsTr("Upscale"); active: actions.page === "upscale"; onClicked: actions.togglePage("upscale") }
        StudioBtn { Layout.fillWidth: true; text: qsTr("Batch"); active: actions.page === "batch"; onClicked: actions.togglePage("batch") }
        StudioBtn { Layout.fillWidth: true; text: qsTr("Compose"); active: actions.page === "compose"; onClicked: actions.togglePage("compose") }
        StudioBtn { Layout.fillWidth: true; text: qsTr("Tools"); active: actions.page === "folder"; onClicked: actions.togglePage("folder") }
    }
    StudioInspector {
        id: actions
        batchRunner: root.batchRunner
        visible: Boolean(page)
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.minimumHeight: 112
    }
}
