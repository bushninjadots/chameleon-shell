pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import "ActivityLogic.js" as AL

// ActivityService — demand-gated event broker for DynamicPillHost.
// Runs zero idle timers or polling when users === 0 (classic, relay, faultline styles).
Singleton {
    id: root

    property int users: 0
    readonly property bool active: users > 0

    readonly property var cfg: (ShellState.layout && ShellState.layout.activityPill) || ({})
    readonly property bool magneticLean: cfg.magneticLean !== false
    readonly property bool lyricsEnabled: cfg.lyrics === true
    readonly property int holdMs: Math.max(1000, Math.min(8000, Number(cfg.holdMs) || 3000))
    readonly property var events: Array.isArray(cfg.events) ? cfg.events : AL.ALL_EVENTS
    readonly property bool ownsNotifications: active && hasEvent("notifications")
    readonly property bool ownsVolume: active && hasEvent("volume")

    property string transientKind: ""
    property string transientTitle: ""
    property string transientBody: ""
    property string transientApp: ""
    property string transientUrgency: "normal"
    property real transientValue: 0
    property bool transientMuted: false
    property int transientWs: 1
    property int holdPauseUsers: 0
    readonly property bool holdPaused: holdPauseUsers > 0

    function setHoldPause(delta) {
        holdPauseUsers = Math.max(0, holdPauseUsers + delta)
    }

    property bool _armed: false
    property int _lastNotifId: -1
    property string _lastTrack: ""
    property bool _lastCharging: false

    onActiveChanged: {
        if (active) {
            _lastNotifId = NotificationService.notifications.length > 0 ? (NotificationService.notifications[0].id || -1) : -1
            _lastTrack = MprisService.hasPlayer ? (MprisService.title + "::" + MprisService.artist) : ""
            _lastCharging = BatteryWatch.present && !BatteryWatch.discharging
            armTimer.restart()
        } else {
            armTimer.stop()
            _armed = false
            clearTransient()
        }
    }

    onHoldPausedChanged: {
        if (!holdPaused && transientKind !== "") holdTimer.restart()
        else if (holdPaused) holdTimer.stop()
    }

    function hasEvent(k) { return events.indexOf(k) >= 0 }

    function flash(kind, payload, durationMs) {
        if (!active && !payload?.force) return
        if (!payload?.force && !hasEvent(AL.eventKeyForKind(kind))) return
        const p = payload || {}
        if (transientKind === "notify" && transientUrgency === "critical" && kind !== "notify") return
        transientKind = kind
        transientApp = String(p.app || "")
        transientTitle = String(p.title || "")
        transientBody = String(p.body || "")
        transientUrgency = String(p.urgency || "normal")
        transientValue = p.value !== undefined ? Number(p.value) : 0
        transientMuted = Boolean(p.muted)
        transientWs = p.ws !== undefined ? Number(p.ws) : 1
        holdTimer.interval = Math.max(1000, Math.min(8000, Number(durationMs) || holdMs))
        if (!holdPaused) holdTimer.restart()
    }

    function clearTransient() {
        holdTimer.stop()
        transientKind = ""
        transientTitle = ""
        transientBody = ""
        transientApp = ""
        transientUrgency = "normal"
        transientValue = 0
        transientMuted = false
        transientWs = 1
    }

    Timer {
        id: armTimer
        interval: 600
        onTriggered: root._armed = root.active
    }

    Timer {
        id: holdTimer
        onTriggered: {
            if (root.holdPaused) { restart(); return }
            root.clearTransient()
        }
    }

    Connections {
        target: AudioService
        enabled: root.active && root._armed
        function onVolumeChanged() {
            root.flash("volume", { value: AudioService.volume, muted: AudioService.muted }, 1600)
        }
        function onMutedChanged() {
            root.flash("volume", { value: AudioService.volume, muted: AudioService.muted }, 1600)
        }
    }

    Connections {
        target: BatteryWatch
        enabled: root.active && root._armed
        function onDischargingChanged() {
            const charging = BatteryWatch.present && !BatteryWatch.discharging
            if (charging && !root._lastCharging) {
                root.flash("charging", { value: BatteryWatch.pct }, 2400)
            }
            root._lastCharging = charging
        }
    }

    Connections {
        target: MprisService
        enabled: root.active && root._armed
        function onTitleChanged() {
            const sig = MprisService.hasPlayer ? (MprisService.title + "::" + MprisService.artist) : ""
            if (sig && sig !== root._lastTrack && MprisService.playing) {
                root._lastTrack = sig
                root.flash("music", { title: MprisService.title, body: MprisService.artist }, root.holdMs)
            }
        }
    }

    Connections {
        target: NotificationService
        enabled: root.active && root._armed
        function onNotificationsChanged() {
            if (NotificationService.dnd) return
            const list = NotificationService.notifications || []
            if (list.length === 0) return
            const head = list[0]
            if (!head || head.dismissed || head.id === root._lastNotifId) return
            root._lastNotifId = head.id
            root.flash("notify", {
                app: head.appName || "Notify",
                title: head.summary || "",
                body: head.body || "",
                urgency: head.urgency || "normal"
            }, root.holdMs)
        }
    }

    Connections {
        target: Hyprland
        enabled: root.active && root._armed
        function onFocusedWorkspaceChanged() {
            const id = Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : (Hypr.activeWorkspace ? Hypr.activeWorkspace.id : 1)
            if (id > 0) root.flash("workspace", { ws: id }, 1400)
        }
    }
}
