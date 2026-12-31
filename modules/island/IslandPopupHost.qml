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

    readonly property bool moduleVisible: Boolean(module && module.effectiveVisible !== false)

    function syncStageTrigger() {
        if (useStage && moduleVisible) module.bar.popouts.registerTrigger(pageKey, module, host)
        else if (module && module.bar && module.bar.popouts) module.bar.popouts.unregisterTrigger(module)
    }

    onModuleVisibleChanged: syncStageTrigger()

    property bool _pendingKb: false

    function toggle() {
        if (!module.bar || Ui.editMode) return
        if (useStage) {
            if (stageSwap.running) { stageSwap.stop(); return }   // a second click inside the swap window cancels it
            const fromKb = Boolean(module.bar.keyMode)
            const busy = module.bar.bentoView !== "" || (Ui.islandPopup !== "" && !module.bar.popouts.open)
            if (module.bar.bentoView !== "") {   // animated close where the bar has one; rails/docks cut
                if (typeof module.bar.toggleBento === "function") { if (!(module.bar.bentoPanel && module.bar.bentoPanel.closing)) module.bar.toggleBento(module.bar.bentoView) }
                else module.bar.bentoView = ""
            }
            Ui.barKeys = ""
            if (busy) { _pendingKb = fromKb; stageSwap.restart() }
            else module.bar.popouts.toggle(pageKey, module, host, fromKb)
            return
        }
        if (swap.running) { swap.stop(); return }               // a second click inside the swap window cancels it
        if (open) { Ui.islandPopup = ""; return }
        keyboardOpened = !!module.bar.keyMode
        // straight from one panel to the next; the keyboard and the Control Center first let go of what they hold
        if (module.bar.bentoView === "" && !keyboardOpened) { Ui.islandPopup = popupId; Ui.barKeys = ""; return }
        if (module.bar.bentoView !== "") module.bar.bentoView = ""
        Ui.islandPopup = ""
        swap.restart()
        Ui.barKeys = ""
    }

    width: 0; height: 0
    onUseStageChanged: syncStageTrigger()
    onPageKeyChanged: syncStageTrigger()
    Component.onCompleted: syncStageTrigger()
    // deferred opens never override a popup the user opened meanwhile (another island clicked inside the window)
    Timer { id: swap; interval: 90; onTriggered: if (!Ui.editMode && Ui.islandPopup === "") Ui.islandPopup = host.popupId }
    Timer {
        id: stageSwap
        interval: 85
        onTriggered: {
            if (Ui.editMode || !host.useStage) return
            const st = host.module.bar.popouts
            if (st.open && st.pinned && st.currentItem !== host.module) return
            st.toggle(host.pageKey, host.module, host, host._pendingKb)
        }
    }
    onOpenChanged: {
        if (useStage) return
        const it = loader.item
        if (open) {
            if (it && it.leaving) { it.keyboardOpened = host.keyboardOpened; it.undismiss(); return }   // reopened while fading out
            loader.setSource(host.popup, { module: host.module, keyboardOpened: host.keyboardOpened })
        } else if (it && typeof it.dismiss === "function" && !Theme.reducedMotion) {
            it.dismiss(() => { if (!host.open) loader.source = "" })   // fade out, then unload (matches the stage's animated close)
        } else loader.source = ""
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
