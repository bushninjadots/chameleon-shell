import QtQuick
import qs.services

// WindowFeedHold — holds one Hypr.windowUsers refcount (the demand-driven Hypr.clients feed) while `when` is true and
// gives it back when `when` turns false or the holder is destroyed. Taking the hold asks for a fresh snapshot.
QtObject {
    id: hold
    property bool when: false
    property bool held: false           // read only for callers: whether this holder currently counts

    function sync() {
        if (hold.when === hold.held) return
        hold.held = hold.when
        Hypr.windowUsers = Math.max(0, Hypr.windowUsers + (hold.when ? 1 : -1))
        if (hold.when) Hypr.refreshWindows()
    }
    onWhenChanged: hold.sync()
    Component.onCompleted: hold.sync()
    Component.onDestruction: if (hold.held) { hold.held = false; Hypr.windowUsers = Math.max(0, Hypr.windowUsers - 1) }
}
