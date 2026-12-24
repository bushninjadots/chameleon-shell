pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services

// StudioHeader — where the Studio is looking: the folder with its way up and its subfolders, where results go, search and sorting.
ColumnLayout {
    id: root
    property int shownCount: 0
    signal listRequested()
    readonly property var sorts: [{ key: "name", label: qsTr("Name") }, { key: "newest", label: qsTr("Newest") }, { key: "largest", label: qsTr("Largest") }, { key: "smallest", label: qsTr("Smallest") }]
    Layout.fillWidth: true
    spacing: 6

    component Label: Text { color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: Theme.sizeSm; textFormat: Text.PlainText }

    RowLayout {
        Layout.fillWidth: true
        spacing: 6
        StudioBtn {
            text: "↑"
            Accessible.name: qsTr("Folder above")
            enabledBtn: WallpaperStudioService.folder !== "/"
            onClicked: WallpaperStudioService.setFolder(WallpaperStudioService.folder.replace(/\/[^\/]*$/, "") || "/")
        }
        Label {
            Layout.fillWidth: true
            text: WallpaperStudioService.folder
            elide: Text.ElideMiddle
            color: Theme.text
            font.pixelSize: Theme.sizeMd; font.weight: Font.Bold
        }
        StudioBtn { text: qsTr("Open folder…"); onClicked: WallpaperStudioService.pickFolder(false) }
        StudioBtn { text: qsTr("Refresh"); enabledBtn: !WallpaperStudioService.scanning; onClicked: WallpaperStudioService.scan() }
        Rectangle { Layout.preferredWidth: 1; Layout.preferredHeight: 20; color: Theme.hairline }
        Label { text: qsTr("Save to") }
        Label { Layout.maximumWidth: 230; text: WallpaperStudioService.outputDir; elide: Text.ElideMiddle }
        StudioBtn { text: qsTr("Change"); enabledBtn: !WallpaperStudioService.busy; onClicked: WallpaperStudioService.pickFolder(true) }
    }

    ListView {
        id: subfolders
        visible: count > 0
        Layout.fillWidth: true
        Layout.preferredHeight: 28
        orientation: ListView.Horizontal
        spacing: 4
        clip: true
        model: WallpaperStudioService.subfolders
        Accessible.role: Accessible.List
        Accessible.name: qsTr("Folders in here")
        delegate: StudioBtn {
            required property string modelData
            text: modelData + "/"
            onClicked: WallpaperStudioService.setFolder(WallpaperStudioService.folder.replace(/\/$/, "") + "/" + modelData)
        }
        WheelHandler { orientation: Qt.Vertical; onWheel: event => subfolders.contentX = Math.max(0, Math.min(subfolders.contentWidth - subfolders.width, subfolders.contentX - event.angleDelta.y)) }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 6
        Label { text: qsTr("Images"); color: Theme.text; font.pixelSize: Theme.sizeLg; font.weight: Font.Bold }
        Label {
            text: WallpaperStudioService.searchText ? qsTr("%1 of %2").arg(root.shownCount).arg(WallpaperStudioService.files.length) : String(WallpaperStudioService.files.length)
            font.pixelSize: Theme.sizeMd
        }
        Label { Layout.fillWidth: true; text: qsTr("Double-click a picture to see it full screen"); elide: Text.ElideRight }
        Rectangle {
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
                clip: true
                color: Theme.text
                font.family: Theme.font
                font.pixelSize: Theme.sizeSm
                selectByMouse: true
                onTextEdited: WallpaperStudioService.searchText = text
                Binding on text { value: WallpaperStudioService.searchText }
                onAccepted: root.listRequested()
                Keys.onDownPressed: root.listRequested()
                Keys.onEscapePressed: { if (text) WallpaperStudioService.searchText = ""; else root.listRequested() }
                Accessible.name: qsTr("Search this folder")
                Label { anchors.verticalCenter: parent.verticalCenter; visible: !searchInput.text; text: qsTr("Search this folder"); color: Theme.textSecondary }
            }
        }
        StudioBtn {
            readonly property int at: Math.max(0, root.sorts.findIndex(s => s.key === WallpaperStudioService.sortMode))
            text: qsTr("Sort: %1").arg(root.sorts[at].label)
            onClicked: WallpaperStudioService.sortMode = root.sorts[(at + 1) % root.sorts.length].key
        }
        StudioBtn {
            text: "−"
            Accessible.name: qsTr("Smaller thumbnails")
            enabledBtn: WallpaperStudioService.thumbnailWidth > 120
            onClicked: WallpaperStudioService.thumbnailWidth = Math.max(120, WallpaperStudioService.thumbnailWidth - 40)
        }
        StudioBtn {
            text: "+"
            Accessible.name: qsTr("Larger thumbnails")
            enabledBtn: WallpaperStudioService.thumbnailWidth < 320
            onClicked: WallpaperStudioService.thumbnailWidth = Math.min(320, WallpaperStudioService.thumbnailWidth + 40)
        }
    }
}
