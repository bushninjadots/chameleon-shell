pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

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
    description: qsTr("A dial of ink that draws the cover of what is playing. Click it to open it, right-click to play or pause, scroll to change the volume, middle-click for favourites. Open, drag its ring to move through the song and pick another from the wheel.")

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
        color: Theme.textSecondary; font.pixelSize: Theme.sizeRead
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
        options: [ { v: "well", t: qsTr("SMALL COVER"), hint: qsTr("The whole player, small, with the cover") },
                   { v: "drop", t: qsTr("INK DROP"), hint: qsTr("A small drop of ink; point at it for the song’s name") },
                   { v: "hidden", t: qsTr("NOTHING"), hint: qsTr("Nothing on the desktop until its shortcut opens it") } ]
        current: card.inkwell.closed || "well"
        onChose: v => card.put("Inkwell closed", "closed", v)
    }
    CustomizerPicker {
        showLabel: true
        label: qsTr("Inkwell opens on")
        settingFile: "layout"; settingPath: "inkwell.trigger"
        enabled: card.on && card.inkwell.closed !== "hidden"
        opacity: enabled ? 1 : 0.5
        options: [ { v: "click", t: qsTr("CLICK") }, { v: "hover+click", t: qsTr("HOVER OR CLICK") } ]
        current: card.inkwell.trigger || "click"
        onChose: v => card.put("Inkwell opens on", "trigger", v)
    }
    CustomizerPicker {
        showLabel: true
        label: qsTr("Album cover")
        settingFile: "layout"; settingPath: "inkwell.cover"
        options: [ { v: "sharp", t: qsTr("SHARP"), hint: qsTr("Ink while something moves, then it settles into the real cover") },
                   { v: "ink", t: qsTr("ALWAYS INK"), hint: qsTr("The cover stays drawn in ink; small lettering looks soft") },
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
        from: 90; to: 260; step: 2; unit: "px"; displayScale: 1
        value: Number(card.inkwell.size) || 150
        onMoved: v => card.put("Inkwell closed size", "size", Math.round(v))
    }
    CustomizerSlider {
        Layout.fillWidth: true
        settingFile: "layout"; settingPath: "inkwell.openSize"
        label: qsTr("Open size")
        from: 360; to: 520; step: 4; unit: "px"; displayScale: 1
        value: Number(card.inkwell.openSize) || 480
        onMoved: v => card.put("Inkwell open size", "openSize", Math.round(v))
    }
}
