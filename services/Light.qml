pragma Singleton
import QtQuick
import Quickshell

// Light — the single desktop light source behind the prismatic rim (design/master-spec.md §2.2).
// Runtime only: never persisted to state/*.json. Hypr samples geometry only for a moving-capable floating client with a visible lens.
//   - shell surfaces report the pointer with pointerAt(gx, gy) / pointerLeft() from a HoverHandler;
//   - otherwise the light glides to the focused Hyprland window's centre (Hypr.activeWindow);
//   - with no focused window it rests on the first screen's centre.
// Consumers hold `users` while visible and read lightPos in global logical px.
// Panel-local light = lightPos minus the panel's global origin (screen.x/y + window offset + item pos).
Singleton {
    id: root

    property int users: 0
    property int lenses: 0
    readonly property bool wanted: users > 0 || lenses > 0

    readonly property point lightPos: _pos

    property bool _pointerInside: false
    property var _windowCentre: null
    property bool _glide: false
    property bool _hyprHeld: false
    property point _pos: Qt.point(0, 0)

    // Only focus changes glide (one animated point, so one update per frame); pointer tracking is direct.
    // Reduced motion snaps.
    Behavior on _pos {
        enabled: root._glide && !Theme.reducedMotion
        PropertyAnimation { duration: Theme.animMs(Hypr.glassMoving ? 90 : 260); easing.type: Easing.OutCubic }
    }

    function pointerAt(gx, gy) {
        if (!wanted || !isFinite(gx) || !isFinite(gy)) return
        _glide = false
        _pointerInside = true
        _pos = Qt.point(gx, gy)
    }

    function pointerLeft() {
        if (!_pointerInside) return
        _pointerInside = false
        _rest()
    }

    function _centreOf(win) {
        if (!win || !Array.isArray(win.at) || !Array.isArray(win.size)) return null
        const x = Number(win.at[0]) + Number(win.size[0]) / 2
        const y = Number(win.at[1]) + Number(win.size[1]) / 2
        return (isFinite(x) && isFinite(y)) ? Qt.point(x, y) : null
    }

    function _screenCentre() {
        const s = Quickshell.screens.length ? Quickshell.screens[0] : null
        return s ? Qt.point(s.x + s.width / 2, s.y + s.height / 2) : Qt.point(0, 0)
    }

    function _rest() {
        if (!wanted || _pointerInside) return
        _windowCentre = Hypr.glassPosition || _centreOf(Hypr.activeWindow)
        const p = _windowCentre || _screenCentre()
        _glide = true
        _pos = p
    }

    function _holdHypr(on) {
        if (on && !_hyprHeld) { Hypr.windowUsers++; _hyprHeld = true; Hypr.refreshWindows() }
        else if (!on && _hyprHeld) { Hypr.windowUsers = Math.max(0, Hypr.windowUsers - 1); _hyprHeld = false }
    }

    onWantedChanged: {
        _holdHypr(wanted)
        if (wanted) {
            const p = _centreOf(Hypr.activeWindow) || _screenCentre()
            _glide = false
            _pos = p
            _rest()
        } else {
            _pointerInside = false
        }
    }

    Connections {
        target: Hypr
        enabled: root.wanted
        function onGlassPositionChanged() {
            if (root._pointerInside || !root.lenses || !Hypr.glassPosition) return
            root._glide = true
            root._pos = Hypr.glassPosition
        }
        function onActiveWindowChanged() { root._rest() }
    }
}
