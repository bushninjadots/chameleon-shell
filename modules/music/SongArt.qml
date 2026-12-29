import QtQuick
import qs.services
import qs.components
import "../../services/frame/FrameFx.js" as Fx
import "InkMath.js" as IM

// SongArt — the cover for the looks: `texture`, square, which turns into the next song's by itself, and `light`, the
// cover's strongest colour. Without a cover it is a plain dark sleeve.
Item {
    id: art
    property string source: ""
    property color light: Theme.isLight ? Theme.base : Theme.text      // a cover without colours: plain light
    readonly property color plain: Theme.isLight ? Theme.base : Theme.text
    readonly property alias texture: shot
    readonly property int size: 1280

    // two pictures: the next one loads out of sight, and the one before stays until it is there
    property bool second: false
    readonly property Image front: second ? two : one
    readonly property Image back: second ? one : two
    onSourceChanged: {
        if (String(front.source) === source) { back.source = ""; return }
        back.source = source
        if (source === "") _turn()
    }
    function _turn() { second = !second; if (front.status !== Image.Ready) light = plain }
    function _arrived(image) { if (image === back && String(image.source) !== "" && (image.status === Image.Ready || image.status === Image.Error)) _turn() }
    Item {
        id: sleeve
        width: art.size; height: art.size
        Rectangle { anchors.fill: parent; gradient: Gradient { GradientStop { position: 0; color: Qt.rgba(0.17, 0.17, 0.18, 1) } GradientStop { position: 1; color: Qt.rgba(0.05, 0.05, 0.06, 1) } } }
        LineIcon { anchors.centerIn: parent; width: 260; height: 260; name: "note"; color: Qt.rgba(0.42, 0.42, 0.44, 1) }
        Image {
            id: one
            readonly property bool on: !art.second && status === Image.Ready
            onStatusChanged: art._arrived(one)
            anchors.fill: parent; sourceSize: Qt.size(art.size, art.size); fillMode: Image.PreserveAspectCrop; asynchronous: true
            opacity: on ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.animMs(600) } }
        }
        Image {
            id: two
            readonly property bool on: art.second && status === Image.Ready
            onStatusChanged: art._arrived(two)
            anchors.fill: parent; sourceSize: Qt.size(art.size, art.size); fillMode: Image.PreserveAspectCrop; asynchronous: true
            opacity: on ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.animMs(600) } }
        }
    }
    ShaderEffectSource { id: shot; width: 1; height: 1; visible: false; sourceItem: sleeve; hideSource: true; textureSize: Qt.size(art.size, art.size); mipmap: true; smooth: true }

    // the colour, read from a tiny copy
    Canvas {
        id: tiny
        width: 32; height: 32
        opacity: 0
        renderStrategy: Canvas.Immediate
        readonly property string from: String(art.front.source)        // the cover that shows
        property string held: ""
        onFromChanged: if (from && available) { if (held && held !== from) unloadImage(held); held = from; if (isImageLoaded(from)) requestPaint(); else loadImage(from) }
        onAvailableChanged: if (available && from) { held = from; loadImage(from) }
        onImageLoaded: if (!isImageError(from)) requestPaint()
        onPaint: {
            if (!from || !isImageLoaded(from)) return
            const c = getContext("2d")
            c.clearRect(0, 0, 32, 32); c.drawImage(from, 0, 0, 32, 32)
            const bytes = c.getImageData(0, 0, 32, 32).data, found = Fx.inks(bytes) || IM.glow(bytes)
            art.light = found ? Qt.rgba(...(Array.isArray(found[0]) ? found[0] : found).map(v => v + (1 - v) * 0.4), 1) : art.plain
            unloadImage(from)
        }
    }
}
