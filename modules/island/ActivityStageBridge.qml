pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Hyprland
import qs.services
import qs.components
import qs.modules.activity

// ActivityStageBridge — connects ActivityService to BarPopoutStage for standard bars
// without a notch (islands, pill, full, frameless), without expanding BarPopoutStage.qml or DynamicBar.qml.
Item {
    id: bridge
    property var host: null
    visible: false

    readonly property var bar: host ? host.bar : null
    readonly property bool eligibleBar: Boolean(bar && bar.activeBar && !bar.isRuler && !bar.pillMode)
    readonly property bool onFocusedScreen: !bar || !bar.screen || !Hyprland.focusedMonitor || bar.screen.name === Hyprland.focusedMonitor.name
    // a bar with a notch grows the notch instead (bar/NotchActivity)
    readonly property bool hasNotchBay: Boolean(bar && bar.baseNotches && bar.baseNotches.length > 0)
    // the bottom bar stays quiet while the top one tells the news: one event, one pop-up
    readonly property bool topTells: Boolean(bar && bar.isBottom && ShellState.bar("top").enabled !== false && ShellState.bar("top").mode !== "off")
    readonly property bool enabledHere: eligibleBar && ActivityService.enabled && !hasNotchBay && !topTells

    UsersDemand { service: ActivityService; active: bridge.eligibleBar && ActivityService.enabled && !bridge.hasNotchBay }

    // the pop-up opens on the first sung line, so the words are looked up before it is there
    UsersDemand { service: LyricsService; active: bridge.enabledHere && bridge.onFocusedScreen && ActivityService.lyricsEnabled && ActivityService.hasEvent("music") && MprisService.playing }

    property ActivityPresence presence: ActivityPresence { on: bridge.enabledHere; bar: bridge.bar; focusedScreen: bridge.onFocusedScreen }
    readonly property bool newsHere: Boolean(bar && bar.news && bar.news.opens && bar.news.way === "panel")      // the spoken news, also with the activity pill off
    readonly property string wantMode: enabledHere && presence.phase !== "none" && (presence.isNews || !newsHere) ? presence.mode : newsHere ? "news" : "idle"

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
            // a module of the bar's middle: hang in the middle of that island, not under one of its modules
            if (a && bar.news && (wantMode === "news" || a.item.section === "center")) { bar.news.beside = a.item; host.show("activity", bar.news.handle, null, false) }
            else if (a) host.show("activity", a.item, a.host, false)
        } else if (host.open && host.current === "activity" && !host.pinned) {
            host.close()
        }
    }

    onWantModeChanged: Qt.callLater(sync)
    onEnabledHereChanged: Qt.callLater(sync)
    // what blocked the last sync clearing must re-run it; the activity island closing itself does not (no reopen loop)
    property string _lastCurrent: ""
    Connections {
        target: bridge.host
        ignoreUnknownSignals: true
        function onCurrentChanged() {
            const was = bridge._lastCurrent
            bridge._lastCurrent = bridge.host.current
            if (bridge.host.current === "" && was !== "activity") Qt.callLater(bridge.sync)
        }
    }
    Connections {
        target: bridge.bar
        ignoreUnknownSignals: true
        function onBentoViewChanged() { if (bridge.bar.bentoView === "") Qt.callLater(bridge.sync) }
        function onHerdrPinnedChanged() { if (!bridge.bar.herdrPinned) Qt.callLater(bridge.sync) }
    }
}
