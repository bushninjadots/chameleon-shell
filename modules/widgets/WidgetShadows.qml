pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.components
import "../../services/shadow/ShadowLight.js" as SLi

// WidgetShadows — the shadows of one display's desktop widgets, in a window of their own under the widgets' (DesktopWidgetsLayer).
// Hyprland frosts everything a glass window draws, a shadow's faint edge too, so it can't be in theirs. It draws only when
// a widget moves or changes, takes no input, and exists only while a widget has a shadow.
PanelWindow {
    id: win
    required property var frames          // the WidgetFrames
    required property bool editing        // they draw their own then, above the editor's backdrop
    property bool buried: false           // windows lie over the desktop: no beat
    readonly property bool cast: frames.some(f => f && f.still !== null)
    readonly property bool lamp: Shadows.lamp && ShadowLight.here && frames.length > 0
    visible: !editing && (cast || lamp)
    readonly property point seat: Qt.point(screen?.x ?? 0, screen?.y ?? 0)
    // the light is looked after while widgets are there, and nothing covers the display
    readonly property bool lit: !editing && frames.length > 0 && Hypr.activeWindow?.fullscreen !== true
    property bool _lit: false
    function _sync(on) { if (on !== _lit) { _lit = on; ShadowLight.users += on ? 1 : -1 } }
    onLitChanged: _sync(lit)
    Component.onCompleted: _sync(lit)
    Component.onDestruction: _sync(false)
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    mask: Region {}
    WlrLayershell.namespace: "chameleon-widget-shadow"
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    ShadowLamp {
        anchors.fill: parent
        visible: opacity > 0
        opacity: win.lamp ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.animMs(500) } }
        at: Qt.point(ShadowLight.x - win.seat.x, ShadowLight.y - win.seat.y)
    }
    readonly property bool dances: cast || frames.some(f => f && f.letters !== null)      // without a shadow there is nothing to move
    MusicBands { id: heard; wanted: win.lit && !win.buried && win.dances && ShadowLight.dances; output: win.screen?.name ?? ""; onBandsChanged: win._hear(); onAmountChanged: if (amount === 0) ShadowLight.beat = 0 }
    property var _pulse: ({ slow: 0, beat: 0 })
    property real _heard: 0
    function _hear() {
        const now = Date.now(), b = heard.bands, dt = Math.min(0.2, (now - _heard) / 1000)
        _heard = now
        let sum = 0
        if (b) for (let i = 0; i < 4; i++) sum += b[i] || 0
        _pulse = SLi.pulse(_pulse, sum / 4 * heard.amount, dt)
        ShadowLight.beat = _pulse.beat < 0.02 ? 0 : _pulse.beat
    }
    Repeater {
        model: win.frames.length
        SoftShadow {
            required property int index
            readonly property var frame: win.frames[index] ?? null
            spec: frame ? frame.shadow : null
            seat: win.seat; parting: frame ? frame.parting : 0
            of: frame ? Qt.rect(frame.x, frame.y - 6 * frame.lift, frame.width, frame.height) : Qt.rect(0, 0, 0, 0)
            radius: frame ? frame.panel.effRadius : 0
            chamfer: frame ? frame.panel.effChamfer : 0
            opacity: frame ? frame.opacity : 0
        }
    }
}
