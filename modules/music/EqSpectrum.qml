import QtQuick
import Quickshell
import Quickshell.Io

// EqSpectrum — what is heard now, before the equaliser: 96 parts from low to high, 30 times a second, for the equaliser's
// picture and its Even out. A stream of its own, only while that picture is open and music plays.
Item {
    id: root
    property bool live: false
    readonly property int count: 96
    property var levels: new Array(96).fill(0)
    readonly property var freqs: levels.map((v, i) => 25 * Math.pow(720, (i + 0.5) / 96))      // as in tools/cava-eq.conf
    // the mean of the song so far
    property var sum: new Array(96).fill(0)
    property int heard: 0
    signal came()
    function forget() { sum = new Array(count).fill(0); heard = 0 }
    function mean() { return sum.map(v => v / Math.max(1, heard)) }

    visible: false
    onLiveChanged: { cava.running = live; if (!live) levels = new Array(count).fill(0) }
    Component.onCompleted: cava.running = live
    Process {
        id: cava
        command: [Quickshell.shellDir + "/tools/pdeath-exec.sh", "cava", "-p", Quickshell.shellDir + "/tools/cava-eq.conf"]
        stdout: SplitParser {
            onRead: line => {
                if (!root.live) return
                const parts = line.split(";"), now = new Array(root.count)
                let loud = 0
                for (let i = 0; i < root.count; i++) { now[i] = Math.max(0, Math.min(1, Number(parts[i]) / 1000 || 0)); loud = Math.max(loud, now[i]) }
                if (loud > 0.05) { for (let i = 0; i < root.count; i++) root.sum[i] += now[i]; root.heard++ }
                root.levels = now
                root.came()
            }
        }
    }
}
