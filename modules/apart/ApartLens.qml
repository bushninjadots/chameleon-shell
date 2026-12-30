import QtQuick
import qs.services
import "ApartMath.js" as AM

// ApartLens — how close you look at the picture beside its words: one for the stage, so the layers under the open one (the
// wallpaper) come nearer with it. ApartNear puts it on a layer and takes the hand. What you change shows as large, so a line
// one dot wide can be seen.
QtObject {
    id: lens
    required property real width                 // of the screen, and so of every layer
    required property real height
    property real near: 1                        // how much larger than the layer lies there
    property real ox: 0; property real oy: 0     // where the picture starts, in the screen's pixels
    property bool pulled: false                  // by hand: it follows at once
    readonly property bool closer: near > 1.001

    // to `z` times as large; the point (x, y) stays where it is
    function to(z, x, y) { put(AM.zoom({ near: near, x: ox, y: oy }, Math.max(1, Math.min(10, z)), x, y, width, height)) }
    function put(v) { near = v.near; ox = v.x; oy = v.y }
    function by(f) { to(near * f, width / 2, height / 2) }
    function move(x, y) { put(AM.inside(near, x, y, width, height)) }
    function toggle(at) { if (closer) out(); else to(3, at.x * width, at.y * height) }
    function out() { near = 1; ox = 0; oy = 0 }
}
