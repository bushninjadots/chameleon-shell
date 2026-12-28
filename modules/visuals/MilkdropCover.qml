import QtQuick
import Quickshell.Io
import qs.services
import qs.modules.inkwell

// MilkdropCover — the cover of the song that plays, as a small PNG for the program that draws the MilkDrop presets
// (Milkdrop.covers). A song without one gets Inkwell's note. The program takes the older file away.
Item {
    id: cover
    signal saved(string name)                    // the file, without .png
    readonly property bool has: String(MprisService.artUrl) !== "" && img.status !== Image.Error
    readonly property bool ready: folder.done && img.status !== Image.Loading
    property int turn: 0
    width: 512; height: 512
    InkwellNoCover { anchors.fill: parent; visible: !cover.has; note: MprisService.hasPlayer }
    Image {
        id: img
        anchors.fill: parent
        visible: cover.has
        source: MprisService.artUrl
        fillMode: Image.PreserveAspectCrop
        sourceSize: Qt.size(512, 512)
        asynchronous: true
        onStatusChanged: soon.restart()
    }
    onReadyChanged: soon.restart()
    Timer { id: soon; interval: 80; onTriggered: if (cover.ready) cover.take() }      // drawn at least once by then
    function take() {
        const turn = ++cover.turn, name = "cover" + Date.now()
        cover.grabToImage(shot => {
            if (turn !== cover.turn) return      // another song by now
            if (shot.saveToFile(Milkdrop.covers + "/" + name + ".png")) cover.saved(name)
            else console.warn("chameleon: the song's cover was not saved for the MilkDrop presets")
        }, Qt.size(512, 512))
    }
    // only its owner may look into it; what an earlier one left goes
    Process { id: folder; property bool done: false; running: true; command: [Milkdrop.tool, "covers", Milkdrop.covers]; onExited: code => done = code === 0 }
}
