pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// ShadowLifeCard — THEME › SHADOWS: how alive the shadows are. One choice sets the four below it (services/ShadowLight.qml).
CustomizerCard {
    id: card
    readonly property string mood: ShadowLight.mood
    readonly property bool calm: ShadowLight.calm
    title: qsTr("Living shadows")
    searchWords: "mouse pointer light lamp smoke part rise lift music beat sun day time alive gentle still shadow"
    description: qsTr("What the shadows do when you move the mouse, play music, or as the day goes by.")
    badge: calm ? qsTr("Resting") : mood ? mood.toUpperCase() : qsTr("Your mix")

    CustomizerPicker {
        showLabel: true
        label: qsTr("How alive")
        options: [ { v: "still", t: qsTr("Still") }, { v: "gentle", t: qsTr("Gentle") }, { v: "alive", t: qsTr("Alive") } ]
        current: card.mood
        onChose: v => ShadowLight.setMood(v)
        changed: current !== "alive"
        resetAction: () => ShadowLight.setMood("alive")
    }
    CustomizerNote {
        text: card.mood === "still" ? qsTr("The shadows fall straight down and never move.")
            : card.mood === "gentle" ? qsTr("The shadows fall away from the mouse, and a widget rises when you point at it.")
            : card.mood === "alive" ? qsTr("Gentle, and the shadows also open like smoke around the mouse and move with the music.")
            : qsTr("Your own mix of the four settings below.")
    }
    CustomizerPicker {
        showLabel: true
        label: qsTr("Where the light comes from")
        options: [ { v: "above", t: qsTr("Above") }, { v: "mouse", t: qsTr("The mouse") }, { v: "day", t: qsTr("Time of day") } ]
        current: Shadows.cfg.light
        settingFile: "layout"; settingPath: "shadows.light"
        onChose: v => Shadows.set("light", v)
    }
    CustomizerNote {
        text: Shadows.cfg.light === "day" ? qsTr("Long shadows in the morning and evening, short ones at noon, faint ones at night. App windows follow it too, on a bright wallpaper.")
            : Shadows.cfg.light === "above" ? qsTr("Shadows fall straight down, like under a ceiling light.")
            : qsTr("The mouse is a lamp: every widget's shadow falls away from it. On a dark wallpaper it also lights the ground. App windows can't follow the mouse, so theirs fall straight down.")
    }
    TacticalToggle { settingsRow: true; label: qsTr("Shadows open around the mouse"); settingFile: "layout"; settingPath: "shadows.part"
                     checked: Shadows.cfg.part !== false; onToggled: on => Shadows.set("part", on) }
    TacticalToggle { settingsRow: true; label: qsTr("Widgets rise under the mouse"); settingFile: "layout"; settingPath: "shadows.rise"
                     checked: Shadows.cfg.rise !== false; onToggled: on => Shadows.set("rise", on) }
    TacticalToggle { settingsRow: true; label: qsTr("Shadows move with the music"); settingFile: "layout"; settingPath: "shadows.music"
                     checked: Shadows.cfg.music !== false; onToggled: on => Shadows.set("music", on) }
    CustomizerNote { visible: card.calm; text: qsTr("Reduced motion or safe mode is on, so the shadows rest until you turn it off.") }
    CustomizerNote { visible: !card.calm && InkLevel.plain && (Shadows.cfg.part !== false || Shadows.cfg.music !== false); text: qsTr("Opening around the mouse and moving with the music rest while ink effects are off (Theme › Ink).") }
}
