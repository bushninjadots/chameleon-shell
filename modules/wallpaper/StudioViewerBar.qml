pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components
import "StudioViewer.js" as V

// StudioViewerBar — the viewer's controls: what you are looking at on top, the buttons and the folder's other pictures below.
Item {
    id: root
    required property var viewer
    readonly property bool hovered: topHover.hovered || bottomHover.hovered || pill.fresh      // a message stays until it was read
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
            anchors { left: parent.left; leftMargin: 12; right: legend.visible ? legend.left : keysBtn.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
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
        KeyHints {
            id: legend
            visible: root.width > 1100
            anchors { right: keysBtn.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
            hints: [{ k: "← →", t: qsTr("other pictures") }, { k: qsTr("Scroll"), t: qsTr("zoom") }, { k: "Esc", t: qsTr("back") }]
        }
        StudioBtn {
            id: keysBtn
            anchors { right: closeBtn.left; rightMargin: 6; verticalCenter: parent.verticalCenter }
            text: qsTr("All keys")
            hint: qsTr("Or press ?")
            onClicked: root.viewer.teaching = true
        }
        StudioBtn {
            id: closeBtn
            anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
            text: qsTr("Close")
            hint: qsTr("Escape does the same")
            onClicked: WallpaperStudioService.closeViewer()
        }
    }

    // a result ("Copied …") for a moment, or the question before a change
    Rectangle {
        id: pill
        property bool fresh: false
        property bool undoable: false        // the message is about the wallpaper that was just set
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
            StudioBtn {
                readonly property var record: WallpaperStudioService.applyRecord
                visible: !pill.asking && pill.undoable && !WallpaperStudioService.busy && Boolean(record && record.wallpaperOk && record.previous)
                text: qsTr("Put the old one back")
                onClicked: WallpaperStudioService.undoApply()
            }
            StudioBtn { visible: pill.asking; text: qsTr("Cancel"); onClicked: root.viewer.asking = "" }
        }
        Connections {
            target: WallpaperStudioService
            function onStatusLineChanged() { if (root.viewer.visible && !WallpaperStudioService.scanning) { pill.undoable = WallpaperStudioService.applyRecord !== pill.record; pill.record = WallpaperStudioService.applyRecord; pill.fresh = true; fade.restart(); root.viewer.wake() } }
        }
        property var record: null
        Timer { id: fade; interval: pill.undoable ? 8000 : 3500; onTriggered: pill.fresh = false }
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
            spacing: 16
            component Group: Row { spacing: 4 }
            Group {
                StudioBtn { text: "‹"; Accessible.name: qsTr("Previous picture"); hint: qsTr("Previous picture (←)"); enabledBtn: root.viewer.model.length > 1; onClicked: root.viewer.moved(-1) }
                StudioBtn { text: "›"; Accessible.name: qsTr("Next picture"); hint: qsTr("Next picture (→)"); enabledBtn: root.viewer.model.length > 1; onClicked: root.viewer.moved(1) }
                StudioBtn { text: root.viewer.playing ? qsTr("Stop slideshow") : qsTr("Slideshow"); hint: qsTr("Shows the next picture every 5 seconds (S)"); active: root.viewer.playing; enabledBtn: root.viewer.model.length > 1; onClicked: root.viewer.playing = !root.viewer.playing }
            }
            Group {
                StudioBtn { text: "−"; Accessible.name: qsTr("Zoom out"); hint: qsTr("Zoom out (−)"); onClicked: root.viewer.zoomBy(1 / 1.25) }
                StudioBtn { width: 48; text: Math.round(root.viewer.scaling * root.viewer.dpr * 100) + "%"; Accessible.name: qsTr("Zoom %1. Show the real size").arg(text); hint: qsTr("Show it at its real size (1)"); onClicked: root.viewer.realSize(0, 0) }
                StudioBtn { text: "+"; Accessible.name: qsTr("Zoom in"); hint: qsTr("Zoom in (+)"); onClicked: root.viewer.zoomBy(1.25) }
                StudioBtn { text: qsTr("Whole picture"); hint: qsTr("Fit all of it on the screen (0)"); active: root.viewer.fitted; onClicked: root.viewer.whole() }
            }
            Group {
                StudioBtn { text: qsTr("Rotate"); hint: qsTr("Turn it a quarter to the right (R)"); onClicked: root.viewer.rotate(90) }
                StudioBtn { text: qsTr("Mirror"); hint: qsTr("Swap left and right (H)"); active: root.viewer.flipped; onClicked: root.viewer.mirror() }
                StudioBtn { text: qsTr("Crop"); hint: qsTr("Keep only a part of it, saved as a new picture (X)"); enabledBtn: root.viewer.status === Image.Ready && !root.viewer.animated && !WallpaperStudioService.busy; onClicked: root.viewer.crop() }
                StudioBtn { visible: root.viewer.edited; primary: true; text: qsTr("Save as new picture"); hint: qsTr("Goes to the results folder. The original stays as it is."); enabledBtn: !WallpaperStudioService.busy; onClicked: root.viewer.saveEdit(null) }
            }
            Group {
                StudioBtn { visible: root.viewer.origin !== ""; text: qsTr("Before and after"); hint: qsTr("Compare the upscaled picture with the original (B)"); active: root.viewer.comparing; onClicked: root.viewer.compare() }
                StudioBtn { text: qsTr("Details"); hint: qsTr("Size, camera and where it is saved (I)"); active: root.viewer.informing; onClicked: root.viewer.informing = !root.viewer.informing }
                StudioBtn { text: qsTr("Copy"); Accessible.name: qsTr("Copy the picture"); hint: qsTr("Copy it, to paste somewhere else (C)"); onClicked: WallpaperStudioService.copyImage(root.viewer.path) }
                StudioBtn { text: qsTr("Trash"); Accessible.name: qsTr("Move to trash"); hint: qsTr("Asks first (Delete)"); onClicked: root.viewer.asking = "trash" }
            }
            StudioBtn { primary: !root.viewer.edited; text: qsTr("Set as wallpaper"); hint: root.viewer.edited ? qsTr("Save the change first, then set the new picture") : qsTr("Asks first (W)"); enabledBtn: root.viewer.status === Image.Ready && !root.viewer.edited && !WallpaperStudioService.busy; onClicked: root.viewer.asking = "wallpaper" }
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
