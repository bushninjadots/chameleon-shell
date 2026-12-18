pragma Singleton
import QtQuick
import Quickshell
import "ArrivalLogic.js" as Logic

// One shared event envelope for visible rings. No private polling of shell services.
Singleton {
    id: core
    property int users: 0
    readonly property string mode: ShellState.layout.arrivalMode || "hybrid"
    readonly property real intensity: Math.max(0, Math.min(1, ShellState.layout.arrivalIntensity ?? 0.8))
    readonly property bool active: users > 0 && intensity > 0
    readonly property bool desktop: active && (mode === "reactive" || mode === "hybrid")
    readonly property bool focus: desktop && (ContextProfile.current === "focus" || ContextProfile.focusTimer)
    readonly property bool quiet: focus || ContextProfile.current === "presentation"
    readonly property bool motion: active && !quiet && Theme.motionSpeed > 0
    readonly property bool watch: active && !quiet && (mode === "conscious" || mode === "hybrid")
    readonly property bool music: desktop && !quiet && MprisService.playing
    readonly property bool listen: music && motion
    readonly property bool low: desktop && BatteryWatch.discharging && BatteryWatch.pct >= 0 && BatteryWatch.pct <= 0.2
    readonly property bool hot: desktop && SystemStats.wanted && SystemStats.cpuAvailable && SystemStats.cpu >= 0.90
    readonly property var transfer: desktop && !quiet ? ActivityService.transferState : null
    readonly property var team: Logic.pack(watch && HerdrService.available ? HerdrService.agents : null)
    readonly property string shape: Logic.shape({
        focus: quiet && active, gaming: desktop && ContextProfile.current === "gaming",
        waiting: team.waiting, transfer: transfer !== null, event: motion ? eventShape : "",
        low, working: team.working, conscious: mode === "conscious", music, hot,
        base: ContextProfile.effectiveInkGlyph
    })
    readonly property int index: Math.max(0, ContextProfile.inkGlyphs.indexOf(shape))
    readonly property real bass: {
        if (!listen) return 0
        const bins = AudioService.spectrum
        return Math.min(1, ((bins[0] || 0) + (bins[1] || 0) + (bins[2] || 0)) / 3)
    }

    property bool heldAudio: false
    property bool heldAgents: false
    function sync() {
        if (listen !== heldAudio) {
            heldAudio = listen
            AudioService.spectrumUsers += listen ? 1 : -1
        }
        if (watch !== heldAgents) {
            heldAgents = watch
            HerdrService.watchers += watch ? 1 : -1
            previousDone = null
        }
    }
    onListenChanged: sync()
    onWatchChanged: sync()
    Component.onCompleted: { lastNotices = notices; sync() }
    Component.onDestruction: {
        if (heldAudio) AudioService.spectrumUsers--
        if (heldAgents) HerdrService.watchers--
    }

    property string eventShape: ""
    property real memory: 0
    property real satellite: 0
    property real phase: 0
    property var previousDone: null
    function react(glyph, notice) {
        if (!motion) return
        eventShape = glyph
        release.restart()
        echo.restart()
        if (notice) orbit.restart()
        drift.restart()
    }
    function clear() {
        release.stop(); echo.stop(); orbit.stop(); drift.stop()
        eventShape = ""; memory = 0; satellite = 0; phase = 0
    }
    onMotionChanged: if (!motion) { armed = false; clear() }
    onModeChanged: clear()
    Timer { id: release; interval: 1900; onTriggered: core.eventShape = "" }
    NumberAnimation { id: echo; target: core; property: "memory"; from: 1; to: 0; duration: Theme.animMs(4800); easing.type: Easing.OutQuad }
    NumberAnimation { id: orbit; target: core; property: "satellite"; from: 1; to: 0; duration: Theme.animMs(3100); easing.type: Easing.InQuad }
    NumberAnimation { id: drift; target: core; property: "phase"; from: 0; to: 6.283185; duration: Theme.animMs(3100); easing.type: Easing.OutQuad }

    // Let the initial service snapshots arrive before interpreting transitions.
    property bool armed: false
    Timer {
        running: core.motion && !core.armed
        interval: 1200
        onTriggered: core.armed = true
    }
    // Only transitions count. Opening a surface must not replay old alerts.
    readonly property int notices: NotificationService.newCount
    property int lastNotices: -1
    onNoticesChanged: {
        if (desktop && armed && lastNotices >= 0 && notices > lastNotices && !NotificationService.dnd && !NotificationService.profileQuiet)
            react("binary", true)
        lastNotices = notices
    }
    onTeamChanged: {
        if (!watch || !HerdrService.available) { previousDone = null; return }
        if (armed && previousDone !== null && team.done.some(addr => !previousDone.includes(addr))) react("bloom", false)
        previousDone = team.done
    }
    readonly property int signatures: team.bits + team.count * 65536
    onSignaturesChanged: if (watch && motion) drift.restart()
    Connections {
        target: NetworkService
        enabled: core.desktop && core.motion && core.armed
        function onConnectedChanged() { core.react(NetworkService.connected ? "halo" : "fracture", false) }
    }
    Connections {
        target: BatteryWatch
        enabled: core.desktop && core.motion && core.armed
        function onDischargingChanged() { if (BatteryWatch.present && !BatteryWatch.discharging) core.react("vortex", false) }
    }
    Connections {
        target: MprisService
        enabled: core.listen && core.armed
        function onTitleChanged() { core.react("bloom", false) }
    }

    // Reuse a minute tick for ambient evolution. No animation clock between changes.
    SystemClock {
        id: day
        enabled: core.motion && (core.mode === "ambient" || core.mode === "hybrid")
        precision: SystemClock.Minutes
    }
    property real daylight: day.enabled ? (day.date.getHours() * 60 + day.date.getMinutes()) / 12 : 0
    Behavior on daylight { enabled: core.motion; NumberAnimation { duration: Theme.animMs(1100); easing.type: Easing.InOutSine } }
}
