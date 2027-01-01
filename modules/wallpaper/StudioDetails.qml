pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Io
import qs.services
import "StudioViewer.js" as V

// StudioDetails — what the viewer knows about a picture: the file, and what the camera wrote into it.
Rectangle {
    id: root
    required property var viewer
    property var camera: ({})
    readonly property var rows: V.details(viewer.path, viewer.entry, viewer.imageW, viewer.imageH, camera)
    width: 320
    height: col.implicitHeight + 20
    radius: Theme.corner(4)
    color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.94)
    border.width: 1; border.color: Theme.outline

    Accessible.role: Accessible.Pane
    Accessible.name: qsTr("Picture details: %1").arg(rows.map(r => r.label + " " + r.value).join(", "))
    function read() {
        if (!visible || reader.running) return
        camera = {}
        reader.about = viewer.path
        reader.command = [WallpaperStudioService.toolDir + "/image-details.sh", viewer.path]
        reader.running = true
    }
    onVisibleChanged: read()
    Connections { target: root.viewer; function onPathChanged() { root.read() } }
    Process {
        id: reader
        property string about: ""
        stdout: StdioCollector {
            onStreamFinished: {
                if (reader.about !== root.viewer.path) return
                const found = {}
                for (const line of text.split("\n")) { const at = line.indexOf("\t"); if (at > 0) found[line.slice(0, at)] = line.slice(at + 1).trim() }
                root.camera = found
            }
        }
        onExited: if (about !== root.viewer.path) Qt.callLater(root.read)
    }
    MouseArea { anchors.fill: parent; onWheel: event => event.accepted = true }      // clicks here are not for the picture

    Column {
        id: col
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 10 }
        spacing: 6
        Repeater {
            model: root.rows
            Column {
                id: row
                required property var modelData
                width: col.width
                spacing: 1
                Text { text: row.modelData.label; color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: Theme.sizeRead }
                Text {
                    width: parent.width
                    text: row.modelData.value
                    wrapMode: Text.WrapAnywhere; maximumLineCount: 3; elide: Text.ElideRight; textFormat: Text.PlainText
                    color: Theme.text; font.family: Theme.font; font.features: Theme.fontFeatures; font.pixelSize: Theme.sizeMd
                }
            }
        }
        StudioBtn { text: qsTr("Show in folder"); onClicked: WallpaperStudioService.showInFolder(root.viewer.path) }
    }
}
