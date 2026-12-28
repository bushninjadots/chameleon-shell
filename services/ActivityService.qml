pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "ActivityLogic.js" as AL
import "state/StateValidator.js" as Validator

// ActivityService — demand-gated event broker for DynamicPillHost & ActivityStageBridge.
// Runs zero idle timers or polling when users === 0.
Singleton {
    id: root

    property int users: 0
    readonly property bool active: users > 0

    readonly property var cfg: (ShellState.layout && ShellState.layout.activityPill) || ({})
    readonly property bool enabled: cfg.enabled === true
    readonly property bool magneticLean: cfg.magneticLean !== false
    readonly property bool lyricsEnabled: cfg.lyrics === true && ContextProfile.allows("music", "") && !ContextProfile.lowMotion
    // the music visualiser in the song's pop-up (activity/ActivityVisual); with stays it keeps a notch open while music plays
    readonly property string visualiserChosen: cfg.visualiser === "wave" ? "waves"      // its name on 2026-12-26
        : Validator.enums.visualiser.includes(cfg.visualiser) ? cfg.visualiser : "off"
    readonly property string visualiser: Theme.reducedMotion ? "off" : visualiserChosen
    readonly property int visualiserHeight: cfg.visualiserSize === "small" ? 24 : cfg.visualiserSize === "large" ? 88 : 48
    readonly property bool visualiserStays: visualiser !== "off" && cfg.visualiserStays !== false
    readonly property int holdMs: Math.max(1000, Math.min(8000, Number(cfg.holdMs) || 3000))
    readonly property var events: Array.isArray(cfg.events) ? cfg.events : AL.ALL_EVENTS
    readonly property bool ownsNotifications: active && hasEvent("notifications")
    readonly property bool ownsVolume: active && hasEvent("volume")

    readonly property bool recording: active && hasEvent("recording") && CaptureService.recording
    readonly property int recordingSec: CaptureService.elapsed
    readonly property var activeTimer: active && hasEvent("timer") ? (TimeService.timers.find(t => t.endsAt > 0 && t.pausedLeft === null) || null) : null
    readonly property string activeTimerText: activeTimer ? TimeService.fmtLeft(TimeService.timerLeft(activeTimer)) : ""
    readonly property int herdrWaiting: active && hasEvent("herdr") ? HerdrService.needsYouCount : 0

    readonly property var topHerdrAgent: HerdrService.queue[0] || null

    property var transferState: null         // { id, title, progress }
    property string transientKind: ""
    property string transientTitle: ""
    property string transientBody: ""
    property string transientApp: ""
    property string transientUrgency: "normal"
    property string transientAction: ""
    property real transientValue: 0
    property bool transientMuted: false
    property int transientWs: 1
    property var transientNote: null         // the notification behind a "notify": its id, picture, icon and actions
    property int transientMore: 0            // how many more came in while it was up
    property var _parked: null               // an alert a short event covered; shown again after it
    property int holdPauseUsers: 0
    readonly property bool holdPaused: holdPauseUsers > 0

    function setHoldPause(delta) { holdPauseUsers = Math.max(0, holdPauseUsers + delta) }

    property bool _armed: false
    property int _lastNotifId: -1
    property double _lastNotifAt: 0         // a replaced notification keeps its id
    property string _lastTrack: ""
    property bool _lastCharging: false
    property int _lastAnnId: -1

    onActiveChanged: {
        if (active) {
            _lastNotifId = NotificationService.notifications.length > 0 ? (NotificationService.notifications[0].id || -1) : -1
            _lastNotifAt = NotificationService.notifications[0]?.timestamp ?? 0
            _lastTrack = MprisService.hasPlayer ? (MprisService.title + "::" + MprisService.artist) : ""
            _lastCharging = BatteryWatch.present && !BatteryWatch.discharging
            _lastAnnId = HerdrService.announcementId
            armTimer.restart()
        } else {
            armTimer.stop()
            _armed = false
            transferState = null
            clearTransient()
        }
    }

    onHoldPausedChanged: {
        if (!holdPaused && transientKind !== "") holdTimer.restart()
        else if (holdPaused) holdTimer.stop()
    }

    function hasEvent(k) { return events.indexOf(k) >= 0 }

    readonly property string profile: ContextProfile.current
    onProfileChanged: if (transientKind && !ContextProfile.allows(transientKind, transientUrgency)) clearTransient()

    Connections {
        target: ContextProfile
        enabled: root.active && root._armed
        function onProfileTransitioned(fromProfile, toProfile) {
            // Let the profile effects settle and discard superseded transitions in the same event turn.
            Qt.callLater(root.showProfile, toProfile)
        }
    }

    function showProfile(toProfile) {
        if (!active || !_armed || ContextProfile.hideAllToasts || toProfile !== ContextProfile.current) return
        const hints = { battery: qsTr("Effects paused to save power"), gaming: qsTr("Effects paused, alerts quiet"),
            coding: qsTr("Agent alerts first"), music: qsTr("The song stays in view"), focus: qsTr("Alerts quiet") }
        const names = { battery: qsTr("On battery"), gaming: qsTr("Gaming"), coding: qsTr("Coding"), music: qsTr("Music"), focus: qsTr("Focus") }
        flash("context", {
            app: toProfile, title: ["off", "normal"].includes(toProfile) ? qsTr("Back to normal") : names[toProfile] || toProfile,
            body: hints[toProfile] || qsTr("Your own settings"), force: true
        }, 2200)
    }

    function flash(kind, payload, durationMs) {
        if (!active && !payload?.force) return
        if (!payload?.force && !hasEvent(AL.eventKeyForKind(kind))) return
        const p = payload || {}
        if (!p.force && !ContextProfile.allows(kind, p.urgency)) return
        if (transientKind === "notify" && transientUrgency === "critical" && !(kind === "notify" && p.urgency === "critical")) return
        if (AL.comesBack(transientKind, kind)) _parked = _snapshot()
        else if (kind === "notify" || kind === "herdr") _parked = null
        transientMore = kind === "notify" && transientKind === "notify" && p.note && transientNote?.id !== p.note.id ? transientMore + 1 : 0
        transientNote = p.note || null
        transientKind = kind
        transientApp = String(p.app || "")
        transientTitle = String(p.title || "")
        transientBody = String(p.body || "")
        transientUrgency = String(p.urgency || "normal")
        transientAction = String(p.action || "")
        transientValue = p.value !== undefined ? Number(p.value) : 0
        transientMuted = Boolean(p.muted)
        transientWs = p.ws !== undefined ? Number(p.ws) : 1
        holdTimer.interval = Math.max(1000, Math.min(8000, Number(durationMs) || holdMs))
        if (!holdPaused) holdTimer.restart()
    }

    function _snapshot() {
        return { kind: transientKind, app: transientApp, title: transientTitle, body: transientBody, urgency: transientUrgency,
                 action: transientAction, value: transientValue, note: transientNote, more: transientMore }
    }
    // the time is up: an alert that was covered gets its turn again
    function _next() {
        const p = _parked
        clearTransient()
        if (!p || (p.note && !NotificationService.notifications.some(n => n.id === p.note.id && !n.dismissed))) return
        flash(p.kind, p, Math.min(holdMs, 2500))
        transientMore = p.more
    }

    function clearTransient() {
        holdTimer.stop()
        _parked = null
        transientNote = null
        transientMore = 0
        transientKind = ""
        transientTitle = ""
        transientBody = ""
        transientApp = ""
        transientUrgency = "normal"
        transientAction = ""
        transientValue = 0
        transientMuted = false
        transientWs = 1
    }

    function activateCurrent() {
        if (recording && (!transientKind || transientKind === "recording")) { CaptureService.recordToggle("screen"); return true }
        if (transientKind === "herdr") { HerdrService.toggleRequested(HerdrService.ipcOwner); return true }
        if (transientKind === "notify") { NotificationService.open(transientNote ? transientNote.id : _lastNotifId, () => Ui.notificationsOpen = true); clearTransient(); return true }
        if (transientKind === "music") { Ui.musicOpen = true; clearTransient(); return true }
        return false
    }

    IpcHandler {
        target: "activity"
        function pushTransfer(id: string, title: string, progress: real): string {
            if (!root.active || !root.hasEvent("transfer") || !ContextProfile.allows("transfer", "")) return "IGNORED"
            const p = Number(progress)
            if (!isFinite(p) || p >= 1 || p < 0) {
                root.transferState = null
                root.flash("transfer", { title: title || id || qsTr("Transfer done"), value: p < 0 ? -1 : 1 }, 2200)
                return "DONE"
            }
            root.transferState = { id: String(id || "tx"), title: String(title || "Transfer"), progress: AL.clamp(p, 0, 1) }
            return "OK"
        }
        function clearTransfer(): void { root.transferState = null }
    }

    Timer { id: armTimer; interval: 600; onTriggered: root._armed = root.active }
    Timer {
        id: holdTimer
        onTriggered: {
            if (root.holdPaused) { restart(); return }
            root._next()
        }
    }

    Connections {
        target: AudioService
        enabled: root.active && root._armed
        function onVolumeChanged() { root.flash("volume", { value: AudioService.volume, muted: AudioService.muted }, 1600) }
        function onMutedChanged() { root.flash("volume", { value: AudioService.volume, muted: AudioService.muted }, 1600) }
    }

    Connections {
        target: BatteryWatch
        enabled: root.active && root._armed
        function onDischargingChanged() {
            const charging = BatteryWatch.present && !BatteryWatch.discharging
            if (charging && !root._lastCharging) root.flash("charging", { value: Math.round(BatteryWatch.pct * 100) }, 2400)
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
            const list = NotificationService.notifications || []
            const up = root.transientNote   // read in the drawer, or taken back by its sender: it leaves here too
            if (up && !list.some(n => n.id === up.id && !n.dismissed)) root.clearTransient()
            if (list.length === 0) return
            const head = list[0]
            if (!head || head.dismissed || (head.id === root._lastNotifId && head.timestamp === root._lastNotifAt)) return
            root._lastNotifId = head.id; root._lastNotifAt = head.timestamp
            if (!head.toastActive || Ui.notificationsOpen) return
            // a critical alert keeps its card in the corner, which stays until it is answered: not shown twice
            if (root.enabled && head.urgency === "critical") return
            root.flash("notify", { app: head.appName || "Notify", title: head.summary || "", body: head.body || "", urgency: head.urgency || "normal", note: head }, Math.max(root.holdMs, head.holdMs || 0))
        }
    }

    // workspace switches no longer flash the pill (removed 2026-12-14: the user found the "WORKSPACE IV" popup noisy)

    Connections {
        target: HerdrService
        enabled: root.active && root._armed
        function onAnnouncementChanged() {
            if (HerdrService.announcementId === root._lastAnnId || !HerdrService.announcement) return
            root._lastAnnId = HerdrService.announcementId
            const a = HerdrService.announcement
            root.flash("herdr", { app: "HERDR", title: a.text || a.shortText || "", body: a.shortText || "" }, root.holdMs)
        }
    }

    Connections {
        target: PhoneSendService
        enabled: root.active && root._armed
        function onStatusChanged() {
            const st = PhoneSendService.status, to = PhoneSendService.target
            if (!st) return
            if (PhoneSendService.sending && !PhoneSendService.statusFault) { root.flash("transfer", { title: qsTr("Sending to %1").arg(to), value: 0 }, 2600); return }
            if (PhoneSendService.statusFault) root.flash("transfer", { title: to ? qsTr("Not sent to %1").arg(to) : qsTr("Not sent"), body: st.charAt(0) + st.slice(1).toLowerCase(), value: -1 }, 4000)
            else root.flash("transfer", { title: qsTr("Sent to %1").arg(to), value: 1 }, 2600)
        }
    }
}
