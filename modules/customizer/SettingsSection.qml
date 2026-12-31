import QtQuick
import QtQuick.Layouts

// SettingsSection — one section of a SYS.CFG tab; shown while its SectionChips strip has it open.
// Its cards (`cards`, one ColumnLayout) are built when it is first open: a page has up to five sections and you look at one.
// The search needs them all, so it lets the host build the rest (RuntimeCustomizer.leanSections), in pieces between frames.
// reveal() lets Ctrl+K open the section that holds a hit before scrolling to it.
ColumnLayout {
    id: sec
    required property var ctx
    required property string tabId
    required property string settingsSection
    property var chips: null
    property Component cards: null
    readonly property bool current: !!sec.chips && sec.chips.current === sec.settingsSection
    readonly property Item page: body.item       // the built cards, null before
    property bool _asked: false
    readonly property bool wanted: sec.current || !sec.ctx.leanSections      // once there, it stays
    onWantedChanged: if (wanted) _asked = true
    Component.onCompleted: if (wanted) _asked = true
    function reveal() { sec.ctx.showSection(sec.tabId, sec.settingsSection) }

    visible: sec.current
    Layout.fillWidth: true
    spacing: 16

    Loader {
        id: body
        Layout.fillWidth: true
        active: sec._asked
        asynchronous: sec.ctx.leanSections !== undefined && !sec.visible
        sourceComponent: sec.cards
        property bool _counted: false
        function _count(on) { if (on !== _counted && sec.ctx.sectionsBuilding !== undefined) { _counted = on; sec.ctx.sectionsBuilding += on ? 1 : -1 } }
        onStatusChanged: _count(status === Loader.Loading)
        Component.onDestruction: _count(false)
    }
}
