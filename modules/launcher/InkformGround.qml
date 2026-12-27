import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import qs.components
import "./InkformScreen.js" as IS

// InkformGround — what lies behind the launcher, for ink that is drawn from it: one picture of the screen (windows and all),
// taken as the launcher opens and before anything of it shows (tools/ink-ground.sh). It stays in memory and is gone when the
// launcher closes. Without one (docked, no capture, software drawing) the wallpaper stands in, as before.
Item {
    id: root
    property var screen: null                  // null: no picture is wanted
    property point origin: Qt.point(0, 0)      // where this item starts on that screen
    property rect field: Qt.rect(0, 0, width, height)   // the part of this item the ink is drawn in
    property bool active: false
    readonly property bool wanted: active && !!screen && GraphicsInfo.api !== GraphicsInfo.Software
    readonly property bool real: wanted && shot.status === Image.Ready && !!px
    readonly property bool settled: !wanted || real || late   // the launcher shows itself from here on
    readonly property bool ready: real || wallpaper.ready
    readonly property var texture: real ? picture : wallpaper            // all of it
    readonly property var fieldTexture: real ? fieldPicture : wallpaper  // `field` only
    readonly property var sharp: shot                                    // the whole screen as it was, to the pixel
    readonly property var colours: real ? IS.colours(px, 32, 18) : []
    property bool late: false
    property var px: null                      // the same picture, 32 x 18 RGBA
    // mean linear luminance of a part of the screen, or -1 when it is not known
    function brightness(x, y, w, h) { return root.real ? IS.brightness(root.px, 32, 18, x, y, w, h) : -1 }
    property string file: ""
    property var letters: ({})                 // where they are on the screen, in pixels of the picture (tools/ink-letters.py)
    property rect readIn: Qt.rect(0, 0, 0, 0)  // the part of this item to look for them in; empty: do not
    function drop() { if (find.running) return; remove() }   // it still reads the file; its end removes it
    function remove() { if (file !== "") Quickshell.execDetached([Quickshell.shellDir + "/tools/ink-ground.sh", "--remove", file]); file = "" }
    Component.onDestruction: remove()
    onWantedChanged: {
        late = false; px = null; shot.source = ""; letters = ({}); find.running = false; remove()
        take.running = false
        if (wanted) {
            take.command = [Quickshell.shellDir + "/tools/ink-ground.sh", String(screen.name)]
            take.running = true
        }
    }
    function read() {
        const r = readIn, w = shot.width, h = shot.height
        if (file === "" || r.width <= 0 || w <= 1 || h <= 1 || Theme.motionSpeed <= 0) return
        find.command = [Quickshell.shellDir + "/tools/ink-letters.py", file].concat([(origin.x + r.x) / w, (origin.y + r.y) / h, r.width / w, r.height / h, w].map(String))
        find.running = true
    }
    visible: false
    Accessible.ignored: true

    Process {
        id: take
        stdout: StdioCollector { onStreamFinished: { root.file = text.trim(); if (root.file !== "" && root.wanted) { shot.source = "file://" + root.file; root.read() } else root.drop() } }
        onExited: code => { if (code !== 0) root.late = true }
    }
    Process {
        id: find
        stdout: StdioCollector { onStreamFinished: { if (root.wanted && text !== "") try { root.letters = JSON.parse(text) } catch (e) { } } }
        onExited: if (root.px) root.remove()
    }
    Timer { interval: 300; running: root.wanted && !root.real; onTriggered: root.late = true }   // never keep anyone waiting for it
    WallpaperTex { id: wallpaper }
    Image {
        id: shot
        width: root.screen?.width ?? 1; height: root.screen?.height ?? 1
        cache: false; asynchronous: true
        smooth: true; mipmap: true
        onStatusChanged: if (status === Image.Ready) small.loadImage(source)
    }
    ShaderEffectSource {
        id: picture
        width: root.width; height: root.height
        sourceItem: shot
        sourceRect: Qt.rect(root.origin.x, root.origin.y, root.width, root.height)
        textureSize: Qt.size(480, 270)
        mipmap: true; smooth: true             // the shaders read it soft, from its smaller copies
    }
    ShaderEffectSource {
        id: fieldPicture
        width: root.field.width; height: root.field.height
        sourceItem: shot
        sourceRect: Qt.rect(root.origin.x + root.field.x, root.origin.y + root.field.y, root.field.width, root.field.height)
        textureSize: Qt.size(480, 270)
        mipmap: true; smooth: true
    }
    Canvas {
        id: small
        width: 32; height: 18
        renderTarget: Canvas.Image
        onImageLoaded: requestPaint()
        onPaint: {
            const c = getContext("2d")
            if (!c || !isImageLoaded(shot.source)) return
            c.drawImage(shot.source, 0, 0, 32, 18)
            root.px = c.getImageData(0, 0, 32, 18).data
            unloadImage(shot.source)
            root.drop()
        }
    }
}
