import QtQuick
import QtQuick.Layouts
import qs.services

// SettingsSection — one section of a SYS.CFG tab; shown while its SectionChips strip has it open.
// reveal() lets Ctrl+K open the section that holds a hit before scrolling to it.
ColumnLayout {
    id: sec
    required property var ctx
    required property string tabId
    required property string settingsSection
    property var chips: null
    function reveal() { sec.ctx.showSection(sec.tabId, sec.settingsSection) }

    visible: !!sec.chips && sec.chips.current === sec.settingsSection
    Layout.fillWidth: true
    spacing: Theme.spaceXl
}
