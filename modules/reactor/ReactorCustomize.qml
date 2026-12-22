pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.customizer
import "ReactorGeom.js" as G

// ReactorCustomize — the shelf's CUSTOMIZE page, opened by the ⚙ beside the dial: the same keys as SYS.CFG › PANELS › MUSIC
// (Music dial & skin, Music bar), right where they act. Left: the bar's blocks, on/off and their order (the first sits
// by the dial). Right: length (fit / fixed), the dial (Monolith / HUD / record), how it opens, the visualiser style and the corner. Every
// change applies live; "ALL SETTINGS" opens SYS.CFG searched to the music cards.
RowLayout {
    id: cz
    required property var host
    readonly property var reactor: (ShellState.layout || {}).reactor || ({})
    readonly property var on: G.normSections(cz.reactor.sections)
    readonly property var rows: cz.on.concat(G.SECTIONS.filter(k => cz.on.indexOf(k) < 0))
    readonly property var names: ({ meta: qsTr("Now playing"), transport: qsTr("Controls + seek"), vis: qsTr("Visualiser"), tabs: qsTr("Lists + artist") })
    readonly property bool fit: cz.reactor.fit === true
    function put(path, v) { ShellState.set("layout", "reactor." + path, v) }
    spacing: 24

    component Head: Text {
        textFormat: Text.PlainText
        color: Theme.textSecondary
        font.family: Theme.fontMono
        font.pixelSize: Theme.sizeMd
        font.letterSpacing: 0.6
    }
    component Chip: CustomizerChoice { Layout.fillWidth: false; implicitWidth: Math.max(30, implicitHeight + 8, chipText.implicitWidth + 14); implicitHeight: 22
        Text { id: chipText; visible: false; text: parent.text; font.family: Theme.fontMono; font.pixelSize: Theme.sizeMd } }

    ColumnLayout {                                       // blocks
        Layout.alignment: Qt.AlignTop
        Layout.preferredWidth: 300
        spacing: 6
        Head { text: qsTr("BLOCKS · FIRST SITS BY THE DIAL") }
        Repeater {
            model: cz.rows
            RowLayout {
                id: r
                required property string modelData
                readonly property int at: cz.on.indexOf(r.modelData)
                readonly property bool shown: r.at >= 0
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
                    text: (r.shown ? (r.at + 1) + ". " : "") + cz.names[r.modelData]
                    color: r.shown ? Theme.text : Theme.textSecondary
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
            spacing: 6
            Chip { text: qsTr("FIT"); active: cz.fit; hint: qsTr("Just long enough for the blocks"); onPicked: cz.put("fit", true) }
            Chip { text: qsTr("FIXED"); active: !cz.fit; hint: qsTr("Set the length with the slider"); onPicked: cz.put("fit", false) }
            CustomizerSlider {
                Layout.fillWidth: true
                visible: !cz.fit
                from: 600; to: 2400; step: 20; unit: "px"; displayScale: 1
                value: Number(cz.reactor.barLength) || 1400
                onMoved: v => cz.put("barLength", Math.round(v))
            }
        }
        Head { text: qsTr("DIAL · VISUALISER") }
        RowLayout {
            spacing: 6
            Chip { text: qsTr("MONOLITH"); active: cz.host.dialStyle === "monolith"; onPicked: cz.put("dial", "monolith") }
            Chip { text: qsTr("HUD"); active: cz.host.dialStyle === "hud"; onPicked: cz.put("dial", "hud") }
            Chip { text: qsTr("RECORD"); active: cz.host.dialStyle === "vinyl"; onPicked: cz.put("dial", "vinyl") }
            Item { implicitWidth: 10 }
            Repeater {
                model: G.visModes
                Chip {
                    required property string modelData
                    text: modelData.toUpperCase()
                    active: cz.host.visStyle === modelData
                    onPicked: cz.put("visStyle", modelData)
                }
            }
        }
        Head { text: qsTr("TRIGGER") }
        RowLayout {
            id: trigRow
            spacing: 6
            readonly property string cur: cz.reactor.trigger === "hover+click" ? "hover+click" : "click"
            Chip { text: qsTr("CLICK"); active: trigRow.cur === "click"; hint: qsTr("Open the bar on a click only"); onPicked: cz.put("trigger", "click") }
            Chip { text: qsTr("HOVER+CLICK"); active: trigRow.cur === "hover+click"; hint: qsTr("Hovering the dial peeks the bar; a click pins it"); onPicked: cz.put("trigger", "hover+click") }
        }
        Head { text: qsTr("CORNER") }
        RowLayout {
            spacing: 6
            Repeater {
                model: [ { v: "top-left", t: qsTr("TOP L") }, { v: "top-right", t: qsTr("TOP R") }, { v: "bottom-left", t: qsTr("BOTTOM L") }, { v: "bottom-right", t: qsTr("BOTTOM R") } ]
                Chip {
                    required property var modelData
                    text: modelData.t
                    active: (cz.reactor.corner || "bottom-left") === modelData.v
                    onPicked: cz.put("corner", modelData.v)
                }
            }
            Item { Layout.fillWidth: true }
            Chip {
                text: qsTr("ALL SETTINGS ↗")
                hint: qsTr("Open SYS.CFG at the music dial cards")
                onPicked: { Ui.settingsTab = "panels/music"; Ui.settingsQuery = "music"; Ui.settingsOpen = true }
            }
        }
    }
}
