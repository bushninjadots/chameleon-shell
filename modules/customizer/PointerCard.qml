pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// PointerCard — SYSTEM › START & MOUSE: how large the mouse pointer is, and which one (PointerService).
CustomizerCard {
    id: card
    title: qsTr("Mouse pointer")
    searchWords: "cursor size theme arrow bigger pointer mouse"
    badge: PointerService.size + " PX"
    description: qsTr("How large the mouse pointer is, everywhere. Some apps that are open take it after you start them again.")
    Component.onCompleted: PointerService.look()
    CustomizerSlider {
        Layout.fillWidth: true
        label: qsTr("Pointer size")
        from: 16; to: 96; step: 4; unit: "px"; displayScale: 1
        settingFile: "layout"; settingPath: "pointer.size"
        value: PointerService.size
        onMoved: v => PointerService.setSize(v)
    }
    CustomizerFlowPicker {
        visible: PointerService.themes.length > 0
        label: qsTr("Pointer look"); showLabel: true
        settingFile: "layout"; settingPath: "pointer.theme"
        options: [{ v: "", t: qsTr("As it was") }].concat(PointerService.themes.map(t => ({ v: t.id, t: t.name })))
        current: PointerService.theme
        onChose: v => PointerService.setTheme(v)
    }
    CustomizerNote { visible: PointerService.error.length > 0; color: Theme.warning; text: "[!] " + PointerService.error }
}
