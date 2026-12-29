pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import "essentials"
import "radio"
import "skins"
import "../services/state/StateHelpers.js" as StateHelpers

// EssentialsHost — lazy Wayland hosts and `essentials` IPC handler for desktop utilities.
Scope {
    id: root

    Component.onCompleted: {
        InputWatchService.refreshDevices()
        DriveService.refresh()
        DisplayService.refresh()
        IdleService.start()          // dim, lock and screen off when idle, unless this computer has its own setup for that
    }

    // the gamepad and the radio came later than most saved bars: put them beside the clock once. Taking them off again stays that way
    readonly property bool placeGames: ShellState.allDomainsReady && ((ShellState.layout || {}).games || {}).placed !== true
    onPlaceGamesChanged: if (placeGames) Qt.callLater(() => { ShellState.set("layout", "games.placed", true); ShellState.editLayout(L => StateHelpers.putGamesOnBar(L)) })

    readonly property bool placeRadio: ShellState.allDomainsReady && !placeGames && RadioService.enabled && ((ShellState.layout || {}).radio || {}).placed !== true
    onPlaceRadioChanged: if (placeRadio) Qt.callLater(() => { ShellState.set("layout", "radio.placed", true); ShellState.editLayout(L => StateHelpers.putOnBar(L, "radio")) })

    // switched off in Settings: whatever asks for the panel gets the switch instead
    Connections {
        target: Ui
        function onRadioOpenChanged() { if (Ui.radioOpen && !RadioService.enabled) Qt.callLater(() => { Ui.radioOpen = false; Ui.settingsTab = "panels/radio"; Ui.settingsOpen = true }) }
    }
    Connections { target: RadioService; function onEnabledChanged() { if (!RadioService.enabled) Ui.radioOpen = false } }

    readonly property bool weekCounts: WeekService.counting      // the Your week widget's history goes on when no widget is drawn

    LazyLoader { active: true; source: Qt.resolvedUrl("skins/SkinsHost.qml") }     // saved looks of the whole desktop, and putting one on
    PolkitOverlay { id: polkit }
    DriveToast {}

    LazyLoader { active: Ui.drivesOpen; source: Qt.resolvedUrl("essentials/DrivesPopup.qml") }
    LazyLoader { active: Ui.radioOpen && RadioService.enabled; source: Qt.resolvedUrl("radio/RadioPanel.qml") }
    LazyLoader { active: Ui.tasksOpen; source: Qt.resolvedUrl("essentials/TaskManagerDrawer.qml") }
    LazyLoader { active: Ui.displaysOpen; source: Qt.resolvedUrl("essentials/DisplayPopup.qml") }
    LazyLoader { active: Ui.colorPickerOpen; source: Qt.resolvedUrl("essentials/ColorPickerPopup.qml") }
    LazyLoader { active: Ui.pinnedSnips.length > 0; source: Qt.resolvedUrl("essentials/PinnedSnipHost.qml") }
    LazyLoader { active: Boolean((ShellState.layout.appDock || {}).enabled); source: Qt.resolvedUrl("essentials/AppDock.qml") }

    // the dark layer before the lock, for screens without a backlight (tools/idle-do.sh asks)
    property bool idleDim: false
    LazyLoader { id: dimmer; active: root.idleDim; source: Qt.resolvedUrl("IdleDim.qml") }
    Connections { target: dimmer.item; ignoreUnknownSignals: true; function onDone() { root.idleDim = false } }
    IpcHandler {
        target: "idle"
        function dim(on: bool): void { root.idleDim = on }
    }

    // here and not in TimelineService: a service is only built once something uses it, and this has to answer before that
    IpcHandler {
        target: "timeline"
        function toggle(): void { Ui.timelineOpen = !Ui.timelineOpen }
        function open(q: string): void { Ui.timelineQuery = q || ""; Ui.timelineOpen = true }
    }
    // Systemma FM (services/RadioService.qml): `radio toggle` is the panel, `radio power` the sound
    IpcHandler {
        target: "radio"
        function toggle(): void { Ui.radioOpen = !Ui.radioOpen }
        function power(): void { RadioService.toggle() }
        function next(): void { RadioService.step(1) }
        function prev(): void { RadioService.step(-1) }
        function state(): string { return RadioService.status + " " + RadioService.freq + " " + (RadioService.st.station || "-") }
    }
    // the spoken news. Naming the service here starts it with the shell
    readonly property bool newsLive: NewsService.live
    IpcHandler {
        target: "news"
        function check(): void { NewsService.check() }
        function read(): void { NewsService.readLatest() }
        function catchup(): void { NewsService.catchUp() }
        function stop(): void { NewsService.stop() }
        function story(): void { if (NewsVoice.on) NewsVoice.card = !NewsVoice.card }      // the pop-up opened to the whole story, and back
        function add(words: string): void { NewsService.find(words) }
        function state(): string { return (NewsService.live ? "on" : "off") + " " + NewsService.sources.length + (NewsService.speaking ? " speaking" : "") + (NewsService.hush ? " quiet: " + NewsService.hush : "") }
    }
    IpcHandler {
        target: "essentials"
        function keybinds(): void { Ui.openDeck("KEYS", "") }      // Super+/ in existing Hyprland settings
        function safeReset(): string { Ui.safeBarReset(); return "OK" }
        function drives(): void { Ui.drivesOpen = !Ui.drivesOpen }
        function tasks(): void { Ui.tasksOpen = !Ui.tasksOpen }
        function displays(): void { Ui.displaysOpen = !Ui.displaysOpen }
        function colorpick(): void { ColorPickService.pick() }
        function colorPopup(): void { Ui.colorPickerOpen = !Ui.colorPickerOpen }
        function pin(path: string): void { Ui.pinSnip(path) }
        function unpinAll(): void { Ui.clearSnips() }
        function dock(): string {
            const on = !((ShellState.layout.appDock || {}).enabled === true)
            ShellState.set("layout", "appDock.enabled", on)
            return on ? "ON" : "OFF"
        }
        function kbLayout(): string { InputWatchService.cycleLayout(); return InputWatchService.layoutCode }
        function polkitState(): string { return (polkit.registered ? "registered" : "unregistered") + " active=" + (polkit.active ? 1 : 0) }
        function osd(kind: string): void {
            if (kind === "mic") {
                const live = !AudioService.micMuted
                InputWatchService.osdRequested("MIC", live ? 1 : 0, live, live ? qsTr("LIVE") : qsTr("MUTED"))
            } else if (kind === "caps") {
                InputWatchService.showLed("CAPS")
            } else if (kind === "kbd") {
                InputWatchService.osdRequested("KBD", InputWatchService.kbdBacklight, InputWatchService.kbdBacklight > 0, "")
            } else if (kind === "keymap") {
                InputWatchService.osdRequested("KEYMAP", 0, true, InputWatchService.layoutCode + " · " + InputWatchService.layoutName)
            }
        }
    }
}
