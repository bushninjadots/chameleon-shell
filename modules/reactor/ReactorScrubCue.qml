import QtQuick
import qs.services
import "ReactorGeom.js" as G

// ReactorScrubCue — what the dial's input disc (ReactorDialHit) is about to do, drawn over every face:
//   hovering the progress ring: a ghost knob at the pointer with the time it would seek to;
//   scrubbing: the same knob, solid, following the drag (the hub shows the target time too);
//   flash(text): a short-lived pill for wheel / key actions (+5 s · 1:23, Volume 45%, Next song), on the side away from the edge.
// No input of its own; fades through Theme.animMs, so reduced motion snaps.
Item {
    id: cue
    required property var host
    required property var hit
    anchors.fill: parent
    Accessible.ignored: true
    readonly property real ccx: cue.host.cx + cue.host.leanX
    readonly property real ccy: cue.host.cy + cue.host.leanY
    readonly property real ringR: cue.host.rr * 0.74
    readonly property bool showKnob: cue.hit.ringHot || cue.host.scrubbing
    readonly property real frac: cue.host.scrubbing ? cue.host.scrubFrac : cue.hit.hoverFrac
    readonly property real ang: cue.frac * Math.PI * 2 - Math.PI / 2

    property string flashText: ""          // kept after the pill hides, so it fades out with its text
    property bool flashOn: false
    function flash(t) { cue.flashText = String(t); cue.flashOn = true; flashTimer.restart() }
    Timer { id: flashTimer; interval: 1100; onTriggered: cue.flashOn = false }

    component Pill: Rectangle {
        id: pill
        property alias text: label.text
        property color ink: Theme.text
        property bool shown: false
        width: label.implicitWidth + 16
        height: 22
        radius: 11
        color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.9)
        border.width: 1
        border.color: Theme.hairline
        opacity: pill.shown ? 1 : 0
        visible: opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: Theme.animMs(140); easing.type: Easing.OutCubic } }
        Text {
            id: label
            anchors.centerIn: parent
            color: pill.ink
            font.family: Theme.fontMono
            font.pixelSize: ReactorState.textSub
            font.features: Theme.fontFeatures
        }
    }

    // ghost / scrub knob on the ring
    Rectangle {
        width: 10; height: 10; radius: 5
        x: cue.ccx + Math.cos(cue.ang) * cue.ringR - 5
        y: cue.ccy + Math.sin(cue.ang) * cue.ringR - 5
        color: cue.host.scrubbing ? cue.host.progInk : "transparent"
        border.width: 1.5
        border.color: cue.host.progInk
        antialiasing: true
        opacity: cue.showKnob ? (cue.host.scrubbing ? 1 : 0.75) : 0
        visible: opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: Theme.animMs(120) } }
    }
    // its time, just outside the ring along the same ray
    Pill {
        readonly property real rr: cue.host.rr * 1.2
        x: cue.ccx + Math.cos(cue.ang) * rr - width / 2
        y: cue.ccy + Math.sin(cue.ang) * rr - height / 2
        shown: cue.showKnob
        ink: cue.host.scrubbing ? cue.host.progInk : Theme.text
        text: G.fmt(cue.frac * cue.host.len)
    }
    // action flash: straight up from a bottom corner's dial, straight down from a top one, past the rim buttons
    // while they are out, and never over the screen edge
    Pill {
        x: Math.max(4, Math.min(cue.width - width - 4, cue.ccx - width / 2))
        y: cue.ccy + (cue.host.atTop ? 1 : -1) * (cue.host.c0 > 0.02 ? cue.host.r0 * 1.5 + 32 : cue.host.rr * 1.22) - height / 2
        shown: cue.flashOn && !cue.showKnob
        text: cue.flashText
    }
}
