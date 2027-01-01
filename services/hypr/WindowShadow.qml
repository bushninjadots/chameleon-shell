import QtQuick
import ".."

// WindowShadow — sends the shadow of app windows (services/Shadows.qml), and whether they have a border, to Hyprland when it
// changes: another look, or another wallpaper under the same one. chameleon-runtime.lua keeps it for the next start. Whether shadows are on at all goes with
// decoration.shadow_enabled (Hypr.setHyprOption), which games and a low battery switch off for a while.
QtObject {
    id: root
    required property var hypr
    readonly property string look: JSON.stringify([Shadows.hyprOptions, Shadows.ruleLua, root.hypr.borderOurs, root.hypr.borderSize])
    readonly property real frost: Shadows.frostFrom      // the bars' and panels' shadows (services/shadow/ShadowLook.js)
    onFrostChanged: later.restart()
    property real _frost: -1
    property string _sent: ""
    readonly property bool ready: !ShellState.safeMode && ShellState.bezelGapsReady && root.hypr._backendReady
    onLookChanged: later.restart()
    onReadyChanged: later.restart()
    // a new wallpaper settles first: its numbers and its colours land one after the other
    property Timer later: Timer {
        id: later
        interval: 400
        running: true
        onTriggered: {
            if (!root.ready) return
            if (root.frost !== root._frost) { root._frost = root.frost; root.hypr.ensureLayerRules(); root.hypr.saveRuntime() }
            if (root.look === root._sent) return
            root._sent = root.look
            const live = root.hypr.borderOurs ? { "general:border_size": root.hypr.borderSize } : ({})
            for (const k in Shadows.hyprOptions) if (root.hypr.perimeterOverrides["decoration:shadow:" + k] === undefined) live["decoration:shadow:" + k] = Shadows.hyprOptions[k]
            root.hypr.setOptions(live)
            root.hypr.luaEval(Shadows.ruleLua)
            root.hypr.saveRuntime()
        }
    }
}
