import QtQuick
import qs.services

// IslandPopupHost — lives inside a bar module and owns that module's popup.
// On top/bottom DynamicBars with a shared BarPopoutStage (`bar.popouts`), delegates to that gliding popout stage;
// on side rails / corner docks, opens an isolated IslandPopup attached to the module.
Item {
    id: host
    required property var module
    required property url popup
    property string pageKey: ""
    readonly property string instanceTag: Math.random().toString(36).slice(2, 8)
    readonly property string popupId: module.bar ? (module.bar.outputName || "") + "/" + module.bar.barId + "/" + module.moduleKey + "#" + instanceTag : ""
    readonly property bool useStage: Boolean(module && module.bar && module.bar.popouts && pageKey !== "")
    readonly property bool open: useStage
        ? (module.bar.popouts.open && module.bar.popouts.current === pageKey && module.bar.popouts.currentItem === module)
        : (popupId !== "" && Ui.islandPopup === popupId)
    property bool keyboardOpened: false

    function syncStageTrigger() {
        if (useStage) module.bar.popouts.registerTrigger(pageKey, module, host)
        else if (module && module.bar && module.bar.popouts) module.bar.popouts.unregisterTrigger(module)
    }

    property bool _pendingKb: false

    function toggle() {
        if (!module.bar || Ui.editMode) return
        if (useStage) {
            const fromKb = Boolean(module.bar.keyMode)
            const busy = module.bar.bentoView !== "" || module.bar.drawerOpen || (Ui.islandPopup !== "" && !module.bar.popouts.open)
            if (module.bar.bentoView !== "") module.bar.bentoView = ""
            if (module.bar.drawerOpen) module.bar.drawerOpen = false
            Ui.barKeys = ""
            if (busy) { _pendingKb = fromKb; stageSwap.restart() }
            else module.bar.popouts.toggle(pageKey, module, host, fromKb)
            return
        }
        if (open) { Ui.islandPopup = ""; return }
        keyboardOpened = !!module.bar.keyMode
        const busy = module.bar.bentoView !== "" || module.bar.drawerOpen || Ui.islandPopup !== "" || keyboardOpened
        if (module.bar.bentoView !== "") module.bar.bentoView = ""
        if (module.bar.drawerOpen) module.bar.drawerOpen = false
        Ui.islandPopup = ""
        if (busy) swap.restart()
        else Ui.islandPopup = popupId
        Ui.barKeys = ""
    }

    width: 0; height: 0
    onUseStageChanged: syncStageTrigger()
    onPageKeyChanged: syncStageTrigger()
    Component.onCompleted: syncStageTrigger()
    Timer { id: swap; interval: 90; onTriggered: Ui.islandPopup = host.popupId }
    Timer { id: stageSwap; interval: 85; onTriggered: if (host.useStage) host.module.bar.popouts.toggle(host.pageKey, host.module, host, host._pendingKb) }
    onOpenChanged: {
        if (useStage) return
        if (open) loader.setSource(host.popup, { module: host.module, keyboardOpened: host.keyboardOpened })
        else loader.source = ""
    }
    Loader {
        id: loader
        onStatusChanged: if (status === Loader.Error) { console.warn("chameleon: island popup failed to load: " + host.popup); Ui.islandPopup = "" }
    }
    Component.onDestruction: {
        if (module && module.bar && module.bar.popouts) module.bar.popouts.unregisterTrigger(module)
        if (!useStage && open) Ui.islandPopup = ""
    }
}
