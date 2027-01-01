pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import "../../services/settings/Touched.js" as Touched
import "SettingsIndex.js" as SettingsIndex
import "ChipFit.js" as ChipFit
import "../../components/PlainWords.js" as Plain

// a caption (showLabel) above the options, then the options and their reset button in one row
ColumnLayout {
    id: pk
    property var options: []          // [{ v, t }]
    property var current
    signal chose(var v)

    // what Ctrl+K lists for this row ("Bar shape", "Launcher style"…). Empty = not indexed, for pickers whose
    // meaning is only the card title; without this every picker was unsearchable while the tips promise "every setting".
    property string label: ""
    // show `label` as a caption above the options: for rows that have no CustomizerLabel before them
    property bool showLabel: false
    // Optional explanation from the owning settings page; never silently change the prerequisite.
    property string unavailableReason: ""

    property string settingFile: ""
    property string settingPath: ""
    // a picker whose choice writes several keys as one unit (BAR › LAYOUT › Bar style writes barStyle + skin + bars.top.enabled)
    // supplies resetAction: resetting the single adopted path would leave the other keys behind and tear the state
    property var resetAction: null
    property bool changed: settingPath.length > 0 && !ShellState.isDefault(settingFile, settingPath)   // a unit of several keys may bind its own
    readonly property bool showReset: changed
    function resetNow() { if (pk.resetAction) pk.resetAction(); else if (settingPath) ShellState.resetValue(settingFile, settingPath) }
    // a declared settingPath is the reset target; only an undeclared picker adopts the key its write touched last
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
        if (unavailableReason.length) return
        Touched.begin(pk)
        pk.chose(v)
        Touched.end()
        if (Touched.last && !pk._pathDeclared) { pk.settingFile = Touched.last.file; pk.settingPath = Touched.last.path }
        Touched.last = null
    }

    Layout.fillWidth: true
    spacing: 3

    CustomizerLabel {
        visible: pk.showLabel && pk.label.length > 0
        // elide, never wrap: a wrapping Text in a picker that sits in a RowLayout feeds its width back into its height
        Layout.fillWidth: true; Layout.preferredWidth: 0; elide: Text.ElideRight
        text: pk.label
        color: Theme.text; font.pixelSize: Theme.sizeText
    }
    RowLayout {
        Layout.fillWidth: true
        spacing: 4

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: Math.max(28, seg.implicitHeight + 4)   // more than one row when the options do not fit in one
            enabled: !pk.unavailableReason.length
            radius: Theme.corner(6)
            color: Theme.base
            border.width: 0

            GridLayout {
                id: seg
                anchors.fill: parent
                anchors.margins: 2
                rowSpacing: 2; columnSpacing: 2
                columns: fit.columns
                // a row built inside an async Loader counts its chips before they exist: measure again as each one arrives
                property int built: 0
                readonly property var fit: {
                    seg.built
                    const need = []
                    for (let i = 0; i < segRep.count; i++) { const c = segRep.itemAt(i); if (c) need.push(c.captionWidth + c.captionPad) }
                    return ChipFit.fit(need, seg.width, 2)
                }

                Repeater {
                    id: segRep
                    model: pk.options
                    onItemAdded: seg.built++
                    CustomizerChoice {
                        required property var modelData
                        segmented: true
                        Layout.fillHeight: true
                        Layout.preferredWidth: seg.fit.cell || captionWidth + captionPad
                        text: Plain.say(modelData.t)
                        hint: modelData.hint || ""
                        active: pk.current === modelData.v
                        onPicked: pk.emitChose(modelData.v)
                    }
                }
            }
        }

        CustomizerChoice {
            visible: pk.showReset
            enabled: !pk.unavailableReason.length
            Layout.fillWidth: false
            implicitWidth: 26
            implicitHeight: 28
            text: "↺"
            hint: qsTr("Reset this setting")
            onPicked: pk.resetNow()
        }
    }
}
