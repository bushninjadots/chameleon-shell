import QtQuick
import Quickshell
import Quickshell.Io
import "InkMath.js" as IM

// SongLoudness — how loud the song is, part by part (`levels`, 240 of them; -1: not known). A file of your own is read
// ahead by tools/song-loudness.py, once, and kept. A stream, or a player that doesn't say which file it plays, fills in
// while it plays. `texture` is the same for the looks' shaders.
Item {
    id: root
    required property var host
    property var levels: IM.unknown()
    property bool known: false                   // read ahead: nothing to listen for
    readonly property alias texture: strip
    // the file: MPD says where it is in its library, others give an address
    readonly property string address: String(host.player.activePlayer?.metadata?.["xesam:url"] ?? "")
    readonly property var source: host.mpdReady && host.mpd.currentFile ? ["mpd", host.mpd.currentFile] : /^file:\/\//.test(address) ? ["file", address] : null
    readonly property string key: host.live && host.player.length > 0 ? host.trackKey + "\n" + (source ? source.join("\n") : "") : ""

    onKeyChanged: { read.running = false; known = false; levels = IM.unknown(); _part = -1; _sum = 0; _count = 0; if (key && source) wait.restart(); else wait.stop() }
    Timer {      // not for songs you skip past
        id: wait
        interval: 700
        onTriggered: {
            if (!root.key || !root.source) return
            if (read.running) { wait.restart(); return }
            read.forKey = root.key
            read.command = ["python3", "-I", Quickshell.shellDir + "/tools/song-loudness.py"].concat(root.source)
            read.running = true
        }
    }
    Process {
        id: read
        property string forKey: ""
        stdout: StdioCollector {
            onStreamFinished: {
                if (read.forKey !== root.key) return
                let r = null
                try { r = IM.clean(JSON.parse(text).levels) } catch (e) { }      // it can't be read: listen instead
                if (r) { root.known = true; root.levels = r }
            }
        }
    }

    // ── heard ── the mean of a part, once it is over
    property int _part: -1
    property real _sum: 0
    property int _count: 0
    function hear(level) {
        if (known || !key) return
        const part = Math.min(IM.PARTS - 1, Math.floor(host.progress * IM.PARTS))
        if (part !== _part) {
            // a short song passes several parts between two looks at the clock; a jump is not heard
            if (_count > 0) levels = IM.heard(levels, _part, part > _part && part - _part <= 12 ? part - 1 : _part, _sum / _count)
            _part = part; _sum = 0; _count = 0
        }
        _sum += level; _count++
        if (_count % 40 === 0) levels = IM.heard(levels, part, part, _sum / _count)      // a long part shows before it is over
    }

    onLevelsChanged: paper.requestPaint()
    Canvas {
        id: paper
        width: IM.PARTS; height: 2
        renderStrategy: Canvas.Immediate
        onPaint: {
            const c = getContext("2d")
            for (let i = 0; i < IM.PARTS; i++) {
                const v = root.levels[i] < 0 ? 0.42 : root.levels[i]
                c.fillStyle = Qt.rgba(v, v, v, 1)
                c.fillRect(i, 0, 1, 2)
            }
        }
    }
    ShaderEffectSource { id: strip; width: 1; height: 1; visible: false; sourceItem: paper; hideSource: true; smooth: true }
}
