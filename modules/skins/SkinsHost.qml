pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services

// SkinsHost — the window of the skins (SkinsView) and the IPC target `skins`. Opening first takes a picture of the screen,
// then the window comes up showing exactly that picture, so nothing jumps. The same window covers the screen while a skin
// is put on by a shortcut. Ui.skinsOpen opens and closes it.
Scope {
    id: root
    property string output: ""
    property var ask: null                   // { skin, parts } to put on at once; null: the view with the row
    property var shot: null                  // what tools/skins.py look said
    property bool up: false
    property int _n: 0
    readonly property var screenNow: Quickshell.screens.find(s => s.name === root.output) || Quickshell.screens[0]

    function _begin(ask) {
        if (root.up || SkinsService.busy) return
        root.output = Hyprland.focusedMonitor?.name || Quickshell.screens[0]?.name || ""
        root.ask = ask
        root.shot = null
        root.up = true
        SkinsService.refresh()
        // a menu it was opened from is still going away
        settle.restart()
    }
    Timer {
        id: settle
        interval: root.ask ? 30 : 260
        onTriggered: SkinsService.look(root.output, SkinsService.runDir + "/chameleon-skins-" + (++root._n) + ".ppm", r => { root.shot = r.ok ? r : { picture: "", windows: null } })
    }
    function _end() {
        if (root.shot && root.shot.picture) Quickshell.execDetached(["rm", "-f", root.shot.picture])
        root.up = false; root.shot = null; root.ask = null
        Ui.skinsOpen = false
    }
    Connections {
        target: Ui
        function onSkinsOpenChanged() {
            if (Ui.skinsOpen) { Ui.settingsOpen = false; root._begin(null) }
            else if (win.item) win.item.view.leave()
            else if (!root.ask) root._end()
        }
    }

    LazyLoader {
        id: win
        active: root.up && root.shot !== null
        PanelWindow {
            readonly property alias view: view
            visible: view.ready
            screen: root.screenNow
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            WlrLayershell.namespace: "chameleon-skins"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

            SkinsView {
                id: view
                anchors.fill: parent
                focus: true
                shot: root.shot
                ask: root.ask
                onGone: Qt.callLater(root._end)          // not from inside the view: this takes it down
            }
        }
    }

    // `skins toggle` opens them; wear and back put one on straight away: a name, or its id
    IpcHandler {
        target: "skins"
        function toggle(): void { Ui.skinsOpen = !Ui.skinsOpen }
        function wear(name: string): string {
            if (SkinsService.busy || root.up) return "ERR: a skin is being put on"
            if (!SkinsService.loaded) { SkinsService.refresh(() => root._named(name)); return "OK" }
            return root._named(name)
        }
        function back(): string {
            if (SkinsService.busy || root.up) return "ERR: a skin is being put on"
            SkinsService.refresh(() => { if (SkinsService.before) root._begin({ skin: SkinsService.before, parts: { wall: true, bars: true } }) })
            return "OK"
        }
        function save(name: string): string { if (SkinsService.busy) return "ERR: a skin is being put on"; SkinsService.save(name, "", true); return "OK" }
        function list(): string { return SkinsService.skins.map(s => s.id + "\t" + s.name).join("\n") }
        function state(): string { return JSON.stringify({ open: Ui.skinsOpen, up: root.up, phase: SkinsService.phase, worn: SkinsService.worn, before: Boolean(SkinsService.before), error: SkinsService.error }) }
    }
    function _named(name) {
        const s = SkinsService.find(name)
        if (!s) return "ERR: no skin '" + name + "'"
        root._begin({ skin: s, parts: { wall: true, bars: true } })
        return "OK"
    }
    Component.onCompleted: SkinsService.refresh()
}
