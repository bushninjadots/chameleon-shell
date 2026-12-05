import QtQuick
import qs.components
import qs.services
import "SettingsIndex.js" as SettingsIndex

ParametricSlider {
    id: slider
    settingsRow: true
    resettable: true
    implicitWidth: 72
    wheelRequiresControl: true
    function resetNow() { if (settingPath) ShellState.resetValue(settingFile, settingPath) }
    onResetRequested: resetNow()

    Component.onCompleted: {
        let p = slider.parent, card = "", tab = "", cardItem = null
        while (p && (!card || !tab)) {
            if (!card && p.settingsCard !== undefined) { card = p.settingsCard; cardItem = p }
            if (!tab && p.settingsTab !== undefined) tab = p.settingsTab
            p = p.parent
        }
        if (card && tab && slider.label) SettingsIndex.add({ tab: tab, section: SettingsIndex.sectionOf(slider), card: card, label: slider.label, kind: "slider",
                                                           keywords: card + " " + slider.label, item: slider, cardItem: cardItem })
    }
}
