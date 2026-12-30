import QtQuick
import qs.services
import "../../services/media/EqMath.js" as EQ

// EqPane — the player's equaliser (E): the look's own picture with one bright line in it, and points on that line to drag.
// Up is louder, left is low, right is high. A press on an empty place adds a point; double-click takes it away, the wheel
// makes it wider. What it changes is in EqualiserService; the buttons under it are EqControls.
Item {
    id: pane
    required property var host
    readonly property var points: EqualiserService.points
    readonly property bool dragging: points_.dragging
    readonly property var freqs: ear.freqs
    property int picked: 0
    property var past: []

    // ── places ── px of the window
    readonly property real side: 56 * host.k
    readonly property real floor: controls.y
    readonly property real base: Math.round(floor * (host.look === "record" ? 0.72 : 0.54))
    readonly property real one: height * 0.019
    function placeX(f) { return side + EQ.place(f) * (width - 2 * side) }
    function hzAt(x) { return EQ.hz(EQ.clamp((x - side) / (width - 2 * side), 0, 1)) }
    function curveAt(f) { return EQ.at(picture.goal, EQ.place(f)) }

    // ── changes ──
    function remember() { past = past.concat([JSON.stringify(points)]).slice(-60) }
    function put(list) { if (!EqualiserService.on) EqualiserService.setOn(true); EqualiserService.setPoints(list); picked = Math.max(0, Math.min(picked, EqualiserService.points.length - 1)) }
    function change(i, p) { const l = points.map(q => q.slice()); if (!l[i]) return; l[i] = p; put(l) }
    function add(f, db) {
        if (points.length >= EQ.MOST || !EQ.free(points, -1, "hill")) { say(qsTr("That is as many points as there can be.")); return -1 }
        remember()
        put(points.concat([["hill", f, db, 1.1]]))
        return picked = points.length - 1
    }
    function remove(i) { if (!points[i]) return; remember(); put(points.filter((p, j) => j !== i)) }
    function undo() { if (!past.length) return; const l = JSON.parse(past[past.length - 1]); past = past.slice(0, -1); put(l) }
    function use(list) { remember(); picked = 0; put(list) }
    function even() {
        const l = ear.heard < 120 ? null : EQ.even(ear.mean(), ear.freqs)
        if (l) use(l)
        else say(host.playing ? qsTr("Let it play a few seconds more, so there is something to go by.") : qsTr("Play a song first."))
    }
    property string note: ""
    function say(text) { note = text; hush.restart() }
    Timer { id: hush; interval: 5000; onTriggered: pane.note = "" }
    Connections { target: pane.host; function onTrackKeyChanged() { ear.forget() } }
    Connections { target: EqualiserService; function onOutputChanged() { pane.past = []; pane.picked = 0 } }

    Component.onCompleted: EqualiserService.editors++
    Component.onDestruction: { EqualiserService.editors = Math.max(0, EqualiserService.editors - 1); EqualiserService.original = false }
    Keys.onPressed: e => { if (e.key === Qt.Key_Z && (e.modifiers & Qt.ControlModifier)) { undo(); e.accepted = true } }

    // ── what is heard ── it stops with the music, a moment later so the picture can settle
    EqSpectrum {
        id: ear
        live: pane.host.live && (pane.host.playing || settle.running)
        property double last: 0
        onCame: { const t = Date.now(), d = Math.min(0.1, (t - last) / 1000); last = t; if (!pane.host.plain && !Theme.reducedMotion) picture.tick(d, levels) }
    }
    Timer { id: settle; interval: 2500 }
    Connections { target: pane.host; function onPlayingChanged() { if (!pane.host.playing) settle.restart() } }

    EqPicture { id: picture; anchors.fill: parent; host: pane.host; pane: pane; visible: !pane.host.plain }
    LookPlain { anchors.fill: parent; host: pane.host; visible: pane.host.plain; opacity: 0.35 }
    Rectangle {                                  // the ground under the buttons
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: pane.height - pane.floor + 120 * pane.host.k
        opacity: controls.opacity
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.alpha(pane.host.ground, 0) }
            GradientStop { position: 0.45; color: Qt.alpha(pane.host.ground, 0.86) }
            GradientStop { position: 1; color: Qt.alpha(pane.host.ground, 0.96) }
        }
    }
    EqPoints { id: points_; anchors.fill: parent; host: pane.host; pane: pane; curve: picture.goal }

    Text {
        x: 32 * pane.host.k; y: 28 * pane.host.k
        width: pane.width * 0.42
        text: pane.host.player.title || qsTr("Nothing playing")
        textFormat: Text.PlainText
        elide: Text.ElideRight
        color: pane.host.ink
        font { family: Theme.font; pixelSize: Math.round(pane.host.tTitle * 0.7); weight: Font.Light }
        Text {
            y: parent.height + 4
            width: parent.width
            text: EqualiserService.error || pane.note || (EqualiserService.outputLabel ? pane.points.length ? qsTr("Equaliser for %1").arg(EqualiserService.outputLabel) : qsTr("Equaliser for %1. Press on the line and pull it up or down.").arg(EqualiserService.outputLabel) : qsTr("No sound output"))
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: EqualiserService.error ? Theme.warning : pane.host.soft
            font { family: Theme.font; pixelSize: pane.host.tSub * 0.7 }
        }
    }
    EqControls {
        id: controls
        host: pane.host
        pane: pane
        x: pane.side; width: pane.width - 2 * pane.side
        y: pane.height - height - 28 * pane.host.k
        opacity: pane.host.awake ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.animMs(400) } }
    }
}
