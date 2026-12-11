import QtQuick
import qs.services
import "Oklab.js" as Ok

// OkTween — a colour that follows `to` through OKLab instead of an RGB ColorAnimation (Oklab.js): bind `value`.
// Theme.animMs(duration), OutCubic; reduced motion jumps.
QtObject {
    id: tw
    property color to: "transparent"
    property int duration: 420
    property color value: "transparent"
    property color _from: "transparent"
    property real _t: 1
    property bool _ready: false

    on_TChanged: { const c = Ok.mix(tw._from, tw.to, tw._t); tw.value = Qt.rgba(c[0], c[1], c[2], c[3]) }
    onToChanged: {
        if (!tw._ready || Theme.animMs(tw.duration) <= 0) { anim.stop(); tw.value = tw.to; return }
        tw._from = tw.value
        anim.restart()
    }
    Component.onCompleted: { tw.value = tw.to; tw._ready = true }

    property NumberAnimation _anim: NumberAnimation {
        id: anim
        target: tw; property: "_t"; from: 0; to: 1
        duration: Theme.animMs(tw.duration); easing.type: Easing.OutCubic
    }
}
