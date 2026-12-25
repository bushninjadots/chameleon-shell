import QtQuick
import qs.services

// RadioFace — the host without moving ink (less motion, ink off, no GPU; else RadioHost): the same picture, cut to one of its three
// mouths. With less motion the mouth stays shut.
Item {
    id: face
    property url sheet: ""
    property int mouth: 0
    clip: true
    Image {
        width: face.width
        height: face.height * 3
        y: -face.height * (Theme.reducedMotion ? 0 : face.mouth)
        source: face.sheet
        asynchronous: true
        mipmap: true
    }
}
