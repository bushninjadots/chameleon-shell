pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "../../components/FileUrl.js" as FileUrl

// SkinShot — the picture a skin is saved with: the screen as it was when the view opened, with the wallpaper painted over
// every window, so what you were working on is never in it. take() answers with a file in $XDG_RUNTIME_DIR, or "" when it
// is not known where the windows are.
Item {
    id: root
    property string picture: ""              // of the screen (tools/skins.py look)
    property var windows: null               // [[x, y, w, h], …], null: not known
    readonly property bool usable: root.picture !== "" && Array.isArray(root.windows) && SkinsService.runDir !== ""
    readonly property bool covered: usable && root.windows.reduce((n, w) => n + w[2] * w[3], 0) > root.width * root.height * 0.3
    readonly property bool ready: screenPic.status === Image.Ready && (wall.status === Image.Ready || !root.windows || !root.windows.length)
    property var _then: null
    property int _n: 0
    visible: false

    function take(then) {
        if (!root.usable || root._then) { then(""); return }
        root._then = then
        late.restart()
        root._go()
    }
    function _answer(path) { late.stop(); const f = root._then; root._then = null; if (f) f(path) }
    function _go() {
        if (!root._then || !root.ready) return
        const file = SkinsService.runDir + "/chameleon-skin-" + (++root._n) + "-" + Date.now() + ".jpg"
        const w = Math.min(2560, Math.max(root.width, screenPic.implicitWidth))
        if (!root.grabToImage(r => root._answer(r.saveToFile(file) ? file : ""), Qt.size(Math.round(w), Math.round(w * root.height / Math.max(1, root.width))))) root._answer("")
    }
    onReadyChanged: root._go()
    Timer { id: late; interval: 4000; onTriggered: root._answer("") }

    Image { id: screenPic; anchors.fill: parent; source: FileUrl.of(root.picture); asynchronous: true; cache: false }
    Image { id: wall; visible: false; width: root.width; height: root.height; source: FileUrl.of(WallpaperService.current); sourceSize: Qt.size(root.width, root.height); fillMode: Image.PreserveAspectCrop; asynchronous: true; cache: false }
    Repeater {
        model: root.windows || []
        // the window and its border and shadow
        Item {
            id: hole
            required property var modelData
            readonly property int more: 6
            x: modelData[0] - more; y: modelData[1] - more
            width: modelData[2] + 2 * more; height: modelData[3] + 2 * more
            clip: true
            Rectangle { anchors.fill: parent; color: Theme.base }
            Image { x: -hole.x; y: -hole.y; width: root.width; height: root.height; source: wall.source; sourceSize: wall.sourceSize; fillMode: Image.PreserveAspectCrop; asynchronous: false; cache: true }
        }
    }
}
