pragma ComponentBehavior: Bound
import QtQuick
import qs.services

// BarPopoutPages — the six lazy popout bodies and their components, extracted from BarPopoutStage (ceiling trim).
// The host is the stage; the pages stay inside its panel FocusScope so focus/escape behave exactly as before.
Item {
    id: pages
    required property var host
    anchors.fill: parent

    readonly property alias timePage: timePage
    readonly property alias volumePage: volumePage
    readonly property alias netPage: netPage
    readonly property alias playerPage: playerPage
    readonly property alias overviewPage: overviewPage
    readonly property alias batteryPage: batteryPage
    readonly property alias activityPage: activityPage
    readonly property alias weatherPage: weatherPage

    function pageFor(name) {
        return ({ time: timePage, volume: volumePage, net: netPage, player: playerPage, overview: overviewPage, battery: batteryPage, activity: activityPage, weather: weatherPage })[name] || null
    }

    Loader {
        active: (ShellState.layout.activityPill || {}).enabled === true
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

    Component { id: timeComp; TimeBody { popouts: pages.host; active: timePage.here; cockpit: pages.host.cockpit } }
    Component { id: volumeComp; VolumeBody { popouts: pages.host; active: volumePage.here; cockpit: pages.host.cockpit } }
    Component { id: netComp; NetBody { popouts: pages.host; active: netPage.here; cockpit: pages.host.cockpit } }
    Component {
        id: playerComp
        PlayerBody { popouts: pages.host; active: playerPage.here; cockpit: pages.host.cockpit; moduleKey: pages.host.currentItem ? pages.host.currentItem.moduleKey : "" }
    }
    Component { id: overviewComp; OverviewBody { popouts: pages.host; active: overviewPage.here; cockpit: pages.host.cockpit; module: pages.host.currentItem; keyboardOpened: pages.host.keyboardOpened } }
    Component { id: batteryComp; BatteryBody { popouts: pages.host; active: batteryPage.here; cockpit: pages.host.cockpit } }
    Component { id: weatherComp; WeatherBody { popouts: pages.host; active: weatherPage.here; cockpit: pages.host.cockpit } }
    Component { id: activityComp; ActivityPillBody { popouts: pages.host; active: activityPage.here; cockpit: pages.host.cockpit } }
}
