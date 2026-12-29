import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import "Visuals.js" as V

// MilkdropPicture — the program that draws a MilkDrop preset (tools/milkdrop/milkdrop.c) in a layer of its own, and the
// lines it is told and tells. The window with the controls must come after it, so that it lies over it.
Process {
    id: picture
    property string output: ""
    property var size: ({ w: 1280, h: 720 })
    property bool calm: false
    property bool ready: false                   // its layer lies on the screen
    property bool drew: false                    // it got as far as drawing a preset, this time
    signal failed()                              // the preset could not be drawn
    function tell(line) { if (picture.running && picture.ready) picture.write(line + "\n") }
    onCalmChanged: picture.tell("calm " + (picture.calm ? 1 : 0))
    // "" : as their makers coloured them
    readonly property string inks: VisualsState.all ? "" : Milkdrop.inks([Theme.prismPrimary, Theme.prismSecondary, Theme.prismTertiary].map(c => { const v = V.vivid(c.hslHue, c.hslSaturation, c.hslLightness); return Qt.hsla(v.h, v.s, v.l, 1) }))
    function paint() { picture.tell(picture.inks ? "inks " + picture.inks : "plain") }
    onInksChanged: picture.paint()
    // the pointer, { x, y, down } or null: told at most once a frame, but a press or a release at once
    property var pointer: null
    property bool pressed: false
    function touch() { feel.stop(); const p = picture.pointer; picture.pressed = !!p && !!p.down; picture.tell(p ? Milkdrop.hand(p) : "away") }
    onPointerChanged: if (!!(picture.pointer && picture.pointer.down) !== picture.pressed || !picture.pointer) picture.touch(); else if (!feel.running) feel.start()
    readonly property Timer feel: Timer { id: feel; interval: 12; onTriggered: picture.touch() }
    property string cover: ""                    // the file with the song's cover, without .png
    onCoverChanged: if (cover) picture.tell("cover " + picture.cover)
    onStarted: { picture.ready = false; picture.drew = false }
    onRunningChanged: if (!running) picture.ready = false
    command: [Milkdrop.tool, "run", "--output", picture.output, "--size", picture.size.w + "x" + picture.size.h, "--textures", Milkdrop.dir + "/textures/textures", "--covers", Milkdrop.covers]
    stdinEnabled: true
    stdout: SplitParser {
        onRead: line => {
            if (line === "ready") { picture.ready = true; picture.tell("calm " + (picture.calm ? 1 : 0)); picture.paint(); if (picture.cover) picture.tell("cover " + picture.cover) }
            else if (line.startsWith("loaded ")) picture.drew = true
            else if (line.startsWith("failed ")) picture.failed()
        }
    }
    stderr: SplitParser { onRead: line => { if (line.startsWith("[!]")) console.warn("chameleon:", line) } }
}
