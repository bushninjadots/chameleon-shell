pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services

CustomizerCard {
    id: card
    required property var tab
    title: "Bar modules"
    description: card.corners ? qsTr("The modules in the four screen corners. Open ✎ to change one, or All modules at once to change them together. Click a module at the bottom to add it to the bottom right corner.")
        : qsTr("The modules on this bar, in order. Split gives one its own island. Open ✎ to change one: its shape, border, colours and fill. All modules at once changes them together. Click a module at the bottom to add it at the end.")
    readonly property bool corners: card.tab.onCorners
    readonly property string barId: card.corners ? "corner" : card.tab.modulesOn
    badge: card.tab.activeMods.length + (card.corners ? " in the corners" : " on the bar")
    // chameleon-66b: with the prism on (and a shape that seats it) the CENTRE list is not drawn; the faces are
    readonly property var prismCfg: card.tab.ctx.bar().prism || ({})
    readonly property bool prismReplacesCenter: card.barId === "top" && card.prismCfg.enabled === true && ["cutout", "islands", "frameless"].indexOf(card.tab.ctx.bar().shape || "islands") >= 0
        CustomizerFlowPicker {
            showLabel: true
            label: qsTr("Show the modules on")
            options: card.tab.modulePlaces
            current: card.tab.modulesOn
            onChose: v => { card.tab.expandedModKey = ""; card.tab.modulesOn = v }
        }
        RowLayout {
            visible: card.prismReplacesCenter
            Layout.fillWidth: true; spacing: 6
            CustomizerLabel {
                Layout.fillWidth: true; wrapMode: Text.Wrap
                text: qsTr("The prism is on: the modules in the centre (C) are not shown. The prism's faces show instead.")
                color: Theme.textSecondary; font.pixelSize: Theme.sizeText
            }
            CustomizerChoice { text: qsTr("Edit faces"); Layout.fillWidth: false; implicitWidth: 72; onPicked: Ui.settingsTab = "bar/notch" }
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 4
            CustomizerChoice { text: "Drag on the bar"; active: Ui.editMode; onPicked: Ui.editMode = !Ui.editMode }
            CustomizerChoice { visible: !card.corners; text: "+ Folding group"; onPicked: { const res = ShellState.addExpander(card.barId, card.tab.addSection); if (res) card.tab.expandedModKey = res.moduleKey } }
            CustomizerChoice { visible: !card.corners; text: "Split all"; onPicked: ShellState.splitAllModules(card.barId, true) }
            CustomizerChoice { visible: !card.corners; text: "Merge all"; onPicked: ShellState.splitAllModules(card.barId, false) }
        }

        ModuleFind { card: card }
        ModuleRow {
            visible: card.tab.activeMods.length > 1
            all: true; tab: card.tab; barId: card.barId
            mk: "all"; key: ""; section: ""; parked: false
        }
        Rectangle { visible: card.tab.activeMods.length > 1; Layout.fillWidth: true; height: 1; color: Theme.hairline }
        Repeater {
            model: card.tab.activeMods
            ModuleRow {
                required property var modelData
                tab: card.tab
                barId: card.barId
                mk: modelData.mk
                key: modelData.key
                section: modelData.section
                parked: card.prismReplacesCenter && modelData.section === "center"
            }
        }

        Rectangle { visible: card.tab.unusedMods.length > 0; Layout.fillWidth: true; height: 1; color: Theme.hairline }
        Flow {
            visible: card.tab.unusedMods.length > 0; Layout.fillWidth: true; spacing: 4
            Repeater {
                model: card.tab.unusedMods
                CustomizerChoice {
                    id: uChip
                    required property string modelData
                    text: "+ " + card.tab.modLabel(modelData)
                    width: Math.max(55, captionWidth + 16)
                    height: implicitHeight
                    hint: "Add " + card.tab.modLabel(modelData).toLowerCase() + " to " + (card.corners ? "the bottom right corner" : "the end of this bar")
                    onPicked: card.tab.addMod(uChip.modelData)
                }
            }
        }
    }
