import QtQuick
import qs.services
import "IslandActivity.js" as Activity

// IslandActivitySource — feeds the clock island's activity slot (IslandActivity.js). Event driven: the charger event
// shows for eventMs and clears; the recording clock ticks only while it is shown (holds CaptureService.users).
Item {
    id: src
    required property var bar
    property bool active: true
    property int eventMs: 3200
    property var event: null
    readonly property bool recordShown: Boolean(bar && bar.cfg) && ["left", "center", "right"].some(s => (bar.cfg[s] || []).indexOf("record") >= 0)
    readonly property var current: active ? Activity.pick({
        recording: CaptureService.recording, recordShown: src.recordShown, recElapsed: CaptureService.elapsed,
        event: src.event, listening: CaptureService.listening, timerText: TimeService.pillText }) : null
    readonly property bool holdCapture: active && CaptureService.recording && !recordShown
    readonly property double born: Date.now()
    property bool _held: false
    visible: false

    // One increment per false->true edge; the old onCompleted increment double-counted the initial binding.
    function _syncHold() {
        if (holdCapture === _held) return
        CaptureService.users = Math.max(0, CaptureService.users + (holdCapture ? 1 : -1))
        _held = holdCapture
    }
    onHoldCaptureChanged: _syncHold()
    Component.onCompleted: _syncHold()
    Component.onDestruction: {
        if (_held) CaptureService.users = Math.max(0, CaptureService.users - 1)
        _held = false
    }

    readonly property string profile: ContextProfile.current
    onProfileChanged: {
        if (!active || profile === "off" || Date.now() - born < 1000 || event?.kind === "power" || ActivityService.enabled) return
        event = { kind: "profile", text: profile.charAt(0).toUpperCase() + profile.slice(1) }
        eventTimer.restart()
    }

    Connections {
        target: BatteryWatch
        // UPower settles its first state at start-up; only a real plug / unplug after that is an event
        function onDischargingChanged() {
            if (!src.active || !BatteryWatch.present || Date.now() - src.born < 4000) return
            if (!BatteryWatch.discharging && (src.bar?.pillMode ? !src.bar.prismPillOn : ActivityService.enabled) && ActivityService.hasEvent("charging")) return
            src.event = Activity.powerEvent(BatteryWatch.discharging, BatteryWatch.pct)
            eventTimer.restart()
        }
    }
    Timer { id: eventTimer; interval: src.eventMs; onTriggered: src.event = null }
}
