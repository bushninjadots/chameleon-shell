import QtQuick
import qs.services

// BentoPark — the Control Center stays built for a short while after it closes (the bar's bentoPark timer), so a
// reopen skips the first-frame build. Parked = hidden: content items go invisible (cards drop their own service
// holds), the panel's service users are released, the spring rests at 0. Unparking re-holds and opens again.
QtObject {
    id: park
    required property var pop
    property bool held: false
    function hold(on) {
        if (on === park.held) return
        park.held = on
        const d = on ? 1 : -1
        SystemStats.users = Math.max(0, SystemStats.users + d)
        BrightnessService.users = Math.max(0, BrightnessService.users + d)
        MprisService.users = Math.max(0, MprisService.users + d)
    }
    function sleep() {
        const p = park.pop
        park.hold(false)
        p.closing = false
        p.travelStop()
        p.cancelDrag()
        p.editLayout = false
        p.textFocusCount = 0
        p.returnFocus = null
    }
    function wake() {
        const p = park.pop
        park.hold(true)
        NetworkService.refreshStatus()
        p.keyboardOpened = false        // keyboard opens rebuild instead (the bar drops a parked panel for them)
        p._lastView = p.view            // a reopen is a fresh open: no view-to-view slide
        p.slideT = 1
        p.travelOpen()
    }
    readonly property Connections watch: Connections {
        target: park.pop
        function onParkedChanged() { if (park.pop.parked) park.sleep(); else park.wake() }
    }
}
