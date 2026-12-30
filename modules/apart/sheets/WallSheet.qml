pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.modules.wallpaper

// WallSheet — the wallpaper, or what the shell draws in its place, standing still.
Item {
    id: root
    property var sheet: null
    readonly property string drawn: (ShellState.layout || {}).wallProcedural || ""
    clip: true
    Rectangle { anchors.fill: parent; color: Theme.surface; antialiasing: true }
    readonly property string hint: live ? qsTr("Push the picture aside for the next one, or the other way for the one before.") : drawn !== "" ? qsTr("The shell draws this one. Pick a picture beside it to change it by hand.") : ""
    // push the picture aside: the one before or after it comes in, and is put up when you let go
    readonly property bool live: sheet !== null && sheet.mine && drawn === "" && WallpaperService.files.length > 1
    onLiveChanged: if (live) WallpaperService.scan(true)
    property real push: 0
    property string next: ""
    function beside(by) { const f = WallpaperService.files, i = f.indexOf(WallpaperService.current); return f[(i + by + f.length) % f.length] || "" }
    function go(by) { if (!live || slide.running || wait.running) return; next = beside(by); slide.to = -by * width; slide.restart() }
    function urlOf(p) { return !p ? "" : p.startsWith("file://") ? p : "file://" + p.split("/").map(encodeURIComponent).join("/") }
    NumberAnimation {
        id: slide
        target: root; property: "push"; duration: Theme.animMs(300); easing.type: Easing.OutCubic
        onFinished: { if (to !== 0) { WallpaperService.apply(root.next); wait.restart() } }
    }
    // the new one is up: it takes the middle (or the old one comes back, if nothing came of it)
    Connections { target: WallpaperService; function onCurrentChanged() { if (wait.running) { wait.stop(); root.push = 0 } } }
    Timer { id: wait; interval: 6000; onTriggered: root.push = 0 }
    component Picture: Image {
        width: root.width; height: root.height
        visible: root.drawn === ""
        sourceSize: Qt.size(Math.min(1920, Math.round(root.width)), 0)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true; antialiasing: true; mipmap: true
        Accessible.ignored: true
    }
    Picture { x: root.push; source: root.urlOf(WallpaperService.current); retainWhileLoading: true }
    Loader { active: root.live; sourceComponent: Picture { x: root.push - root.width; source: root.urlOf(root.beside(-1)) } }
    Loader { active: root.live; sourceComponent: Picture { x: root.push + root.width; source: root.urlOf(root.beside(1)) } }
    MouseArea {
        id: hand
        property real start: 0
        anchors.fill: parent
        enabled: root.live && !slide.running && !wait.running
        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        activeFocusOnTab: root.live || activeFocus
        Accessible.role: Accessible.Button
        Accessible.name: qsTr("Next wallpaper")
        Accessible.onPressAction: root.go(1)
        Keys.onLeftPressed: root.go(-1)
        Keys.onRightPressed: root.go(1)
        onPressed: e => { start = mapToItem(root, e.x, e.y).x; forceActiveFocus() }
        onPositionChanged: e => { if (pressed) root.push = mapToItem(root, e.x, e.y).x - start }
        onReleased: { if (Math.abs(root.push) > root.width * 0.12) root.go(root.push < 0 ? 1 : -1); else { slide.to = 0; slide.restart() } }
        onCanceled: { slide.to = 0; slide.restart() }
        Rectangle { anchors.fill: parent; visible: parent.activeFocus; color: "transparent"; border.width: 2 * (root.sheet ? root.sheet.px : 1); border.color: Theme.signal }
    }
    Loader {
        anchors.fill: parent
        active: root.drawn !== ""
        sourceComponent: ProceduralWallpaperContent { choice: root.drawn; params: ShellState.layout.wallProceduralParams ?? null; active: true; idle: true; tag: "settings" }
    }
}
