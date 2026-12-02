import QtQuick
import qs.services

// IslandPopupHost — lives inside a bar module and owns that module's popup (one IslandPopup file). Only one island
// popup is open at a time (Ui.islandPopup); opening one closes Bento and the media drawer on that bar first, a beat
// apart so the closing popup's focus grab is gone before ours starts (same reason as DynamicBar.popupSwap).
Item {
    id: host
    required property var module
    required property url popup
    // per instance: a bar can hold the same module twice (e.g. a hidden twin), and only the clicked one may open
    readonly property string instanceTag: Math.random().toString(36).slice(2, 8)
    readonly property string popupId: module.bar ? (module.bar.outputName || "") + "/" + module.bar.barId + "/" + module.moduleKey + "#" + instanceTag : ""
    readonly property bool open: popupId !== "" && Ui.islandPopup === popupId
    property bool keyboardOpened: false

    function toggle() {
        if (!module.bar || Ui.editMode) return
        if (open) { Ui.islandPopup = ""; return }
        keyboardOpened = !!module.bar.keyMode
        const busy = module.bar.bentoView !== "" || module.bar.drawerOpen || Ui.islandPopup !== "" || keyboardOpened
        if (module.bar.bentoView !== "") module.bar.bentoView = ""
        if (module.bar.drawerOpen) module.bar.drawerOpen = false
        Ui.islandPopup = ""
        if (busy) swap.restart()
        else Ui.islandPopup = popupId
        Ui.barKeys = ""                // the popup's focus grab takes the keyboard from the bar
    }

    width: 0; height: 0
    Timer { id: swap; interval: 90; onTriggered: Ui.islandPopup = host.popupId }
    onOpenChanged: {
        if (open) loader.setSource(host.popup, { module: host.module, keyboardOpened: host.keyboardOpened })
        else loader.source = ""
    }
    Loader {
        id: loader
        onStatusChanged: if (status === Loader.Error) { console.warn("chameleon: island popup failed to load: " + host.popup); Ui.islandPopup = "" }
    }
    Component.onDestruction: if (open) Ui.islandPopup = ""
}
