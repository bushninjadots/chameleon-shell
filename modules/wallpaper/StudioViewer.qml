pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "StudioViewer.js" as V

// StudioViewer — one picture as large and sharp as the screen allows, over the whole Studio window. It first loads at screen
// size (quick, and the neighbours are loaded ahead), then in full once you zoom past that. Wheel zooms at the pointer, drag
// moves, double-click switches between the whole picture and its real size; the controls hide while the pointer rests.
FocusScope {
    id: root
    property string path: ""
    property var entry: null                 // the file's row from the folder scan, or null for a result outside it
    property var model: []
    property int revision: 0
    property string applyLabel: ""           // where and how "Set as wallpaper" puts it
    property bool playing: false             // slideshow
    property real cropShape: 16 / 9          // the screen's width / height, one of the crop shapes
    property bool flipped: false
    property bool cropping: false
    property bool teaching: false            // the sheet with all keys is open
    property bool informing: false           // the details are open
    readonly property string origin: WallpaperStudioService.desk.origins[path] || ""     // the picture this one was upscaled from
    property bool comparing: false
    readonly property bool edited: turn !== 0 || flipped
    readonly property int margin: cropping ? 64 : 0
    property string asking: ""               // "" | "wallpaper" | "trash": waiting for Enter
    signal moved(int delta)
    signal picked(int row)
    signal applied()
    signal fullscreenToggled()

    readonly property int row: model.findIndex(f => f.path === path)
    readonly property real dpr: Math.max(1, Screen.devicePixelRatio)
    readonly property bool svg: /\.svgz?$/i.test(path)
    readonly property bool animated: entry !== null && entry.animated === true
    readonly property string url: path ? WallpaperStudioService.imageUrl(path) + "?v=" + (entry && entry.mtime || 0) + "." + revision : ""
    readonly property var shown: animated ? film.item : base
    readonly property int status: shown ? shown.status : Image.Null
    // the picture's own size; until the scan has read it, the loaded one stands in
    readonly property real imageW: entry && entry.w > 0 ? entry.w : loadedW
    readonly property real imageH: entry && entry.h > 0 ? entry.h : loadedH
    property real loadedW: 0
    property real loadedH: 0
    function measure() { if (status === Image.Error) { loadedW = 0; loadedH = 0 } else if (status === Image.Ready) { loadedW = shown.implicitWidth; loadedH = shown.implicitHeight } }
    property int turn: 0
    readonly property bool sideways: turn % 180 !== 0
    readonly property real fit: V.fitScale(imageW, imageH, sideways, width - margin * 2, height - margin * 2, dpr, svg)
    property bool fitted: true
    property real zoomed: 1                  // the scale once it is not fitted
    readonly property real scaling: fitted ? fit : zoomed
    property real panX: 0
    property real panY: 0
    readonly property real drawnW: (sideways ? imageH : imageW) * scaling
    readonly property real drawnH: (sideways ? imageW : imageH) * scaling
    property bool awake: true                // the controls are showing
    readonly property bool chrome: !cropping && (awake || asking !== "" || bar.hovered || status === Image.Error)

    function wake() { awake = true; rest.restart() }
    function whole() { fitted = true; panX = 0; panY = 0 }
    function zoomTo(scale, x, y) {
        const from = scaling, to = V.clampScale(scale, fit)
        zoomed = to
        fitted = false
        panX = V.clampPan(V.panForZoom(panX, x, from, to), drawnW, width)
        panY = V.clampPan(V.panForZoom(panY, y, from, to), drawnH, height)
    }
    function zoomBy(factor) { zoomTo(scaling * factor, 0, 0) }
    function realSize(x, y) { zoomTo(1 / dpr, x, y) }
    function toggleSize(x, y) {
        if (!fitted) whole()
        else if (Math.abs(fit * dpr - 1) < 0.02) zoomTo(2 / dpr, x, y)
        else realSize(x, y)
    }
    function rotate(by) { comparing = false; turn = (turn + (flipped ? -by : by) + 360) % 360; whole() }
    function mirror() { comparing = false; flipped = !flipped; whole() }
    function compare() { if (origin && !animated) { turn = 0; flipped = false; comparing = !comparing } }
    function crop() { if (status === Image.Ready && !animated && !WallpaperStudioService.busy) { comparing = false; informing = false; whole(); cropping = true } }
    // the picture as it stands: turned first, then mirrored, then cropped (tools/image-edit.sh does the same)
    function saveEdit(area) { WallpaperStudioService.desk.saveEdit(path, turn, flipped, area); cropping = false }
    function pan(dx, dy) { panX = V.clampPan(panX + dx, drawnW, width); panY = V.clampPan(panY + dy, drawnH, height) }
    function answer() {
        const what = asking
        asking = ""
        if (what === "wallpaper") applied()
        else if (what === "trash") WallpaperStudioService.trashImage(path)
    }
    function back() { if (teaching) teaching = false; else if (cropping) cropping = false; else if (asking) asking = ""; else if (informing) informing = false; else WallpaperStudioService.closeViewer() }

    onPathChanged: { turn = 0; flipped = false; cropping = false; comparing = false; asking = ""; whole() }
    onUrlChanged: Qt.callLater(measure)
    onStatusChanged: Qt.callLater(measure)
    onWidthChanged: if (!fitted) pan(0, 0)
    onHeightChanged: if (!fitted) pan(0, 0)
    onVisibleChanged: if (visible) { whole(); wake(); forceActiveFocus(); if (WallpaperStudioService.desk.compareNext) { WallpaperStudioService.desk.compareNext = false; compare() } } else { playing = false; asking = ""; cropping = false; comparing = false; informing = false; teaching = false }
    Component.onCompleted: if (visible) { wake(); forceActiveFocus() }

    Accessible.role: Accessible.Graphic
    Accessible.name: path.split("/").pop()
    Keys.onEscapePressed: back()
    Keys.onPressed: event => {
        wake()
        if (teaching) { teaching = false; event.accepted = true; return }
        if (cropping) {                      // the crop has its own keys; browsing would lose it
            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) cropper.save()
            event.accepted = true
            return
        }
        switch (event.key) {
        case Qt.Key_Return:
        case Qt.Key_Enter: if (asking) answer(); else WallpaperStudioService.closeViewer(); break
        case Qt.Key_Left:
        case Qt.Key_Up:
        case Qt.Key_PageUp:
        case Qt.Key_Backspace: moved(-1); break
        case Qt.Key_Right:
        case Qt.Key_Down:
        case Qt.Key_PageDown:
        case Qt.Key_Space: moved(1); break
        case Qt.Key_Home: picked(0); break
        case Qt.Key_End: picked(model.length - 1); break
        case Qt.Key_Plus:
        case Qt.Key_Equal: zoomBy(1.25); break
        case Qt.Key_Minus: zoomBy(1 / 1.25); break
        case Qt.Key_0: whole(); break
        case Qt.Key_1: realSize(0, 0); break
        case Qt.Key_R: rotate(event.modifiers & Qt.ShiftModifier ? -90 : 90); break
        case Qt.Key_H: mirror(); break
        case Qt.Key_X: crop(); break
        case Qt.Key_B: compare(); break
        case Qt.Key_Question:
        case Qt.Key_F1: teaching = true; break
        case Qt.Key_I: informing = !informing; break
        case Qt.Key_F: fullscreenToggled(); break
        case Qt.Key_S: playing = !playing; break
        case Qt.Key_C: WallpaperStudioService.copyImage(path); break
        case Qt.Key_W: if (status === Image.Ready && !edited) asking = "wallpaper"; break
        case Qt.Key_Delete: asking = "trash"; break
        default: return
        }
        event.accepted = true
    }

    Timer { id: rest; interval: 2500; onTriggered: root.awake = false }
    Timer { interval: 5000; repeat: true; running: root.playing && root.visible && !root.cropping && !root.teaching && root.asking === "" && root.model.length > 1 && root.status !== Image.Loading; onTriggered: root.moved(1) }

    Rectangle { anchors.fill: parent; color: Theme.isLight ? Theme.text : Theme.base }

    component Picture: Image {
        asynchronous: true
        autoTransform: true                  // photos the camera stored on their side
        fillMode: Image.PreserveAspectFit
    }

    Item {
        anchors.fill: parent
        transform: Scale { origin.x: root.width / 2 + root.panX; xScale: root.flipped ? -1 : 1 }
        Item {
            id: stage
            width: root.imageW * root.scaling
            height: root.imageH * root.scaling
            x: Math.round((root.width - width) / 2 + root.panX)
            y: Math.round((root.height - height) / 2 + root.panY)
            rotation: root.turn
            visible: root.status === Image.Ready

            Picture {
                id: base
                anchors.fill: parent
                source: root.visible && !root.animated ? root.url : ""
                sourceSize: Qt.size(Math.ceil(root.width * root.dpr), Math.ceil(root.height * root.dpr))
            }
            // every pixel, once the drawn picture is larger than what was loaded first
            Picture {
                id: full
                readonly property real needed: root.imageW * root.scaling * root.dpr
                readonly property bool wanted: root.visible && !root.animated && base.status === Image.Ready
                    && needed > base.implicitWidth * 1.02 && (root.svg || root.imageW > base.implicitWidth * 1.02)
                property string kept: ""         // stays loaded for this picture, so zooming out and in is instant
                anchors.fill: parent
                cache: false
                source: kept === root.url ? kept : ""
                sourceSize.width: root.svg ? 4096 : 0
                smooth: root.scaling * root.dpr < 6     // far in, show the pixels themselves
                onWantedChanged: if (wanted) settle.restart()
                Timer { id: settle; interval: 120; onTriggered: if (full.wanted) full.kept = root.url }
            }
            Loader {
                id: film
                anchors.fill: parent
                active: root.visible && root.animated
                sourceComponent: AnimatedImage { source: root.url; asynchronous: true; cache: false; fillMode: Image.PreserveAspectFit; playing: root.visible && !Theme.reducedMotion }
            }
        }
    }
    StudioCompare { viewer: root; visible: root.comparing && root.status === Image.Ready; x: stage.x; y: stage.y; width: stage.width; height: stage.height; z: 1 }

    // the next and the previous picture, ready before they are asked for
    Repeater {
        model: [1, -1]
        Picture {
            required property int modelData
            readonly property var near: root.model.length > 1 && root.row >= 0 ? root.model[(root.row + modelData + root.model.length) % root.model.length] : null
            visible: false
            source: root.visible && root.status === Image.Ready && near && !near.animated ? WallpaperStudioService.imageUrl(near.path) + "?v=" + (near.mtime || 0) + "." + root.revision : ""
            sourceSize: base.sourceSize
        }
    }

    Text {
        anchors.centerIn: parent
        width: Math.min(parent.width - 48, 520)
        visible: root.status === Image.Error || root.status === Image.Loading && slow.late
        readonly property string plugin: V.pluginFor(root.path)
        text: root.status !== Image.Error ? qsTr("Loading…")
            : plugin ? qsTr("This kind of picture needs the package %1. Install it, then restart the shell.").arg(plugin)
            : qsTr("This file can't be shown. It may be damaged.")
        horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; textFormat: Text.PlainText
        color: Theme.isLight ? Theme.base : Theme.text
        font.family: Theme.font; font.pixelSize: Theme.sizeLg
        Timer { id: slow; property bool late: false; interval: 400; running: root.status === Image.Loading; onRunningChanged: if (running) late = false; onTriggered: late = true }
    }

    MouseArea {
        id: hand
        property point last
        property bool dragging: false
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.BackButton | Qt.ForwardButton
        cursorShape: !root.chrome ? Qt.BlankCursor : root.drawnW > root.width + 1 || root.drawnH > root.height + 1
            ? (dragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor) : Qt.ArrowCursor
        onPressed: event => {
            root.forceActiveFocus(); root.wake()
            if (event.button === Qt.BackButton) root.moved(-1)
            else if (event.button === Qt.ForwardButton) root.moved(1)
            else { last = Qt.point(event.x, event.y); dragging = true }
        }
        onReleased: dragging = false
        onCanceled: dragging = false
        onPositionChanged: event => {
            root.wake()
            if (!dragging) return
            root.pan(event.x - last.x, event.y - last.y)
            last = Qt.point(event.x, event.y)
        }
        onDoubleClicked: event => { if (event.button === Qt.LeftButton) root.toggleSize(event.x - width / 2, event.y - height / 2) }
        onWheel: event => {
            root.wake()
            root.zoomTo(root.scaling * V.wheelFactor(event.angleDelta.y, event.pixelDelta.y), event.x - width / 2, event.y - height / 2)
        }
    }
    PinchHandler {
        target: null
        onScaleChanged: delta => root.zoomTo(root.scaling * delta, centroid.position.x - root.width / 2, centroid.position.y - root.height / 2)
    }

    StudioDetails { viewer: root; visible: root.informing; anchors { right: parent.right; top: parent.top; margins: 12; topMargin: 44 + 12 } z: 2 }
    StudioViewerBar { id: bar; z: 2; anchors.fill: parent; viewer: root }
    StudioCrop {
        id: cropper
        visible: root.cropping
        anchors.fill: parent
        z: 3
        frame: Qt.rect((root.width - root.drawnW) / 2, (root.height - root.drawnH) / 2, root.drawnW, root.drawnH)
        pixels: Qt.size(root.sideways ? root.imageH : root.imageW, root.sideways ? root.imageW : root.imageH)
        screenShape: root.cropShape
        onSaved: area => root.saveEdit(area)
        onCancelled: root.cropping = false
    }
    StudioKeys { visible: root.teaching; anchors.fill: parent; z: 4; onClosed: root.teaching = false }
}
