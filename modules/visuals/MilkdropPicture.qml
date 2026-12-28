import QtQuick
import Quickshell
import Quickshell.Io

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
    onStarted: { picture.ready = false; picture.drew = false }
    onRunningChanged: if (!running) picture.ready = false
    command: [Milkdrop.tool, "run", "--output", picture.output, "--size", picture.size.w + "x" + picture.size.h, "--textures", Milkdrop.dir + "/textures/textures"]
    stdinEnabled: true
    stdout: SplitParser {
        onRead: line => {
            if (line === "ready") { picture.ready = true; picture.tell("calm " + (picture.calm ? 1 : 0)) }
            else if (line.startsWith("loaded ")) picture.drew = true
            else if (line.startsWith("failed ")) picture.failed()
        }
    }
    stderr: SplitParser { onRead: line => { if (line.startsWith("[!]")) console.warn("chameleon:", line) } }
}
