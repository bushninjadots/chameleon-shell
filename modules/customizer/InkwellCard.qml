pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import "../visuals/Visuals.js" as V

// InkwellCard — PANELS › MUSIC: Inkwell, the music player (modules/inkwell). Turning it off here only removes the closed
// player from the desktop: its shortcut still opens it.
CustomizerCard {
    id: card
    required property var ctx
    readonly property var inkwell: (ShellState.layout || {}).inkwell || ({})
    readonly property bool on: card.inkwell.enabled === true
    function put(key, v) { ShellState.set("layout", "inkwell." + key, v) }

    title: qsTr("Inkwell music player")
    badge: card.on ? qsTr("On") : qsTr("Off")
    description: qsTr("A small round cover of what is playing. Point at it for the song and its buttons; the three dots hold the volume, the lists and the rest. Right-click plays or pauses, scrolling changes the volume, a middle click is for favourites, and dragging its ring, or turning the cover like a record, moves through the song. The pointer stirs the cover’s ink.")

    TacticalToggle {
        settingsRow: true
        Layout.fillWidth: true
        label: qsTr("Keep Inkwell on the desktop")
        checked: card.on
        onToggled: on => card.put("enabled", on)
    }
    CustomizerLabel {
        visible: !card.on
        Layout.fillWidth: true; wrapMode: Text.Wrap
        text: qsTr("Its keyboard shortcut still opens it while this is off.")
        color: Theme.textSecondary; font.pixelSize: Theme.sizeText
    }
    CustomizerPicker {
        showLabel: true
        label: qsTr("Inkwell position")
        settingFile: "layout"; settingPath: "inkwell.place"
        options: [ { v: "top-left", t: qsTr("Top left") }, { v: "top", t: qsTr("Top") }, { v: "top-right", t: qsTr("Top right") },
                   { v: "bottom-left", t: qsTr("Bottom left") }, { v: "bottom", t: qsTr("Bottom") }, { v: "bottom-right", t: qsTr("Bottom right") } ]
        current: card.inkwell.place || "bottom-left"
        onChose: v => card.put("place", v)
    }
    CustomizerPicker {
        showLabel: true
        label: qsTr("When Inkwell is closed")
        settingFile: "layout"; settingPath: "inkwell.closed"
        enabled: card.on
        opacity: enabled ? 1 : 0.5
        options: [ { v: "well", t: qsTr("Small cover"), hint: qsTr("The round cover with its ring") },
                   { v: "drop", t: qsTr("Ink drop"), hint: qsTr("A very small cover that grows when you point at it") },
                   { v: "hidden", t: qsTr("Nothing"), hint: qsTr("Nothing on the desktop until its shortcut opens it") } ]
        current: card.inkwell.closed || "well"
        onChose: v => card.put("closed", v)
    }
    CustomizerPicker {
        showLabel: true
        label: qsTr("In the round cover")
        settingFile: "layout"; settingPath: "inkwell.show"
        options: [ { v: "cover", t: qsTr("Album cover") },
                   { v: "visuals", t: qsTr("Visualiser"), hint: qsTr("Visuals that move with the music. They stand still while it is paused") } ]
        current: card.inkwell.show || "cover"
        onChose: v => card.put("show", v)
    }
    CustomizerPicker {
        visible: card.inkwell.show === "visuals"
        showLabel: true
        label: qsTr("Look in the round cover")
        settingFile: "layout"; settingPath: "inkwell.look"
        options: V.looks(InkLevel.off).map(l => ({ v: l.id, t: l.name.toUpperCase() })).concat([{ v: "change", t: qsTr("A new one with every song") }])
        current: card.inkwell.look || "tunnel"
        onChose: v => card.put("look", v)
    }
    CustomizerPicker {
        visible: card.inkwell.show !== "visuals"
        showLabel: true
        label: qsTr("Album cover")
        settingFile: "layout"; settingPath: "inkwell.cover"
        options: [ { v: "sharp", t: qsTr("Sharp"), hint: qsTr("The real cover") },
                   { v: "ink", t: qsTr("Always ink"), hint: qsTr("The cover drawn in grains of ink; small lettering looks soft") },
                   { v: "theme", t: qsTr("Theme ink"), hint: qsTr("Ink in your theme's colours") } ]
        current: card.inkwell.cover || "sharp"
        onChose: v => card.put("cover", v)
    }
    CustomizerSlider {
        Layout.fillWidth: true
        settingFile: "layout"; settingPath: "inkwell.size"
        enabled: card.on && (card.inkwell.closed || "well") === "well"
        opacity: enabled ? 1 : 0.5
        label: qsTr("Closed size")
        from: 90; to: 260; step: 3; unit: "px"; displayScale: 2 / 3        // shown as the cover's width
        value: Number(card.inkwell.size) || 150
        onMoved: v => card.put("size", Math.round(v))
    }
    CustomizerSlider {
        Layout.fillWidth: true
        settingFile: "layout"; settingPath: "inkwell.openSize"
        label: qsTr("Open size")
        from: 360; to: 520; step: 6; unit: "px"; displayScale: 4 / 3       // shown as the lists' width
        value: Number(card.inkwell.openSize) || 480
        onMoved: v => card.put("openSize", Math.round(v))
    }
}
