pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "../../services/state"
import "../customizer/Looks.js" as Looks

// ApartLooks — the whole looks, as words at the lower left. One click puts one on, with the ten seconds to go back.
Column {
    id: root
    required property var stage
    readonly property string inUse: (ShellState.layout || {}).look || ""
    property int since: 0
    readonly property var watched: [ShellState.layout, ShellState.geometry, visible]
    onWatchedChanged: if (visible) count.restart()
    PresetLoader { id: presets }
    Timer { id: count; interval: 400; onTriggered: root.since = Math.max(0, presets.changes(root.inUse, ShellState)) }
    function said(t) { return t === t.toUpperCase() ? t.charAt(0) + t.slice(1).toLowerCase() : t }
    spacing: 2
    Text { x: 4; bottomPadding: 6; text: qsTr("Whole looks"); color: Theme.textSecondary; font { family: Theme.font; pixelSize: Theme.sizeText } }
    Repeater {
        model: Looks.EVERYDAY.concat(Looks.THEMED)
        ApartWord {
            required property var modelData
            text: root.said(modelData.t)
            hint: modelData.h || modelData.d
            strong: root.inUse === modelData.v
            note: !strong ? "" : root.since === 0 ? qsTr("in use") : root.since === 1 ? qsTr("1 change since") : qsTr("%1 changes since").arg(root.since)
            onPicked: root.stage.host.previewPreset(modelData.v, modelData.t)
        }
    }
    Item { width: 1; height: 8 }
    ApartWord { text: qsTr("Your skins"); hint: qsTr("Save how your desktop looks now, wallpaper and all"); onPicked: Ui.skinsOpen = true }
    ApartWord { text: qsTr("Quick switches"); hint: qsTr("The things you change most, on one page"); onPicked: root.stage.whole() }
}
