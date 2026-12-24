pragma ComponentBehavior: Bound
import QtQuick
import qs.services

// InkLevelCard — DESKTOP › BACKDROPS: one setting for all the ink in the shell (services/InkLevel.qml).
CustomizerCard {
    title: qsTr("Ink")
    badge: InkLevel.level.toUpperCase()
    description: qsTr("One setting for all the ink: music player, notes, lock screen, visualiser, Stash, bar line, ash figure, launcher and backdrops. Your settings for each of them are kept.")
    CustomizerPicker {
        label: qsTr("Amount of ink")
        settingFile: "layout"
        settingPath: "inkLevel"
        options: [
            { v: "full", t: qsTr("FULL"), hint: qsTr("Everything as it was designed") },
            { v: "light", t: qsTr("LIGHT"), hint: qsTr("Half the grains, for a slower graphics card or a laptop") },
            { v: "off", t: qsTr("OFF"), hint: qsTr("No ink. Panels still open and close smoothly") }
        ]
        current: InkLevel.level
        onChose: v => ShellState.set("layout", "inkLevel", v)
    }
}
