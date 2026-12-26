pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components
import "../widgets/vis" as Vis

// ActivityVisual — the music visualiser of the activity pop-up (layout.activityPill.visualiser), in the wallpaper's colours:
// lightning and storm are its own (notch-lightning.frag, notch-storm.vert); the others are the shell's twelve, drawn by the
// desktop visualiser's own faces (widgets/vis) and the bar's SpectrumVis, without their captions.
// It listens and moves only while it is seen and something plays.
Item {
    id: root
    property string look: ActivityService.visualiser
    property string output: ""
    property bool wanted: visible
    Accessible.ignored: true
    clip: true

    readonly property bool shaders: GraphicsInfo.api !== GraphicsInfo.Software
    readonly property bool lightning: look === "lightning" && shaders
    readonly property bool storm: look === "storm" && shaders && !InkLevel.off
    readonly property bool hero: ["radial", "horizon", "liquid", "helix"].includes(look)
    // without a graphics card, or without ink: the nearest one that is plainly drawn
    readonly property string plainLook: look === "lightning" ? "strands" : look === "storm" ? "dots" : look

    MusicBands { id: ears; wanted: root.wanted && root.look !== "off"; output: root.output }

    // ── lightning and storm: a clock that runs faster when it is loud, and the time since the last beat ──
    property real time: 20
    property real sinceBeat: 9
    property real _usual: 0
    property real _due: 0
    FrameAnimation {
        running: root.visible && (root.lightning || root.storm) && ears.amount > 0.01
        onTriggered: {
            root._due += Math.min(0.05, frameTime)
            if (root._due < (InkLevel.light ? 0.031 : 0.0145)) return      // 60 pictures a second are enough, 30 with light ink
            const dt = root._due, b = ears.bands || [], low = Math.max(b[0] || 0, b[1] || 0)
            root._due = 0
            root.time = (root.time + dt * (0.65 + 1.1 * b.reduce((s, v) => s + v, 0) / 12)) % 3600
            root.sinceBeat = root.sinceBeat > 0.28 && low > 0.3 && low > root._usual * 1.25 + 0.05 ? 0 : Math.min(9, root.sinceBeat + dt)
            root._usual += (low - root._usual) * Math.min(1, dt * 5)
        }
    }

    Loader {
        anchors.fill: parent
        active: root.lightning && root.width > 8 && root.height > 4
        sourceComponent: ActivitySky { heard: ears; time: root.time; sinceBeat: root.sinceBeat; fragmentShader: Qt.resolvedUrl("../../components/shaders/notch-lightning.frag.qsb") }
    }
    Loader {
        anchors.fill: parent
        active: root.storm && root.width > 8 && root.height > 4
        sourceComponent: ActivitySky {
            id: sheet
            heard: ears; time: root.time; sinceBeat: root.sinceBeat
            readonly property int grains: Math.round((root.height > 60 ? 10000 : root.height > 30 ? 7000 : 3000) * InkLevel.share)
            property real cols: 3 * grains
            mesh: GridMesh { resolution: Qt.size(3 * sheet.grains - 1, 1) }
            vertexShader: Qt.resolvedUrl("../../components/shaders/notch-storm.vert.qsb")
            fragmentShader: Qt.resolvedUrl("../../components/shaders/notch-storm.frag.qsb")
        }
    }

    // ── the shell's own visualisers ──
    QtObject {
        id: host         // what the desktop faces read (VisualizerWidget)
        readonly property bool bare: true
        readonly property bool isFrameless: true
        readonly property QtObject widgetInk: Theme
        readonly property QtObject widgetVisual: null
        readonly property var shapeSrc: ({})
        readonly property var shape: null
        readonly property string tone: "prism"
        readonly property color accentPrimary: Theme.prismPrimary
        readonly property color accentSecondary: Theme.prismSecondary
        readonly property var customInks: [String(Theme.prismPrimary), String(Theme.prismTertiary), String(Theme.prismSecondary), String(Theme.text)]
        readonly property string trackLabel: ""
        readonly property var spectrum: AudioService.spectrum || []
        function mean(a, b) { let s = 0; for (let i = a; i < b; i++) s += Number(spectrum[i]) || 0; return s / (b - a) }
        readonly property real bass: mean(0, 6)
        readonly property real mid: mean(6, 18)
        readonly property real energy: mean(0, 32)
        readonly property bool isLive: energy > 0.015
        readonly property bool canListen: root.visible && root.width > 0
        readonly property bool sounding: isLive || MprisService.playing
    }
    Loader {
        // the halo is made for a desktop widget: drawn at that size, and shrunk to fit
        readonly property real k: root.look === "radial" ? Math.max(0.05, root.height / 120) : 1
        active: root.hero
        width: root.width / k; height: root.height / k
        scale: k; transformOrigin: Item.TopLeft
        sourceComponent: root.look === "radial" ? halo : root.look === "horizon" ? horizon : root.look === "liquid" ? liquid : helix
    }
    Component { id: halo; Vis.VisRadialFace { host: host } }
    Component { id: horizon; Vis.VisHorizonFace { host: host } }
    Component { id: liquid; Vis.VisLiquidFace { host: host } }
    Component { id: helix; Vis.VisHelixFace { host: host } }
    Loader {
        anchors.fill: parent
        active: root.look !== "off" && !root.hero && !root.lightning && !root.storm
        sourceComponent: SpectrumVis { wanted: false; style: root.plainLook; colourMode: "prism" }
    }
}
