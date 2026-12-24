pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services

CustomizerCard {
    id: card
    required property var tab
    title: "Bar modules"
    description: "The modules on your bar, in order. SPLIT gives one its own island. Open ✎ to style it, move it or take it off. Click a module at the bottom to add it on the right."
    badge: card.tab.activeMods.length + " ON THE BAR"
    // chameleon-66b: with the prism on (and a shape that seats it) the CENTRE list is not drawn; the faces are
    readonly property var prismCfg: card.tab.ctx.bar().prism || ({})
    readonly property bool prismReplacesCenter: card.prismCfg.enabled === true && ["cutout", "islands", "frameless"].indexOf(card.tab.ctx.bar().shape || "islands") >= 0
        RowLayout {
            visible: card.prismReplacesCenter
            Layout.fillWidth: true; spacing: 6
            CustomizerLabel {
                Layout.fillWidth: true; wrapMode: Text.Wrap
                text: qsTr("The prism is on: the modules in the centre (C) are not shown. The prism's faces show instead.")
                color: Theme.textSecondary; font.pixelSize: Theme.sizeRead
            }
            CustomizerChoice { text: qsTr("EDIT FACES"); Layout.fillWidth: false; implicitWidth: 72; onPicked: Ui.settingsTab = "bar/notch" }
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 4
            CustomizerChoice { text: "DRAG ON THE BAR"; active: Ui.editMode; onPicked: Ui.editMode = !Ui.editMode }
            CustomizerChoice { text: "+ FOLDING GROUP"; onPicked: { const res = ShellState.addExpander(card.tab.ctx.barId, "right"); if (res) card.tab.expandedModKey = res.moduleKey } }
            CustomizerChoice { text: "SPLIT ALL"; onPicked: ShellState.splitAllModules(card.tab.ctx.barId, true) }
            CustomizerChoice { text: "MERGE ALL"; onPicked: ShellState.splitAllModules(card.tab.ctx.barId, false) }
        }

        Repeater {
            model: card.tab.activeMods
            ModuleRow {
                required property var modelData
                tab: card.tab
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
                    hint: "Add " + card.tab.modLabel(modelData).toLowerCase() + " to the right section"
                    onPicked: card.tab.addMod(uChip.modelData, "right")
                }
            }
        }
    }
