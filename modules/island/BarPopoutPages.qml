pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.modules.games

// BarPopoutPages — the lazy popout bodies and their components, extracted from BarPopoutStage (ceiling trim).
// The host is the stage; the pages stay inside its panel FocusScope so focus/escape behave exactly as before.
Item {
    id: pages
    required property var host
    anchors.fill: parent

    readonly property var _pages: ({ time: timePage, volume: volumePage, net: netPage, player: playerPage, overview: overviewPage, battery: batteryPage, activity: activityPage, weather: weatherPage, notifications: notificationsPage, power: powerPage, record: recordPage, games: gamesPage })
    function pageFor(name) { return _pages[name] || null }   // built once: trackPointer calls this on every pointer move

    // build the pages this bar can open one at a time while nothing moves, so the first opening does not wait for one
    readonly property string coldName: { const t = host.triggers.find(e => { const p = pageFor(e.name); return p && !p.prepared }); return t ? t.name : "" }
    Timer { interval: 1500; repeat: true; running: pages.coldName !== "" && pages.host.reveal <= 0 && !Ui.editMode; onTriggered: pages.pageFor(pages.coldName).prepared = true }

    Loader {
        active: (ShellState.layout.activityPill || {}).enabled === true || NewsService.enabled && NewsVoice.chosen !== "off"      // or the spoken news
        source: active ? Qt.resolvedUrl("ActivityStageBridge.qml") : ""
        onLoaded: if (item) item.host = pages.host
    }

    BarPopoutPage { id: timePage; name: "time"; popouts: pages.host; maxBodyH: pages.host.maxBodyH; maxPanelH: pages.host.maxPanelH; bodyComponent: timeComp }
    BarPopoutPage { id: volumePage; name: "volume"; popouts: pages.host; maxBodyH: pages.host.maxBodyH; maxPanelH: pages.host.maxPanelH; bodyComponent: volumeComp }
    BarPopoutPage { id: netPage; name: "net"; popouts: pages.host; maxBodyH: pages.host.maxBodyH; maxPanelH: pages.host.maxPanelH; bodyComponent: netComp }
    BarPopoutPage { id: playerPage; name: "player"; popouts: pages.host; maxBodyH: pages.host.maxBodyH; maxPanelH: pages.host.maxPanelH; bodyComponent: playerComp }
    BarPopoutPage { id: overviewPage; name: "overview"; popouts: pages.host; maxBodyH: pages.host.maxBodyH; maxPanelH: pages.host.maxPanelH; bodyComponent: overviewComp }
    BarPopoutPage { id: batteryPage; name: "battery"; popouts: pages.host; maxBodyH: pages.host.maxBodyH; maxPanelH: pages.host.maxPanelH; bodyComponent: batteryComp }
    BarPopoutPage { id: activityPage; name: "activity"; popouts: pages.host; maxBodyH: pages.host.maxBodyH; maxPanelH: pages.host.maxPanelH; bodyComponent: activityComp }
    BarPopoutPage { id: weatherPage; name: "weather"; popouts: pages.host; maxBodyH: pages.host.maxBodyH; maxPanelH: pages.host.maxPanelH; bodyComponent: weatherComp }

    BarPopoutPage { id: notificationsPage; name: "notifications"; popouts: pages.host; maxBodyH: pages.host.maxBodyH; maxPanelH: pages.host.maxPanelH; bodyComponent: notificationsComp }
    BarPopoutPage { id: powerPage; name: "power"; popouts: pages.host; maxBodyH: pages.host.maxBodyH; maxPanelH: pages.host.maxPanelH; bodyComponent: powerComp }

    BarPopoutPage { id: recordPage; name: "record"; popouts: pages.host; maxBodyH: pages.host.maxBodyH; maxPanelH: pages.host.maxPanelH; bodyComponent: recordComp }

    BarPopoutPage { id: gamesPage; name: "games"; popouts: pages.host; maxBodyH: pages.host.maxBodyH; maxPanelH: pages.host.maxPanelH; bodyComponent: gamesComp }

    Component { id: gamesComp; GamesBody { popouts: pages.host; active: gamesPage.here; cockpit: pages.host.cockpit } }
    Component { id: recordComp; RecordBody { popouts: pages.host; active: recordPage.here; cockpit: pages.host.cockpit } }
    Component { id: notificationsComp; NotificationsBody { popouts: pages.host; active: notificationsPage.here; cockpit: pages.host.cockpit } }
    Component { id: powerComp; PowerBody { popouts: pages.host; active: powerPage.here; cockpit: pages.host.cockpit } }
    Component { id: timeComp; TimeBody { popouts: pages.host; active: timePage.here; cockpit: pages.host.cockpit } }
    Component { id: volumeComp; VolumeBody { popouts: pages.host; active: volumePage.here; cockpit: pages.host.cockpit } }
    Component { id: netComp; NetBody { popouts: pages.host; active: netPage.here; cockpit: pages.host.cockpit } }
    Component {
        id: playerComp
        PlayerBody { popouts: pages.host; active: playerPage.here; cockpit: pages.host.cockpit; moduleKey: pages.host.currentItem ? pages.host.currentItem.moduleKey : ""; inkCover: playerPage.inkW > 0 }
    }
    Component { id: overviewComp; OverviewBody { popouts: pages.host; active: overviewPage.here; module: pages.host.currentItem; keyboardOpened: pages.host.keyboardOpened } }
    Component { id: batteryComp; BatteryBody { popouts: pages.host; active: batteryPage.here; cockpit: pages.host.cockpit } }
    Component { id: weatherComp; WeatherBody { popouts: pages.host; active: weatherPage.here; cockpit: pages.host.cockpit } }
    Component { id: activityComp; ActivityPillBody { popouts: pages.host; active: activityPage.here; cockpit: pages.host.cockpit } }
}
