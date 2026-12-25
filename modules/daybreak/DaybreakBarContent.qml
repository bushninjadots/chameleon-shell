pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.services
import qs.components
import qs.modules.inkwell
import qs.modules.daybreak
import "../PenBar.js" as PenBar
import "../../components/FileUrl.js" as FileUrl

// DaybreakBarContent — the Faultline bar (pen sandbox daybreak.js), a plain Item so DaybreakBar's PanelWindow hosts it
// and tools/pen-daybreak-check.mjs can mount it offscreen. No chassis: a big workspace number, launcher, gamepad + tools hung in
// the far corner. (The Daybreak paper-strip variant was removed with the pen trim; the module keeps its daybreak/ name.)
// Geometry follows PenBar.resolve(layout, variant): edge top | bottom | left | right, thickness = the short side.
// Vertical bars stack everything in a column (DaybreakFaultColumn); the sandbox forces
// compact + tight there, so station names and media / battery labels drop to numerals and icons.
// Workspace occupancy comes from Hyprland's own toplevel lists, so the bar needs no hyprctl polling.
Item {
    id: root

    property var screen: null
    readonly property string variant: "faultline"
    readonly property bool fault: true
    readonly property var geo: PenBar.resolve(ShellState.layout, root.variant)
    property string edge: root.geo.edge
    property real thickness: root.geo.height
    readonly property bool vertical: root.edge === "left" || root.edge === "right"
    readonly property bool atBottom: root.edge === "bottom"
    readonly property real barH: root.thickness
    readonly property real length: root.vertical ? root.height : root.width
    readonly property real islandH: Math.min(38, root.thickness)
    readonly property bool compact: root.vertical || root.length < 850
    readonly property bool tight: root.vertical || root.length < 495

    // input mask: faultline's three islands
    readonly property Item rowFace: root.vertical ? faultCol.item : faultRow.item
    readonly property Item hitA: root.rowFace ? root.rowFace.wsHit : noHit
    readonly property Item hitB: root.rowFace ? root.rowFace.launchHit : noHit
    readonly property Item hitC: root.rowFace ? root.rowFace.toolsHit : noHit
    Item { id: noHit; width: 0; height: 0 }

    // ── workspaces ──
    readonly property var monitor: root.screen ? Hyprland.monitorFor(root.screen) : null
    readonly property int activeWs: root.monitor && root.monitor.activeWorkspace ? root.monitor.activeWorkspace.id
                                  : Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : 1
    readonly property var occupiedMap: {
        const m = ({})
        for (const w of Hyprland.workspaces.values) {
            const tl = w.toplevels
            m[w.id] = tl ? tl.values.length > 0 : true
        }
        return m
    }
    readonly property int wsCount: {
        let n = 6
        for (const w of Hyprland.workspaces.values) if (w.id > n && w.id <= 10) n = w.id
        return n
    }
    function occupied(id) { return root.occupiedMap[id] === true }
    function pad2(n) { return DaybreakState.pad2(n) }

    // ── workspace peek (DaybreakPeek shows modules/overview/WorkspacePeek while a station is hovered) ──
    property int peekWs: -1
    property real peekX: 0                    // centre of the hovered station, in this item's coordinates
    property real peekY: 0
    function hoverWs(ws, item, on) {
        if (on) {
            const p = item.mapToItem(root, item.width / 2, item.height / 2)
            root.peekX = p.x; root.peekY = p.y; root.peekWs = ws
            peekHide.stop()
        } else if (root.peekWs === ws) peekHide.restart()
    }
    // a short grace so the peek slides from pill to pill instead of blinking out between them
    Timer { id: peekHide; interval: 140; onTriggered: root.peekWs = -1 }

    // ── status ──
    readonly property bool online: NetworkService.connected
    readonly property string sysLabel: BatteryWatch.present ? Math.round(BatteryWatch.pct * 100) + "%"
                                     : NetworkService.ssid !== "" ? NetworkService.ssid : (root.online ? "Online" : "Offline")
    readonly property string sysName: "Settings" + (BatteryWatch.present ? ", battery " + Math.round(BatteryWatch.pct * 100) + " percent" : "")
                                      + ", Wi-Fi " + (root.online ? (NetworkService.ssid || "on") : "off")
    readonly property int unread: DaybreakState.unread
    readonly property string bellName: root.unread > 0 ? "Notifications, " + root.unread + " unread" : "Notifications"
    readonly property bool inkwellOn: InkwellState.enabled
    readonly property bool hubActive: Ui.settingsOpen     // the system chip opens SYS.CFG
    readonly property bool musicActive: root.inkwellOn ? InkwellState.openOn(root.screen ? root.screen.name : "") : Ui.musicOpen

    // ── the gamepad: a game that runs shows its picture and your time ──
    readonly property bool playing: GameLibrary.runId !== ""
    readonly property bool gamesOpen: DaybreakState.gamesOpen(root.screen ? root.screen.name : "")
    readonly property string gamesName: root.playing ? qsTr("Playing %1 for %2").arg(GameLibrary.current ? GameLibrary.current.name : qsTr("a game")).arg(GameLibrary.runTime)
        : GameLibrary.starting !== "" ? qsTr("Starting %1").arg((GameLibrary.byId(GameLibrary.starting) || {}).name || "") : qsTr("Your games")
    readonly property string gamesArt: root.playing && GameLibrary.current && GameLibrary.current.cover ? FileUrl.of(GameLibrary.current.cover) : ""
    function toggleGames() { root.peekWs = -1; DaybreakState.toggleGames(root.screen ? root.screen.name : "") }
    function goToGame() { if (!root.playing || !GameLibrary.goTo()) root.toggleGames() }

    // ── the radio ──
    readonly property string radioName: RadioService.on ? qsTr("Radio, %1 on %2").arg(RadioService.st.name || RadioService.status).arg(RadioService.freq) : qsTr("Radio, off")
    function toggleRadio() { DaybreakState.closeInbox(); root.peekWs = -1; Ui.radioOpen = !Ui.radioOpen }
    UsersDemand { service: RadioService; active: DaybreakState.radio && root.visible }

    // ── actions (sandbox: every bar action closes the rail first) ──
    function toggleLauncher() {
        DaybreakState.closeInbox()
        if (Ui.launcherOpen && Ui.launcherMode === "apps") Ui.launcherOpen = false
        else { Ui.launcherMode = "apps"; Ui.launcherOpen = true }
    }
    function toggleOverview() { DaybreakState.closeInbox(); root.peekWs = -1; Ui.workspaceOverviewOpen = !Ui.workspaceOverviewOpen }
    function toggleWallpaper() { DaybreakState.closeInbox(); Ui.wallpaperOpen = !Ui.wallpaperOpen }
    function toggleHub() { DaybreakState.closeInbox(); Ui.settingsOpen = !Ui.settingsOpen }
    // Inkwell when it is on; otherwise the Inkform Music window
    function toggleMusic() {
        DaybreakState.closeInbox()
        if (root.inkwellOn) InkwellState.toggle(root.screen ? root.screen.name : "")
        else Ui.musicOpen = !Ui.musicOpen
    }
    function toggleInbox() { DaybreakState.toggleInbox() }
    function focusWs(id) { DaybreakState.closeInbox(); root.peekWs = -1; Hypr.focusWorkspace(id) }

    implicitHeight: root.vertical ? 0 : root.thickness
    implicitWidth: root.vertical ? root.thickness : 0

    // only the face for the current orientation exists
    Loader { id: faultRow; anchors.fill: parent; active: !root.vertical; sourceComponent: DaybreakFaultRow { host: root } }
    Loader { id: faultCol; anchors.fill: parent; active: root.vertical; sourceComponent: DaybreakFaultColumn { host: root } }
}
