import QtQuick

// UsersDemand — holds one `users` count on a refcounted service while `active` (bind it to the consumer's
// visibility). Released on change and on destruction, like NetDemand. Used with UpdatesService and CaptureService.
QtObject {
    id: d
    required property var service
    property bool active: true
    property bool _held: false
    function sync() {
        if (!service || active === _held) return
        service.users += active ? 1 : -1
        _held = active
    }
    onActiveChanged: sync()
    Component.onCompleted: sync()
    Component.onDestruction: { if (_held && service) service.users -= 1; _held = false }
}
