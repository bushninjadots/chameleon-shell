import QtQuick
import qs.services

// CornerClaim — an open panel tells the notification stack which columns of the screen it covers (Ui.cornerPanels),
// so the toasts open beside it instead of on top of it (modules/notif/ToastPlace.js) and the frame's widgets make way
// (modules/widgets/frame/FrameOver.qml). x1/x2 are screen pixels; low: it hangs at the bottom, away from the toasts.
QtObject {
    id: claim
    required property string name
    required property bool active
    required property var screen
    property bool low: false
    required property real x1
    required property real x2
    readonly property string key: name + "@" + (screen ? screen.name : "")
    readonly property var span: active && screen && x2 > x1 ? ({ screen: screen.name, x1: Math.round(x1), x2: Math.round(x2), low: low }) : null
    property string _key: ""
    function sync() {
        if (_key !== "" && (_key !== key || !span)) Ui.claimCorner(_key, null)
        _key = span ? key : ""
        if (span) Ui.claimCorner(key, span)
    }
    onKeyChanged: sync()
    onSpanChanged: sync()
    Component.onCompleted: sync()
    Component.onDestruction: if (_key !== "") Ui.claimCorner(_key, null)
}
