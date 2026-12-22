pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import qs.modules.customizer
import "../../reactor/ReactorGeom.js" as G

// PenReactorBarCard — what the music dial's bar holds and how long it is: each block (now playing, controls, visualiser,
// lists) on or off and in any order (layout.reactor.sections), and the length: a fixed one, or FIT to the blocks shown.
// The bar always keeps at least one block.
CustomizerCard {
    id: card
    required property var ctx
    readonly property var reactor: (ShellState.layout || {}).reactor || ({})
    readonly property var on: G.normSections(card.reactor.sections)
    readonly property var rows: card.on.concat(G.SECTIONS.filter(k => card.on.indexOf(k) < 0))
    readonly property var names: ({ meta: qsTr("Now playing"), transport: qsTr("Playback controls + seek"), vis: qsTr("Visualiser"), tabs: qsTr("Lists: up next, playlists, songs, favs, artist") })
    readonly property var fitting: G.shownSections(card.reactor.sections, Number(card.reactor.barLength) || 1400)
    readonly property bool fit: card.reactor.fit === true
    function put(list) { ShellState.set("layout", "reactor.sections", list) }

    title: "Music bar"
    badge: card.on.length + "/" + G.SECTIONS.length + " · " + (card.fit ? "FIT" : (Number(card.reactor.barLength) || 1400) + " PX")
    description: "Pick the blocks the music dial's bar shows and their order (top = nearest the dial). FIT sizes the bar to them. The ⚙ beside the open dial has the same controls."
    visible: card.reactor.enabled === true

    Repeater {
        model: card.rows
        RowLayout {
            id: r
            required property int index
            required property string modelData
            readonly property bool shown: card.on.indexOf(r.modelData) >= 0
            readonly property int at: card.on.indexOf(r.modelData)
            Layout.fillWidth: true
            spacing: 6
            TacticalToggle {
                checked: r.shown
                interactive: !(r.shown && card.on.length === 1)
                onToggled: next => card.put(next ? card.on.concat([r.modelData]) : card.on.filter(k => k !== r.modelData))
            }
            CustomizerLabel {
                Layout.fillWidth: true
                text: (r.shown ? (r.at + 1) + ". " : "") + card.names[r.modelData] + (r.shown && !card.fit && card.fitting.indexOf(r.modelData) < 0 ? qsTr(" · needs a longer bar") : "")
                color: r.shown ? Theme.text : Theme.textSecondary
                wrapMode: Text.WordWrap
            }
            CustomizerChoice {
                Layout.fillWidth: false
                implicitWidth: 22
                text: "▲"
                hint: qsTr("Move nearer the dial")
                interactive: r.shown && r.at > 0
                onPicked: card.put(G.moveSection(card.on, r.modelData, -1))
            }
            CustomizerChoice {
                Layout.fillWidth: false
                implicitWidth: 22
                text: "▼"
                hint: qsTr("Move further from the dial")
                interactive: r.shown && r.at < card.on.length - 1
                onPicked: card.put(G.moveSection(card.on, r.modelData, 1))
            }
        }
    }
    CustomizerPicker {
        showLabel: true
        label: qsTr("Visualiser style")
        visible: card.on.indexOf("vis") >= 0
        options: G.visModes.map(v => ({ v: v, t: v.toUpperCase() }))
        current: card.reactor.visStyle || "dots"
        onChose: v => ShellState.set("layout", "reactor.visStyle", v)
    }
    CustomizerPicker {
        showLabel: true
        label: qsTr("Bar length mode")
        options: [ { v: "fit", t: "FIT TO BLOCKS" }, { v: "fixed", t: "FIXED LENGTH" } ]
        current: card.fit ? "fit" : "fixed"
        onChose: v => ShellState.set("layout", "reactor.fit", v === "fit")
    }
    CustomizerSlider {
        Layout.fillWidth: true
        visible: !card.fit
        label: "Bar length"
        from: 600; to: 2400; step: 20; unit: "px"; displayScale: 1
        value: Number(card.reactor.barLength) || 1400
        onMoved: v => card.ctx.risky("Reactor bar length", () => ShellState.set("layout", "reactor.barLength", Math.round(v)))
    }
}
