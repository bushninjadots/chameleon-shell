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
    function put(label, key, v) { card.ctx.risky(label, () => ShellState.set("layout", "inkwell." + key, v)) }

    title: qsTr("Inkwell music player")
    badge: card.on ? qsTr("ON") : qsTr("OFF")
    description: qsTr("A small round cover of what is playing. Point at it for the song and its buttons; the three dots hold the volume, the lists and the rest. Right-click plays or pauses, scrolling changes the volume, a middle click is for favourites, and dragging its ring, or turning the cover like a record, moves through the song. The pointer stirs the cover’s ink.")

    TacticalToggle {
        settingsRow: true
        Layout.fillWidth: true
        label: qsTr("Keep Inkwell on the desktop")
        checked: card.on
        onToggled: on => card.put(on ? "Inkwell on" : "Inkwell off", "enabled", on)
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
        options: [ { v: "top-left", t: qsTr("TOP LEFT") }, { v: "top", t: qsTr("TOP") }, { v: "top-right", t: qsTr("TOP RIGHT") },
                   { v: "bottom-left", t: qsTr("BOTTOM LEFT") }, { v: "bottom", t: qsTr("BOTTOM") }, { v: "bottom-right", t: qsTr("BOTTOM RIGHT") } ]
        current: card.inkwell.place || "bottom-left"
        onChose: v => card.put("Inkwell position", "place", v)
    }
    CustomizerPicker {
        showLabel: true
        label: qsTr("When Inkwell is closed")
        settingFile: "layout"; settingPath: "inkwell.closed"
        enabled: card.on
        opacity: enabled ? 1 : 0.5
        options: [ { v: "well", t: qsTr("SMALL COVER"), hint: qsTr("The round cover with its ring") },
                   { v: "drop", t: qsTr("INK DROP"), hint: qsTr("A very small cover that grows when you point at it") },
                   { v: "hidden", t: qsTr("NOTHING"), hint: qsTr("Nothing on the desktop until its shortcut opens it") } ]
        current: card.inkwell.closed || "well"
        onChose: v => card.put("Inkwell closed", "closed", v)
    }
    CustomizerPicker {
        showLabel: true
        label: qsTr("In the round cover")
        settingFile: "layout"; settingPath: "inkwell.show"
        options: [ { v: "cover", t: qsTr("ALBUM COVER") },
                   { v: "visuals", t: qsTr("VISUALISER"), hint: qsTr("Visuals that move with the music. They stand still while it is paused") } ]
        current: card.inkwell.show || "cover"
        onChose: v => card.put("In the round cover", "show", v)
    }
    CustomizerPicker {
        visible: card.inkwell.show === "visuals"
        showLabel: true
        label: qsTr("Look in the round cover")
        settingFile: "layout"; settingPath: "inkwell.look"
        options: V.looks(InkLevel.off).map(l => ({ v: l.id, t: l.name.toUpperCase() })).concat([{ v: "change", t: qsTr("A NEW ONE WITH EVERY SONG") }])
        current: card.inkwell.look || "tunnel"
        onChose: v => card.put("Look in the round cover", "look", v)
    }
    CustomizerPicker {
        visible: card.inkwell.show !== "visuals"
        showLabel: true
        label: qsTr("Album cover")
        settingFile: "layout"; settingPath: "inkwell.cover"
        options: [ { v: "sharp", t: qsTr("SHARP"), hint: qsTr("The real cover") },
                   { v: "ink", t: qsTr("ALWAYS INK"), hint: qsTr("The cover drawn in grains of ink; small lettering looks soft") },
                   { v: "theme", t: qsTr("THEME INK"), hint: qsTr("Ink in your theme's colours") } ]
        current: card.inkwell.cover || "sharp"
        onChose: v => card.put("Album cover", "cover", v)
    }
    CustomizerSlider {
        Layout.fillWidth: true
        settingFile: "layout"; settingPath: "inkwell.size"
        enabled: card.on && (card.inkwell.closed || "well") === "well"
        opacity: enabled ? 1 : 0.5
        label: qsTr("Closed size")
        from: 90; to: 260; step: 3; unit: "px"; displayScale: 2 / 3        // shown as the cover's width
        value: Number(card.inkwell.size) || 150
        onMoved: v => card.put("Inkwell closed size", "size", Math.round(v))
    }
    CustomizerSlider {
        Layout.fillWidth: true
        settingFile: "layout"; settingPath: "inkwell.openSize"
        label: qsTr("Open size")
        from: 360; to: 520; step: 6; unit: "px"; displayScale: 4 / 3       // shown as the lists' width
        value: Number(card.inkwell.openSize) || 480
        onMoved: v => card.put("Inkwell open size", "openSize", Math.round(v))
    }
}
