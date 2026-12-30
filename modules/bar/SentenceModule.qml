pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.services
import qs.components
import "Sentence.js" as Sentence
import "ModuleCatalog.js" as Catalog

// SentenceModule — the whole bar as one plain sentence about the computer. The bright words are the buttons: they open what
// the usual modules open, and the wheel changes the desk and the sound. A new message takes the middle of the sentence for a
// few seconds. The wording gets shorter on a narrow screen (Sentence.js).
Module {
    id: root
    tip: ""
    readonly property string format: ShellState.layout.clockFormat || "hh:mm AP"
    readonly property var monitor: bar ? Hyprland.monitorFor(bar.screen) : null
    readonly property var pins: {
        const own = (ShellState.layout.moduleOverrides || {})[root.moduleKey], shared = ShellState.layout.pinnedApps
        return Catalog.pinnedApps(Array.isArray(shared) ? { apps: shared } : own).filter(id => AppCatalog.entryFor(id) !== null)
    }
    readonly property var facts: ({
        time: Qt.formatDateTime(ChronoService.zoned(clock.date), root.format),
        temp: WeatherService.ok ? WeatherService.tempText : "",
        desk: root.monitor && root.monitor.activeWorkspace ? root.monitor.activeWorkspace.id : 1,
        news: root.news,
        online: NetworkService.connected, wired: NetworkService.wired, ssid: NetworkService.ssid,
        sound: AudioService.sink && AudioService.sink.audio ? Math.round(AudioService.volume * 100) + "%" : null, muted: AudioService.muted,
        battery: BatteryWatch.present ? Math.round(Math.max(0, BatteryWatch.pct) * 100) + "%" : null,
        low: BatteryWatch.present && BatteryWatch.discharging && BatteryWatch.pct < 0.2,
        song: MprisService.hasPlayer ? MprisService.title : "", playing: MprisService.playing,
        app: root.pins.length > 0 ? AppCatalog.labelFor(root.pins[0]) : "",
        unread: NotificationService.unreadCount
    })
    // the wording that fits this screen, in letters
    readonly property var parts: Sentence.fit(facts, Math.floor(((bar && bar.width > 0 ? bar.width : 1280) - 40) / Math.max(4, letter.advanceWidth / 10)))
    TextMetrics { id: letter; font.family: Theme.font; font.pixelSize: Theme.sizeMd; font.weight: Font.Bold; text: "abcdefghij" }

    implicitWidth: line.implicitWidth
    implicitHeight: line.implicitHeight
    SystemClock { id: clock; precision: root.format.indexOf("s") >= 0 ? SystemClock.Seconds : SystemClock.Minutes }
    UsersDemand { service: WeatherService; active: root.effectiveVisible }

    // what was just said to you: it stands in the sentence for a few seconds
    property string news: ""
    property var _said: undefined
    Timer { id: hush; interval: 7000; onTriggered: root.news = "" }
    Connections {
        target: NotificationService
        function onNotificationsChanged() {
            const n = (NotificationService.notifications || [])[0]
            if (!n || n.id === root._said) return
            root._said = n.id
            if (!n.toastActive || n.dismissed || Ui.notificationsOpen) return
            root.news = String(n.appName || qsTr("A message")) + ": " + String(n.summary || n.body || "").replace(/<[^>]*>/g, "")
            hush.restart()
        }
    }

    component Word: SentenceWord {
        required property string say
        part: root.parts[say] || null
        bar: root.bar; barId: root.barId; moduleKey: root.moduleKey; density: root.density
    }
    Row {
        id: line
        Word { say: "time"; pageKey: "time"; popup: Qt.resolvedUrl("../island/TimePopup.qml"); hint: qsTr("Calendar and timers") }
        Word { say: "weather"; pageKey: "weather"; popup: Qt.resolvedUrl("../island/WeatherPopup.qml"); hint: qsTr("Forecast") }
        Word {
            say: "desk"; wheel: true; hint: qsTr("All your desks · scroll to change desk")
            onAct: if (root.bar && root.bar.popouts && typeof root.bar.popouts.toggleNamed === "function") root.bar.popouts.toggleNamed("overview", activeFocus); else Ui.workspaceOverviewOpen = true
            onStepped: dir => Hypr.focusWorkspace(dir > 0 ? "e-1" : "e+1")
        }
        Word { say: "news"; hint: qsTr("Read your messages"); onAct: { root.news = ""; Ui.notificationsOpen = true } }
        Word { say: "net"; pageKey: "net"; popup: Qt.resolvedUrl("../island/NetPopup.qml"); hint: qsTr("Networks") }
        Word {
            say: "volume"; pageKey: "volume"; popup: Qt.resolvedUrl("../island/VolumePopup.qml"); wheel: true; hint: qsTr("Sound · scroll to change, right-click to mute")
            onStepped: dir => AudioService.setVolume(AudioService.volume + dir * 0.02)
            onOther: AudioService.toggleMute()
        }
        Word { say: "battery"; pageKey: "battery"; popup: Qt.resolvedUrl("../island/BatteryPopup.qml"); hint: qsTr("Battery") }
        Word { say: "player"; pageKey: "player"; popup: Qt.resolvedUrl("../island/PlayerPopup.qml"); hint: qsTr("Music") }
        Word { say: "launcher"; hint: qsTr("Search apps"); onAct: { Ui.launcherMode = "apps"; Ui.launcherOpen = !Ui.launcherOpen } }
        Word {
            id: controls; say: "bento"; hint: qsTr("Control Center")
            readonly property bool door: placed && effectiveVisible
            onDoorChanged: Ui.bentoDoor(controls, door)
            Component.onDestruction: Ui.bentoDoor(controls, false)
            onAct: if (root.bar) { claim(); root.bar.toggleBento("") }
            function claim() {
                if (root.bar.bentoOpener !== undefined) root.bar.bentoOpener = controls
                root.bar.bentoAnchorX = controls.mapToItem(null, controls.width / 2, 0).x
            }
        }
        Word { say: "app"; hint: qsTr("Your first pinned app"); onAct: AppCatalog.launch(root.pins[0]) }
        Word { say: "games"; pageKey: "games"; popup: Qt.resolvedUrl("../island/GamesPopup.qml"); hint: qsTr("Your games") }
        Word { say: "notifications"; hint: qsTr("Messages · right-click for Do Not Disturb"); onAct: Ui.notificationsOpen = !Ui.notificationsOpen; onOther: NotificationService.setDnd(!NotificationService.dnd) }
        Word { say: "settings"; hint: qsTr("Settings"); onAct: if (root.bar) root.bar.settingsRequested() }
    }
}
