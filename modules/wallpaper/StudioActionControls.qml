pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.wallpaper

ColumnLayout {
    id: root
    property string previewPath: ""
    property bool previewReady: false
    property bool showOutput: false
    property bool hasOutput: false
    readonly property bool inputFocused: inspector.inputFocused
    readonly property string activePage: inspector.page
    signal selectedImageRequested()
    signal lastOutputRequested()

    spacing: 7
    Layout.fillWidth: true
    Layout.fillHeight: true

    RowLayout {
        visible: root.hasOutput
        Layout.fillWidth: true
        StudioBtn {
            text: qsTr("Selected image")
            active: !root.showOutput
            onClicked: root.selectedImageRequested()
        }
        StudioBtn {
            text: qsTr("Last result")
            active: root.showOutput
            onClicked: root.lastOutputRequested()
        }
    }

    StudioFitControl { id: framing }

    RowLayout {
        Layout.fillWidth: true
        StudioBtn {
            text: qsTr("Save copy")
            enabledBtn: !WallpaperStudioService.busy && !root.showOutput && root.previewReady
            onClicked: WallpaperStudioService.saveCopy(root.previewPath)
        }
        StudioBtn {
            text: qsTr("Apply wallpaper")
            primary: true
            enabledBtn: !WallpaperStudioService.busy && root.previewReady
            onClicked: WallpaperStudioService.applyMatugen(root.previewPath, framing.fitMode)
        }
    }

    RowLayout {
        Layout.fillWidth: true
        StudioBtn { Layout.fillWidth: true; text: qsTr("Upscale"); active: inspector.page === "upscale"; onClicked: inspector.togglePage("upscale") }
        StudioBtn { Layout.fillWidth: true; text: qsTr("Compose"); active: inspector.page === "compose"; onClicked: inspector.togglePage("compose") }
        StudioBtn { Layout.fillWidth: true; text: qsTr("Tools"); active: inspector.page === "folder"; onClicked: inspector.togglePage("folder") }
    }

    StudioInspector {
        id: inspector
        visible: Boolean(page)
        Layout.fillWidth: true
        Layout.fillHeight: true
    }
    Item { Layout.fillHeight: true; visible: !inspector.visible }
}
