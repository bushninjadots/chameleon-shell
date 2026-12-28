pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import "./news/NewsWords.js" as Words

// NewsVoice — the pop-up of the spoken news while a voice talks (layout.news.look): what is told, the sentence that is heard now, and
// how loud it is this moment. NewsService feeds it, modules/news draws it. A bar takes a seat when it can show it;
// without a seat, or with the look "off", the ordinary notification comes instead.
Singleton {
    id: root
    readonly property string chosen: Words.LOOKS.includes((ShellState.layout.news || {}).look) ? ShellState.layout.news.look : "edge"
    property bool shaders: true         // a graphics card is there (NewsBarMount knows)
    readonly property bool still: Theme.reducedMotion || ContextProfile.lowMotion
    // light and grains need a graphics card and motion. Without: the words, plainly
    readonly property bool plain: still || !shaders
    readonly property string look: plain && ["split", "eclipse"].includes(chosen) || chosen === "words" && (plain || InkLevel.off) ? "edge" : chosen
    property int seats: 0
    readonly property bool taken: chosen !== "off" && seats > 0 && !(Hyprland.focusedWorkspace && Hyprland.focusedWorkspace.hasFullscreen)

    property var item: null               // what is told: { source, title, url … } or a line of a show
    property bool talking: false          // a voice is at work, or gets ready
    property bool card: false             // tapped: the story and its buttons
    property int held: 0                  // the pointer is on it
    property bool onPage: false           // asked for on the Front page widget: that shows it, and nothing opens at the bar
    property int pages: 0                 // Front pages on screen
    readonly property bool on: taken && !onPage && item !== null && (talking || linger.running)
    readonly property bool shown: on || pages > 0 && talking
    readonly property bool waiting: talking && !now
    property var now: null                // the sentence, see NewsWords.sentence
    property real at: -1                  // its second
    property real time: 0                 // runs on across sentences
    property real loud: 0
    readonly property real part: now ? Math.max(0, Math.min(1, now.from + (now.to - now.from) * at / now.secs)) : 0
    readonly property real lag: 0.1       // pw-play needs a moment before it is heard
    property double _from: 0

    readonly property string source: item ? String(item.source || item.show?.appName || qsTr("Spoken news")) : ""
    readonly property string title: item ? String(item.title || item.show?.summary || "") : ""

    function wait(i) { if (talking && item === i) return; item = i; now = null; loud = 0; talking = true; linger.stop() }
    function begin(i) { if (item !== i) { item = i; now = null }; talking = true; linger.stop() }
    function hear(line) {
        const s = Words.sentence(line)
        if (!s) return false
        now = s; _from = Date.now(); at = -lag
        return true
    }
    function end() { talking = false; now = null; loud = 0; onPage = false; if (card) linger.restart(); else gone.restart() }
    function level(k, ago) { return now ? Words.soft(now.b, at - (ago || 0), k) : 0 }
    onOnChanged: if (!on) { card = false; if (!talking) gone.restart() } else gone.stop()
    Timer { id: linger; interval: 2500; onTriggered: if (root.held > 0) restart() }
    Timer { id: gone; interval: 600; onTriggered: if (!root.on && !root.talking) root.item = null }      // it closes with its words still in it

    function _tick(dt) { at = (Date.now() - _from) / 1000 - lag; time = (time + dt) % 3600; loud = level(8) }
    FrameAnimation {
        property real due: 0
        running: root.shown && !root.still
        onTriggered: { due += Math.min(0.05, frameTime); if (due < (InkLevel.light ? 0.031 : 0.0145)) return; root._tick(due); due = 0 }      // 60 a second are enough, 30 with light ink
    }
    Timer { interval: 120; repeat: true; running: root.shown && root.still; onTriggered: root._tick(0) }
}
