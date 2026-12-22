pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.customizer
import "ReactorGeom.js" as G

// ReactorCustomize — the shelf's CUSTOMIZE page, opened by the ⚙ beside the dial: the same keys as SYS.CFG › PANELS › MUSIC
// (Music dial & skin, Music bar), right where they act. The bar's blocks, on/off and their order (the first sits by the
// dial; a block the bar is too short for says so), how the bar opens and its corner, then the length, the dial (face, size)
// and the visualiser. One column on a short bar, two on a long one. Every change applies live; "All settings" opens SYS.CFG at
// the music cards.
GridLayout {
    id: cz
    required property var host
    readonly property var reactor: (ShellState.layout || {}).reactor || ({})
    readonly property var on: G.normSections(cz.reactor.sections)
    readonly property var rows: cz.on.concat(G.SECTIONS.filter(k => cz.on.indexOf(k) < 0))
    readonly property var names: ({ meta: qsTr("Now playing"), transport: qsTr("Playback controls"), vis: qsTr("Visualiser"), tabs: qsTr("Lists and artist") })
    readonly property bool fit: cz.reactor.fit === true
    function put(path, v) { ShellState.set("layout", "reactor." + path, v) }
    columns: cz.width >= 620 ? 2 : 1
    columnSpacing: 24
    rowSpacing: 12
    readonly property var trigger: cz.reactor.trigger === "hover+click" ? "hover+click" : "click"

    component Head: Text {
        textFormat: Text.PlainText
        Layout.topMargin: 6
        color: Theme.text
        font.family: Theme.font
        font.pixelSize: ReactorState.textSub
        font.weight: Font.DemiBold
    }
    component Chip: CustomizerChoice { Layout.fillWidth: false; textSize: ReactorState.textSub; implicitWidth: Math.max(30, captionWidth + 20); implicitHeight: 26 }

    ColumnLayout {                                       // blocks, how it opens, where it sits
        Layout.alignment: Qt.AlignTop
        Layout.preferredWidth: 280
        Layout.maximumWidth: cz.columns > 1 ? 300 : Number.POSITIVE_INFINITY
        Layout.fillWidth: true
        spacing: 6
        Head { text: qsTr("What the bar shows") }
        Text {
            Layout.fillWidth: true
            text: qsTr("Number 1 sits next to the dial.")
            wrapMode: Text.WordWrap
            color: Theme.textSecondary
            font.family: Theme.font
            font.pixelSize: ReactorState.textSub
        }
        Repeater {
            model: cz.rows
            RowLayout {
                id: r
                required property string modelData
                readonly property int at: cz.on.indexOf(r.modelData)
                readonly property bool shown: r.at >= 0
                readonly property bool fits: !r.shown || cz.host.sections.indexOf(r.modelData) >= 0
                Layout.fillWidth: true
                spacing: 6
                Chip {
                    text: r.shown ? qsTr("On") : qsTr("Off")
                    active: r.shown
                    hint: r.shown && cz.on.length === 1 ? qsTr("The bar has to show at least one part") : r.shown ? qsTr("Hide this part") : qsTr("Show this part")
                    interactive: !(r.shown && cz.on.length === 1)
                    onPicked: cz.put("sections", r.shown ? cz.on.filter(k => k !== r.modelData) : cz.on.concat([r.modelData]))
                }
                Text {
                    Layout.fillWidth: true
                    text: (r.shown ? (r.at + 1) + ". " : "") + cz.names[r.modelData] + (r.fits ? "" : qsTr(" (needs a longer bar)"))
                    color: r.shown && r.fits ? Theme.text : Theme.textSecondary
                    font.family: Theme.font
                    font.pixelSize: ReactorState.textSub
                    wrapMode: Text.WordWrap
                }
                Chip { text: "▲"; hint: qsTr("Move nearer the dial"); interactive: r.shown && r.at > 0; onPicked: cz.put("sections", G.moveSection(cz.on, r.modelData, -1)) }
                Chip { text: "▼"; hint: qsTr("Move further from the dial"); interactive: r.shown && r.at < cz.on.length - 1; onPicked: cz.put("sections", G.moveSection(cz.on, r.modelData, 1)) }
            }
        }
        Head { text: qsTr("Open the bar with") }
        Flow {
            Layout.fillWidth: true
            spacing: 6
            Chip { text: qsTr("A click"); active: cz.trigger === "click"; hint: qsTr("A click on the dial opens and closes the bar"); onPicked: cz.put("trigger", "click") }
            Chip { text: qsTr("Hover or click"); active: cz.trigger === "hover+click"; hint: qsTr("Resting on the dial opens the bar until you move away; a click keeps it open"); onPicked: cz.put("trigger", "hover+click") }
        }
        Head { text: qsTr("Screen corner") }
        Flow {
            Layout.fillWidth: true
            spacing: 6
            Repeater {
                model: [ { v: "top-left", t: qsTr("Top left") }, { v: "top-right", t: qsTr("Top right") }, { v: "bottom-left", t: qsTr("Bottom left") }, { v: "bottom-right", t: qsTr("Bottom right") } ]
                Chip { required property var modelData; text: modelData.t; active: (cz.reactor.corner || "bottom-left") === modelData.v; onPicked: cz.put("corner", modelData.v) }
            }
        }
    }
    ColumnLayout {                                       // length + looks
        Layout.alignment: Qt.AlignTop
        Layout.fillWidth: true
        spacing: 6
        Head { text: qsTr("Bar length") }
        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            Chip { text: qsTr("Automatic"); active: cz.fit; hint: qsTr("Just long enough for what it shows"); onPicked: cz.put("fit", true) }
            Chip { text: qsTr("Fixed"); active: !cz.fit; hint: qsTr("Set the length with the slider"); onPicked: cz.put("fit", false) }
        }
        CustomizerSlider {
            Layout.fillWidth: true
            visible: !cz.fit
            textSize: ReactorState.textSub
            label: qsTr("Length")
            from: 600; to: 2400; step: 20; unit: "px"; displayScale: 1
            value: Number(cz.reactor.barLength) || 1400
            onMoved: v => cz.put("barLength", Math.round(v))
        }
        Head { text: qsTr("Dial look") }
        Flow {
            Layout.fillWidth: true
            spacing: 6
            Repeater {
                model: [ { v: "monolith", t: qsTr("Ink ring") }, { v: "hud", t: qsTr("Gauge") }, { v: "vinyl", t: qsTr("Record") } ]
                Chip { required property var modelData; text: modelData.t; active: cz.host.dialStyle === modelData.v; onPicked: cz.put("dial", modelData.v) }
            }
        }
        CustomizerSlider {
            Layout.fillWidth: true
            textSize: ReactorState.textSub
            label: qsTr("Dial size")
            from: 100; to: 300; step: 2; unit: "px"; displayScale: 1
            value: Number(cz.reactor.size) || 150
            onMoved: v => cz.put("size", Math.round(v))
        }
        Head { text: qsTr("Visualiser style") }
        Flow {
            Layout.fillWidth: true
            spacing: 6
            Repeater {
                model: G.visModes
                Chip { required property string modelData; text: G.capital(modelData); active: cz.host.visStyle === modelData; onPicked: cz.put("visStyle", modelData) }
            }
        }
        Chip {
            Layout.topMargin: 8
            text: qsTr("All settings ↗")
            hint: qsTr("Open the full settings window at the music dial")
            onPicked: { Ui.settingsTab = "panels/music"; Ui.settingsQuery = "music"; Ui.settingsOpen = true }
        }
    }
}
