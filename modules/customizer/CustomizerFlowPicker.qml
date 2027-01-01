pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import "../../services/settings/Touched.js" as Touched
import "SettingsIndex.js" as SettingsIndex
import "../../components/PlainWords.js" as Plain

// CustomizerFlowPicker — the CustomizerPicker contract (options / current / reset / Ctrl+K registration) with
// wrapping chips, for option sets too wide for one row: the nine wallpaper colour styles overflowed the panel.
ColumnLayout {
    id: pk
    property var options: []          // [{ v, t }]
    property var current
    signal chose(var v)

    // what Ctrl+K lists for this row ("Wallpaper colour style")
    property string label: ""
    // show `label` as a caption on its own line above the chips. It sits outside the Flow: a caption as wide as
    // the Flow inside it fed its width back into nested layouts and hung the shell
    property bool showLabel: false
    property string settingFile: ""
    property string settingPath: ""
    property var resetAction: null
    readonly property bool showReset: settingPath.length > 0 && !ShellState.isDefault(settingFile, settingPath)
    function resetNow() { if (pk.resetAction) pk.resetAction(); else if (settingPath) ShellState.resetValue(settingFile, settingPath) }
    property bool _pathDeclared: false
    Component.onDestruction: Ui.unregisterSettingsEntry(pk)
    Component.onCompleted: {
        _pathDeclared = settingPath.length > 0
        if (pk.label.length === 0) return
        let p = pk.parent, card = "", tab = "", cardItem = null
        while (p && (!card || !tab)) {
            if (!card && p.settingsCard !== undefined) { card = p.settingsCard; cardItem = p }
            if (!tab && p.settingsTab !== undefined) tab = p.settingsTab
            p = p.parent
        }
        if (!card || !tab) return
        const values = (pk.options || []).map(o => o.t).join(" ")
        Ui.registerSettingsEntry({ tab: tab, section: SettingsIndex.sectionOf(pk), card: card, label: pk.label, kind: "picker",
                            keywords: card + " " + pk.label + " " + values, item: pk, cardItem: cardItem })
    }
    function emitChose(v) {
        Touched.begin(pk)
        pk.chose(v)
        Touched.end()
        if (Touched.last && !pk._pathDeclared) { pk.settingFile = Touched.last.file; pk.settingPath = Touched.last.path }
        Touched.last = null
    }

    Layout.fillWidth: true
    Layout.preferredWidth: 0
    spacing: 3

    CustomizerLabel {
        visible: pk.showLabel && pk.label.length > 0
        Layout.fillWidth: true; Layout.preferredWidth: 0; elide: Text.ElideRight
        text: pk.label
        color: Theme.text; font.pixelSize: Theme.sizeText
    }
    Flow {
        Layout.fillWidth: true
        Layout.preferredWidth: 0      // the layout gives the width; the chips must not feed back into it
        spacing: 3
        Repeater {
            model: pk.options
            CustomizerChoice {
                required property var modelData
                text: Plain.say(modelData.t)
                hint: modelData.hint || ""
                // chips are width-less by design (they stretch in a RowLayout); in a Flow each needs its own width
                width: Math.max(44, captionWidth + 16)
                active: pk.current === modelData.v
                onPicked: pk.emitChose(modelData.v)
            }
        }
        CustomizerChoice {
            visible: pk.showReset
            text: "↺"
            width: 24
            hint: qsTr("Reset this setting")
            onPicked: pk.resetNow()
        }
    }
}
