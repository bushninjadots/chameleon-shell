pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "StudioViewer.js" as V

// StudioViewerBar — the viewer's controls: what you are looking at on top, the buttons and the folder's other pictures below.
Item {
    id: root
    required property var viewer
    readonly property bool hovered: topHover.hovered || bottomHover.hovered
    readonly property var entry: viewer.entry
    readonly property color sheet: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.9)
    opacity: viewer.chrome ? 1 : 0
    visible: opacity > 0
    Behavior on opacity { NumberAnimation { duration: Theme.animMs(180); easing.type: Easing.OutCubic } }

    Rectangle {
        id: head
        anchors { left: parent.left; right: parent.right; top: parent.top }
        height: 44
        color: root.sheet
        HoverHandler { id: topHover }
        Column {
            anchors { left: parent.left; leftMargin: 12; right: closeBtn.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
            spacing: 2
            Text {
                width: parent.width
                text: root.viewer.path.split("/").pop()
                elide: Text.ElideMiddle; textFormat: Text.PlainText
                color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.sizeLg; font.weight: Font.Bold
            }
            Text {
                width: parent.width
                text: [root.viewer.row >= 0 ? qsTr("%1 of %2").arg(root.viewer.row + 1).arg(root.viewer.model.length) : "",
                    root.viewer.imageW > 0 ? Math.round(root.viewer.imageW) + " × " + Math.round(root.viewer.imageH) : "",
                    root.entry ? V.sizeText(root.entry.size) : "",
                    root.entry && root.entry.mtime ? Qt.formatDateTime(new Date(root.entry.mtime), "d MMM yyyy, HH:mm") : ""].filter(t => t).join("  ·  ")
                elide: Text.ElideRight; textFormat: Text.PlainText
                color: Theme.textSecondary; font.family: Theme.font; font.features: Theme.fontFeatures; font.pixelSize: Theme.sizeSm
            }
        }
        StudioBtn {
            id: closeBtn
            anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
            text: qsTr("Close")
            Accessible.description: qsTr("Escape does the same")
            onClicked: WallpaperStudioService.closeViewer()
        }
    }

    // a result ("Copied …") for a moment, or the question before a change
    Rectangle {
        id: pill
        property bool fresh: false
        readonly property bool asking: root.viewer.asking !== ""
        anchors { horizontalCenter: parent.horizontalCenter; bottom: foot.top; bottomMargin: 12 }
        visible: asking || fresh
        width: Math.min(root.width - 24, line.implicitWidth + 24)
        height: line.implicitHeight + 12
        radius: Theme.corner(4)
        color: Theme.base
        border.width: 1; border.color: asking ? Theme.signal : Theme.hairline
        Row {
            id: line
            anchors.centerIn: parent
            spacing: 8
            Text {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth, root.width - 240)
                elide: Text.ElideMiddle; textFormat: Text.PlainText
                text: root.viewer.asking === "trash" ? qsTr("Move this picture to the trash?")
                    : root.viewer.asking === "wallpaper" ? qsTr("Set as wallpaper? %1").arg(root.viewer.applyLabel)
                    : (WallpaperStudioService.statusError ? "[!] " : "") + WallpaperStudioService.statusLine
                color: !pill.asking && WallpaperStudioService.statusError ? Theme.warning : Theme.text
                font.family: Theme.font; font.pixelSize: Theme.sizeMd
            }
            StudioBtn { visible: pill.asking; primary: true; text: root.viewer.asking === "trash" ? qsTr("Move to trash") : qsTr("Set wallpaper"); enabledBtn: root.viewer.asking === "trash" || !WallpaperStudioService.busy; onClicked: root.viewer.answer() }
            StudioBtn { visible: pill.asking; text: qsTr("Cancel"); onClicked: root.viewer.asking = "" }
        }
        Connections {
            target: WallpaperStudioService
            function onStatusLineChanged() { if (root.viewer.visible && !WallpaperStudioService.scanning) { pill.fresh = true; fade.restart(); root.viewer.wake() } }
        }
        Timer { id: fade; interval: 3500; onTriggered: pill.fresh = false }
    }

    Rectangle {
        id: foot
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: buttons.height + 16 + (strip.visible ? strip.height + 8 : 0)
        color: root.sheet
        HoverHandler { id: bottomHover }
        Flow {
            id: buttons
            anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: 8 }
            width: Math.min(parent.width - 24, wanted)
            readonly property real wanted: { let w = 0; for (const c of children) if (c.visible) w += c.width + spacing; return Math.ceil(w) }
            spacing: 4
            StudioBtn { text: "‹"; Accessible.name: qsTr("Previous image"); enabledBtn: root.viewer.model.length > 1; onClicked: root.viewer.moved(-1) }
            StudioBtn { text: "›"; Accessible.name: qsTr("Next image"); enabledBtn: root.viewer.model.length > 1; onClicked: root.viewer.moved(1) }
            StudioBtn { text: root.viewer.playing ? qsTr("Stop slideshow") : qsTr("Slideshow"); active: root.viewer.playing; enabledBtn: root.viewer.model.length > 1; onClicked: root.viewer.playing = !root.viewer.playing }
            StudioBtn { text: "−"; Accessible.name: qsTr("Zoom out"); onClicked: root.viewer.zoomBy(1 / 1.25) }
            StudioBtn { width: 48; text: Math.round(root.viewer.scaling * root.viewer.dpr * 100) + "%"; Accessible.name: qsTr("Zoom %1. Show the real size").arg(text); onClicked: root.viewer.realSize(0, 0) }
            StudioBtn { text: "+"; Accessible.name: qsTr("Zoom in"); onClicked: root.viewer.zoomBy(1.25) }
            StudioBtn { text: qsTr("Whole picture"); active: root.viewer.fitted; onClicked: root.viewer.whole() }
            StudioBtn { text: qsTr("Rotate"); Accessible.description: qsTr("Turns the view, not the file"); onClicked: root.viewer.rotate(90) }
            StudioBtn { text: qsTr("Copy"); Accessible.name: qsTr("Copy the picture"); onClicked: WallpaperStudioService.copyImage(root.viewer.path) }
            StudioBtn { text: qsTr("Set as wallpaper"); enabledBtn: root.viewer.status === Image.Ready && !WallpaperStudioService.busy; onClicked: root.viewer.asking = "wallpaper" }
            StudioBtn { text: qsTr("Trash"); Accessible.name: qsTr("Move to trash"); onClicked: root.viewer.asking = "trash" }
        }
        ListView {
            id: strip
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: 12; rightMargin: 12; bottomMargin: 8 }
            height: 52
            visible: count > 1 && root.height > 420
            orientation: ListView.Horizontal
            spacing: 4
            clip: true
            model: root.viewer.model
            currentIndex: root.viewer.row
            highlightMoveDuration: Theme.animMs(180)
            preferredHighlightBegin: width / 2 - 40; preferredHighlightEnd: width / 2 + 40
            highlightRangeMode: ListView.ApplyRange
            Accessible.role: Accessible.List
            Accessible.name: qsTr("Folder images")
            delegate: Rectangle {
                id: cell
                required property int index
                required property var modelData
                readonly property bool current: index === root.viewer.row
                width: 80; height: strip.height
                radius: Theme.corner(3)
                color: Theme.surface
                border.width: current ? 2 : 1
                border.color: current ? Theme.signal : cellMouse.containsMouse ? Theme.textSecondary : Theme.hairline
                Accessible.role: Accessible.Button
                Accessible.name: modelData.name
                Accessible.onPressAction: root.viewer.picked(index)
                StudioThumb { anchors { fill: parent; margins: 2 } entry: cell.modelData; opacity: cell.current || cellMouse.containsMouse ? 1 : 0.6 }
                MouseArea { id: cellMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.viewer.picked(cell.index) }
            }
            WheelHandler { orientation: Qt.Vertical; onWheel: event => strip.contentX = Math.max(0, Math.min(strip.contentWidth - strip.width, strip.contentX - event.angleDelta.y)) }
        }
    }
}
