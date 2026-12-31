import QtQuick
import Quickshell

// CornerMask — where a corner piece (CornerDock) takes the pointer: bands as wide as the piece is at their height, so that
// a click beside its round or cut edge reaches the window there.
Region {
    id: mask
    required property var pod
    component Band: Region {
        required property int n
        readonly property var b: mask.pod.bands[n] || ({ x: 0, y: 0, w: 0, h: 0 })
        x: mask.pod.plateX + b.x; y: mask.pod.plateY + b.y; width: b.w; height: b.h
    }
    Band { n: 0 }
    Band { n: 1 }
    Band { n: 2 }
    Band { n: 3 }
    Band { n: 4 }
    Band { n: 5 }
    Band { n: 6 }
    Band { n: 7 }
}
