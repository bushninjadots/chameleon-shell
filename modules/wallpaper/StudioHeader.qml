pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// StudioHeader — where the Studio is looking: the folder with its way up and its subfolders, where results go, search and sorting.
ColumnLayout {
    id: root
    property int shownCount: 0
    signal listRequested()
    readonly property var sorts: [{ key: "name", label: qsTr("Name") }, { key: "newest", label: qsTr("Newest") }, { key: "largest", label: qsTr("Largest") }, { key: "smallest", label: qsTr("Smallest") }]
    Layout.fillWidth: true
    spacing: 6

    component Label: Text { color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: Theme.sizeRead; textFormat: Text.PlainText }

    RowLayout {
        Layout.fillWidth: true
        spacing: 6
        StudioBtn {
            text: "↑"
            Accessible.name: qsTr("Folder above")
            hint: qsTr("Go to the folder above")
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
        StudioBtn { text: qsTr("Open folder…"); hint: qsTr("You can also drop a folder or a picture on this window"); onClicked: WallpaperStudioService.pickFolder(false) }
        StudioBtn { text: qsTr("Refresh"); hint: qsTr("Read the folder again"); enabledBtn: !WallpaperStudioService.scanning; onClicked: WallpaperStudioService.scan() }
        Rectangle { Layout.preferredWidth: 1; Layout.preferredHeight: 20; color: Theme.hairline }
        Label { text: qsTr("Results go to") }
        Label { Layout.maximumWidth: 230; text: WallpaperStudioService.outputDir.replace(WallpaperStudioService.home, "~"); elide: Text.ElideMiddle }
        StudioBtn { text: qsTr("Change"); hint: qsTr("Choose where copies, crops, upscales and collages are saved"); enabledBtn: !WallpaperStudioService.busy; onClicked: WallpaperStudioService.pickFolder(true) }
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
        Label { text: qsTr("Pictures"); color: Theme.text; font.pixelSize: Theme.sizeLg; font.weight: Font.Bold }
        Label {
            text: WallpaperStudioService.searchText ? qsTr("%1 of %2").arg(root.shownCount).arg(WallpaperStudioService.files.length) : String(WallpaperStudioService.files.length)
            font.pixelSize: Theme.sizeMd
        }
        Label { Layout.fillWidth: true; Layout.leftMargin: 6; text: WallpaperStudioService.files.length ? qsTr("Double-click a picture to see it full screen") : ""; elide: Text.ElideRight }
        Rectangle {
            Layout.preferredWidth: 210
            Layout.preferredHeight: 28
            color: Theme.surface
            border.width: 1
            border.color: searchInput.activeFocus ? Theme.signal : Theme.outline
            radius: Theme.corner(3)
            TextInput {
                id: searchInput
                anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                verticalAlignment: TextInput.AlignVCenter
                clip: true
                color: Theme.text
                font.family: Theme.font
                font.pixelSize: Theme.sizeRead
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
        Label { text: qsTr("Sort by") }
        ChameleonSelect {
            implicitWidth: 104; implicitHeight: 28
            model: root.sorts
            textRole: "label"
            currentIndex: Math.max(0, root.sorts.findIndex(s => s.key === WallpaperStudioService.sortMode))
            onActivated: row => WallpaperStudioService.sortMode = root.sorts[row].key
            Accessible.name: qsTr("Sort by")
        }
        StudioBtn {
            text: "−"
            Accessible.name: qsTr("Smaller thumbnails"); hint: Accessible.name
            enabledBtn: WallpaperStudioService.thumbnailWidth > 120
            onClicked: WallpaperStudioService.thumbnailWidth = Math.max(120, WallpaperStudioService.thumbnailWidth - 40)
        }
        StudioBtn {
            text: "+"
            Accessible.name: qsTr("Larger thumbnails"); hint: Accessible.name
            enabledBtn: WallpaperStudioService.thumbnailWidth < 320
            onClicked: WallpaperStudioService.thumbnailWidth = Math.min(320, WallpaperStudioService.thumbnailWidth + 40)
        }
    }
}
