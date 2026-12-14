pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Hyprland
import qs.services
import qs.components
import "../../services/ActivityLogic.js" as AL

// ActivityStageBridge — connects ActivityService to BarPopoutStage for standard bars
// (islands, pill, notch, full) without expanding BarPopoutStage.qml or DynamicBar.qml.
Item {
    id: bridge
    property var host: null
    visible: false

    readonly property var bar: host ? host.bar : null
    readonly property bool eligibleBar: Boolean(bar && bar.activeBar && !bar.isRuler && !bar.pillMode)
    readonly property bool onFocusedScreen: !bar || !bar.screen || !Hyprland.focusedMonitor || bar.screen.name === Hyprland.focusedMonitor.name
    readonly property bool enabledHere: eligibleBar && ActivityService.enabled && onFocusedScreen

    readonly property bool hasNotchBay: Boolean(bar && bar.baseNotches && bar.baseNotches.length > 0)
    readonly property var tkCfg: (bar && bar.nmCfg && bar.nmCfg.ticker) || ({})
    readonly property bool notchHandlesNotif: hasNotchBay && tkCfg.notifications !== false
    readonly property bool notchHandlesMusic: hasNotchBay && tkCfg.music !== false
    readonly property bool notchHandlesLyrics: hasNotchBay && (tkCfg.lyrics === true || tkCfg.music !== false)
    readonly property var bridgeEvents: ActivityService.events.filter(k =>
        !(k === "notifications" && notchHandlesNotif) && !(k === "music" && notchHandlesMusic))

    UsersDemand { service: ActivityService; active: bridge.eligibleBar && ActivityService.enabled }

    readonly property string wantMode: enabledHere ? AL.resolveState({
        expanded: false,
        events: bridge.bridgeEvents,
        transientKind: ActivityService.transientKind,
        transientUrgency: ActivityService.transientUrgency,
        isFocused: bridge.onFocusedScreen,
        hovered: false,
        expandMedia: ContextProfile.expandMedia,
        lyricsEnabled: ActivityService.lyricsEnabled && !bridge.notchHandlesLyrics,
        hasLyric: Boolean(LyricsService.current),
        hasPlayer: MprisService.hasPlayer,
        playing: MprisService.playing,
        recording: ActivityService.recording,
        herdrWaiting: ActivityService.herdrWaiting,
        activeTransfer: Boolean(ActivityService.transferState),
        activeTimerText: ActivityService.activeTimerText
    }) : "idle"

    function resolveAnchor() {
        const list = (host && host.triggers) || []
        return list.find(t => t.name === "time" && t.item && t.item.visible)
            || list.find(t => t.name === "player" && t.item && t.item.visible)
            || list.find(t => t.item && t.item.visible)
            || null
    }

    function sync() {
        if (!host || !bar) return
        if (wantMode !== "idle" && !Ui.editMode) {
            if (host.open && host.current !== "activity") return
            if ((bar.bentoView || "") !== "" || bar.herdrPinned) return
            const a = resolveAnchor()
            if (a) host.show("activity", a.item, a.host, false)
        } else if (host.open && host.current === "activity" && !host.pinned) {
            host.close()
        }
    }

    onWantModeChanged: Qt.callLater(sync)
    onEnabledHereChanged: Qt.callLater(sync)
}
