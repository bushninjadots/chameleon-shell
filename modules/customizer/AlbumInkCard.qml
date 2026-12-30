pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// AlbumInkCard — DESKTOP › DOCK, PET & ASH: the album cover of the song that plays, in ink on the desktop (services/AlbumInk.qml).
CustomizerCard {
    id: card
    readonly property var cfg: AlbumInk.cfg
    readonly property bool on: card.cfg.enabled
    function put(key, value) { ShellState.set("hud", "albumInk." + key, value) }
    title: qsTr("Album art in ink")
    badge: card.on ? qsTr("ON") : qsTr("OFF")
    description: qsTr("When a song plays, its cover gathers on the desktop in grains of ink. The pointer loosens it. Press and drag to move it; it stays where you put it. Tiled windows hide it; it is there on an empty workspace.")
    searchWords: "music cover song record vinyl player ink album art"

    InkOffNote {}
    TacticalToggle {
        settingsRow: true
        Layout.fillWidth: true
        label: qsTr("Album art in ink on the desktop")
        settingFile: "hud"; settingPath: "albumInk.enabled"
        checked: card.on
        onToggled: on => card.put("enabled", on)
    }
    ColumnLayout {
        visible: card.on
        Layout.fillWidth: true
        spacing: 8

        CustomizerFlowPicker {
            label: qsTr("How long it stays"); showLabel: true
            settingFile: "hud"; settingPath: "albumInk.stay"
            options: [ { v: "song", t: qsTr("UNTIL THE NEXT SONG"), hint: qsTr("It stays the whole song and changes with the next one") },
                       { v: "while", t: qsTr("FOR A WHILE"), hint: qsTr("It shows when a song starts, then leaves") },
                       { v: "wear", t: qsTr("WEARS AWAY"), hint: qsTr("It loses grains as the song goes on; the last ones fall at the end") },
                       { v: "call", t: qsTr("ONLY WHEN CALLED"), hint: qsTr("Nothing shows until the pointer touches the bottom edge of the desktop") } ]
            current: card.cfg.stay
            onChose: v => card.put("stay", v)
        }
        CustomizerNote {
            text: card.cfg.stay === "while" ? qsTr("It shows when a song starts, then leaves. Touch the bottom edge of the desktop to call it back.")
                : card.cfg.stay === "wear" ? qsTr("It loses grains as the song goes on, and the last ones fall at the end. Live radio has no end, so there it stays whole.")
                : card.cfg.stay === "call" ? qsTr("Nothing shows until the pointer touches the bottom edge of the desktop.")
                : qsTr("It stays the whole song and changes with the next one.")
        }
        CustomizerSlider {
            visible: card.cfg.stay === "while"
            Layout.fillWidth: true
            label: qsTr("Stays for")
            settingFile: "hud"; settingPath: "albumInk.secs"
            from: 4; to: 60; step: 1; unit: " s"; displayScale: 1
            value: card.cfg.secs
            onMoved: v => card.put("secs", Math.round(v))
        }
        CustomizerFlowPicker {
            label: qsTr("When the song changes"); showLabel: true
            settingFile: "hud"; settingPath: "albumInk.swap"
            options: [ { v: "turn", t: qsTr("TURNS INTO THE NEXT"), hint: qsTr("The grains of one cover become the other") },
                       { v: "leave", t: qsTr("LEAVES FIRST"), hint: qsTr("One cover goes before the next one comes") } ]
            current: card.cfg.swap
            onChose: v => card.put("swap", v)
        }
        CustomizerFlowPicker {
            label: qsTr("How it comes and goes"); showLabel: true
            settingFile: "hud"; settingPath: "albumInk.from"
            options: [ { v: "player", t: qsTr("THE MUSIC PLAYER"), hint: qsTr("It pours out of Inkwell's round cover and back into it. Without that cover it rises from the ash") },
                       { v: "ash", t: qsTr("ASH"), hint: qsTr("It rises from the bottom edge and sinks back, like the ash figure") },
                       { v: "smoke", t: qsTr("SMOKE"), hint: qsTr("It blows in on the wind and blows away again") } ]
            current: card.cfg.from
            onChose: v => card.put("from", v)
        }
        CustomizerFlowPicker {
            label: qsTr("Cover shape"); showLabel: true
            settingFile: "hud"; settingPath: "albumInk.shape"
            options: [ { v: "cover", t: qsTr("COVER") }, { v: "record", t: qsTr("RECORD"), hint: qsTr("A round record that turns while the song plays") },
                       { v: "torn", t: qsTr("TORN"), hint: qsTr("A piece with loose, uneven edges") } ]
            current: card.cfg.shape
            onChose: v => card.put("shape", v)
        }
        CustomizerSlider {
            Layout.fillWidth: true
            label: qsTr("Cover size")
            settingFile: "hud"; settingPath: "albumInk.size"
            from: 0.15; to: 0.75; step: 0.01
            value: card.cfg.size
            onMoved: v => card.put("size", v)
        }
        TacticalToggle {
            settingsRow: true
            Layout.fillWidth: true
            label: qsTr("Cover moves with the beat")
            settingFile: "hud"; settingPath: "albumInk.beat"
            checked: card.cfg.beat
            onToggled: on => card.put("beat", on)
        }
        TacticalToggle {
            settingsRow: true
            Layout.fillWidth: true
            label: qsTr("Ash figure steps aside while music plays")
            settingFile: "hud"; settingPath: "albumInk.alone"
            checked: card.cfg.alone
            onToggled: on => card.put("alone", on)
        }
        CustomizerMore {
            text: qsTr("Fine tuning")
            CustomizerSlider {
                Layout.fillWidth: true
                label: qsTr("Cover grain size")
                settingFile: "hud"; settingPath: "albumInk.grain"
                from: 1; to: 4; step: 0.1; unit: "%"
                value: card.cfg.grain
                valueText: card.cfg.grain.toFixed(1) + " px"
                onMoved: v => card.put("grain", v)
            }
            CustomizerSlider {
                Layout.fillWidth: true
                label: qsTr("Cover looseness")
                settingFile: "hud"; settingPath: "albumInk.loose"
                from: 0; to: 1; step: 0.05
                value: card.cfg.loose
                onMoved: v => card.put("loose", v)
            }
            CustomizerSlider {
                Layout.fillWidth: true
                label: qsTr("Cover strength")
                settingFile: "hud"; settingPath: "albumInk.power"
                from: 0.2; to: 1; step: 0.05
                value: card.cfg.power
                onMoved: v => card.put("power", v)
            }
            TacticalToggle {
                settingsRow: true
                Layout.fillWidth: true
                label: qsTr("Cover in the wallpaper's colours")
                settingFile: "hud"; settingPath: "albumInk.themed"
                checked: card.cfg.themed
                onToggled: on => card.put("themed", on)
            }
            TacticalToggle {
                settingsRow: true
                Layout.fillWidth: true
                label: qsTr("Song name under the cover")
                settingFile: "hud"; settingPath: "albumInk.named"
                checked: card.cfg.named
                onToggled: on => card.put("named", on)
            }
            TacticalToggle {
                settingsRow: true
                Layout.fillWidth: true
                label: qsTr("Cover goes away while paused")
                settingFile: "hud"; settingPath: "albumInk.rest"
                checked: card.cfg.rest
                onToggled: on => card.put("rest", on)
            }
        }
    }
}
