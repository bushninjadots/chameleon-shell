import QtQuick

// RelayHold — holds one refcount on a service (SystemStats.users, Hypr.windowUsers, …) while `when` is true and
// gives it back when it turns false or the holder is destroyed. Zero work for the service while nobody looks.
QtObject {
    id: hold

    property QtObject target: null
    property string key: "users"
    property bool when: false
    property bool held: false

    function sync() {
        if (!target) return
        if (when && !held) { target[key] = (target[key] || 0) + 1; held = true }
        else if (!when && held) { target[key] = Math.max(0, (target[key] || 0) - 1); held = false }
    }
    onWhenChanged: sync()
    onTargetChanged: sync()
    Component.onCompleted: sync()
    Component.onDestruction: if (held && target) target[key] = Math.max(0, (target[key] || 0) - 1)
}
