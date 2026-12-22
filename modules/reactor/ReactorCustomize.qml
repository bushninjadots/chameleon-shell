pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.customizer
import "ReactorGeom.js" as G

// ReactorCustomize — the shelf's CUSTOMIZE page, opened by the ⚙ beside the dial: the same keys as SYS.CFG › PANELS › MUSIC
// (Music dial & skin, Music bar), right where they act. The bar's blocks, on/off and their order (the first sits by the
// dial; a block the bar is too short for says so), then the length, the dial (face, size, corner), the visualiser and how
// the bar opens. One column on a short bar, two on a long one. Every change applies live; "ALL SETTINGS" opens SYS.CFG at
// the music cards.
GridLayout {
    id: cz
    required property var host
    readonly property var reactor: (ShellState.layout || {}).reactor || ({})
    readonly property var on: G.normSections(cz.reactor.sections)
    readonly property var rows: cz.on.concat(G.SECTIONS.filter(k => cz.on.indexOf(k) < 0))
    readonly property var names: ({ meta: qsTr("Now playing"), transport: qsTr("Controls + seek"), vis: qsTr("Visualiser"), tabs: qsTr("Lists + artist") })
    readonly property bool fit: cz.reactor.fit === true
    function put(path, v) { ShellState.set("layout", "reactor." + path, v) }
    columns: cz.width >= 620 ? 2 : 1
    columnSpacing: 24
    rowSpacing: 12
    readonly property var trigger: cz.reactor.trigger === "hover+click" ? "hover+click" : "click"

    component Head: Text {
        textFormat: Text.PlainText
        color: Theme.textSecondary
        font.family: Theme.fontMono
        font.pixelSize: Theme.sizeMd
        font.letterSpacing: 0.6
    }
    component Chip: CustomizerChoice { Layout.fillWidth: false; implicitWidth: Math.max(30, captionWidth + 16); implicitHeight: 22 }

    ColumnLayout {                                       // blocks
        Layout.alignment: Qt.AlignTop
        Layout.preferredWidth: 280
        Layout.maximumWidth: cz.columns > 1 ? 300 : Number.POSITIVE_INFINITY
        Layout.fillWidth: true
        spacing: 6
        Head { text: qsTr("BLOCKS · FIRST SITS BY THE DIAL") }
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
                    text: r.shown ? qsTr("ON") : qsTr("OFF")
                    active: r.shown
                    hint: r.shown && cz.on.length === 1 ? qsTr("The bar keeps at least one block") : r.shown ? qsTr("Hide this block") : qsTr("Show this block")
                    interactive: !(r.shown && cz.on.length === 1)
                    onPicked: cz.put("sections", r.shown ? cz.on.filter(k => k !== r.modelData) : cz.on.concat([r.modelData]))
                }
                Text {
                    Layout.fillWidth: true
                    text: (r.shown ? (r.at + 1) + ". " : "") + cz.names[r.modelData] + (r.fits ? "" : qsTr(" · no room"))
                    color: r.shown && r.fits ? Theme.text : Theme.textSecondary
                    font.family: Theme.font
                    font.pixelSize: Theme.sizeMd
                    elide: Text.ElideRight
                }
                Chip { text: "▲"; hint: qsTr("Nearer the dial"); interactive: r.shown && r.at > 0; onPicked: cz.put("sections", G.moveSection(cz.on, r.modelData, -1)) }
                Chip { text: "▼"; hint: qsTr("Further from the dial"); interactive: r.shown && r.at < cz.on.length - 1; onPicked: cz.put("sections", G.moveSection(cz.on, r.modelData, 1)) }
            }
        }
    }
    ColumnLayout {                                       // length + looks
        Layout.alignment: Qt.AlignTop
        Layout.fillWidth: true
        spacing: 6
        Head { text: qsTr("LENGTH") }
        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            Chip { text: qsTr("FIT"); active: cz.fit; hint: qsTr("Just long enough for the blocks"); onPicked: cz.put("fit", true) }
            Chip { text: qsTr("FIXED"); active: !cz.fit; hint: qsTr("Set the length with the slider"); onPicked: cz.put("fit", false) }
        }
        CustomizerSlider {
            Layout.fillWidth: true
            visible: !cz.fit
            label: qsTr("Bar length")
            from: 600; to: 2400; step: 20; unit: "px"; displayScale: 1
            value: Number(cz.reactor.barLength) || 1400
            onMoved: v => cz.put("barLength", Math.round(v))
        }
        Head { text: qsTr("DIAL") }
        Flow {
            Layout.fillWidth: true
            spacing: 6
            Repeater {
                model: [ { v: "monolith", t: qsTr("MONOLITH") }, { v: "hud", t: qsTr("HUD") }, { v: "vinyl", t: qsTr("RECORD") } ]
                Chip { required property var modelData; text: modelData.t; active: cz.host.dialStyle === modelData.v; onPicked: cz.put("dial", modelData.v) }
            }
        }
        CustomizerSlider {
            Layout.fillWidth: true
            label: qsTr("Size")
            from: 100; to: 300; step: 2; unit: "px"; displayScale: 1
            value: Number(cz.reactor.size) || 150
            onMoved: v => cz.put("size", Math.round(v))
        }
        Head { text: qsTr("VISUALISER") }
        Flow {
            Layout.fillWidth: true
            spacing: 6
            Repeater {
                model: G.visModes
                Chip { required property string modelData; text: modelData.toUpperCase(); active: cz.host.visStyle === modelData; onPicked: cz.put("visStyle", modelData) }
            }
        }
        Head { text: qsTr("OPENS ON") }
        Flow {
            Layout.fillWidth: true
            spacing: 6
            Chip { text: qsTr("CLICK"); active: cz.trigger === "click"; hint: qsTr("A click on the dial opens and closes the bar"); onPicked: cz.put("trigger", "click") }
            Chip { text: qsTr("HOVER OR CLICK"); active: cz.trigger === "hover+click"; hint: qsTr("Resting on the dial opens the bar until you move away; a click keeps it open"); onPicked: cz.put("trigger", "hover+click") }
        }
        Head { text: qsTr("CORNER") }
        Flow {
            Layout.fillWidth: true
            spacing: 6
            Repeater {
                model: [ { v: "top-left", t: qsTr("TOP L") }, { v: "top-right", t: qsTr("TOP R") }, { v: "bottom-left", t: qsTr("BOTTOM L") }, { v: "bottom-right", t: qsTr("BOTTOM R") } ]
                Chip { required property var modelData; text: modelData.t; active: (cz.reactor.corner || "bottom-left") === modelData.v; onPicked: cz.put("corner", modelData.v) }
            }
        }
        Chip {
            Layout.topMargin: 4
            text: qsTr("ALL SETTINGS ↗")
            hint: qsTr("Open SYS.CFG at the music dial cards")
            onPicked: { Ui.settingsTab = "panels/music"; Ui.settingsQuery = "music"; Ui.settingsOpen = true }
        }
    }
}
