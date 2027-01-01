pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import "notify"
import "notify/NotifTarget.js" as Target
import "notify/NotifKeep.js" as Keep

// NotificationService — native freedesktop.org NotificationServer singleton (Quickshell.Services.Notifications).
// Maintains up to 50 notifications with urgency, actions, DND (persisted in ShellState.layout.dnd;
// critical ones still pop up), floating toast state, a read flag (markRead / markAllRead; an updated notification is unread again),
// click-to-open / action invocation (notify/NotifJump.qml goes to the sender's window), and the last 50 over a restart (notify/NotifStore.qml).
Singleton {
    id: root

    readonly property int maxEntries: 50
    readonly property bool dnd: (ShellState.layout || {}).dnd === true

    // Array of plain snapshots (newest first):
    // { id, appName, summary, body, urgency ("low"|"normal"|"critical"), timestamp, actions: [{id, label}], image, appIcon, desktopEntry, pid, dismissed, toastActive, read, passing,
    //   holdMs (how long its sender wants it up, 0: as usual), stays (until it is closed) }
    // One from before the restart has a number below zero, no buttons and no live notification behind it.
    property var notifications: []
    property var _liveMap: ({})
    readonly property bool keep: (ShellState.layout || {}).notifKeep !== false
    NotifStore { id: store; on: root.keep; list: root.notifications }
    Component.onCompleted: root.notifications = store.load()
    function flushNow() { store.flush() }       // shell.qml, when the shell stops

    readonly property var activeNotifications: {
        const out = []
        const list = root.notifications || []
        for (let i = 0; i < list.length; i++) {
            if (!list[i].dismissed) out.push(list[i])
        }
        return out
    }

    readonly property int unreadCount: activeNotifications.length          // every notification still in the history
    readonly property int newCount: activeNotifications.filter(e => !e.read).length   // of those, not yet seen

    function oneLine(n) { return Keep.oneLine(n) }          // the notch's single line says all of it; a card shows the others
    function isRead(id) { const e = root.notifications.find(n => n.id === id); return !!(e && e.read) }
    function markRead(id) {
        if (!root.notifications.some(e => e.id === id && !e.read)) return
        root.notifications = root.notifications.map(e => e.id === id ? Object.assign({}, e, { read: true }) : e)
    }
    function markAllRead() {
        if (!root.notifications.some(e => !e.read)) return
        root.notifications = root.notifications.map(e => e.read ? e : Object.assign({}, e, { read: true }))
    }

    readonly property var activeToasts: {
        const out = []
        const list = root.notifications || []
        for (let i = 0; i < list.length && out.length < 5; i++) {
            if (!list[i].dismissed && list[i].toastActive && (!root.dnd || list[i].urgency === "critical")) out.push(list[i])
        }
        return out
    }

    readonly property bool profileQuiet: ContextProfile.quiet
    onProfileQuietChanged: if (profileQuiet && notifications?.length) {
        notifications = notifications.map(e => e.toastActive && e.urgency !== "critical"
            ? Object.assign({}, e, { toastActive: false }) : e)
    }

    function setDnd(on) {
        const val = !!on
        ShellState.set("layout", "dnd", val)
        if (val) {
            // Quiet any currently floating toasts when DND turns on; critical ones stay up
            root.notifications = root.notifications.map(e => e.urgency === "critical" ? e : Object.assign({}, e, { toastActive: false }))
        }
    }

    function _plain(v) { return Keep.words(v) }
    function _urgencyName(u) {
        if (u === NotificationUrgency.Critical) return "critical"
        if (u === NotificationUrgency.Low) return "low"
        return "normal"
    }

    function dismissToast(id) {
        const list = root.notifications
        let changed = false
        const next = list.map(e => {
            if (e.id === id && e.toastActive) {
                changed = true
                return Object.assign({}, e, { toastActive: false })
            }
            return e
        })
        if (changed) root.notifications = next
    }

    function dismiss(id) {
        const key = String(id)
        const live = root._liveMap[key]
        if (live) {
            delete root._liveMap[key]
            try { live.dismiss() } catch (e) {}
        }
        root.notifications = root.notifications.map(e =>
            e.id === id ? Object.assign({}, e, { dismissed: true, toastActive: false }) : e
        )
    }

    function dismissAll() {
        const map = root._liveMap
        root._liveMap = ({})
        for (const k in map) {
            try { map[k].dismiss() } catch (e) {}
        }
        root.notifications = []
    }

    // the list searched: only what you see goes
    function dismissSome(ids) { for (const id of ids) dismiss(id) }

    // The sender closed it (CloseNotification, expiry, or a replaced/withdrawn notification). Our own dismiss()
    // and dismissAll() remove the live entry first, so they never reach here; the identity check keeps a stale
    // object from closing a newer notification that reused its id.
    function _onClosed(id, obj) {
        const key = String(id)
        if (root._liveMap[key] !== obj) return
        delete root._liveMap[key]
        root.notifications = root.notifications.map(e =>
            e.id === id ? Object.assign({}, e, { dismissed: true, toastActive: false }) : e
        )
    }

    // one of the shell's own, not sent over D-Bus: { appName, summary, body, holdMs (stays up at least this long) } and its actions
    // [{ id, label, run }], "default" being a click on it. Its id is far above the ones the server hands out
    property int _own: 1 << 30
    function post(note, acts) {
        const id = ++root._own, list = acts || []
        root._acts(id, list)
        root._put({
            id: id, appName: String(note.appName || "Chameleon"), summary: root._plain(note.summary), body: root._plain(note.body), urgency: "normal", timestamp: Date.now(),
            actions: list.map(a => ({ id: a.id, label: a.label })), image: "", appIcon: "", desktopEntry: "", pid: 0, hasInlineReply: false, inlineReplyPlaceholder: "",
            dismissed: false, toastActive: !root.dnd && ContextProfile.allows("notify", "normal"), read: false, holdMs: Math.max(5000, Number(note.holdMs) || 0)
        })
        return id
    }

    function _acts(id, list) {
        const map = Object.assign({}, root._liveMap)
        map[String(id)] = { own: true, actions: list.map(a => ({ identifier: a.id, invoke: a.run })), dismiss: () => {} }
        root._liveMap = map
    }
    // one of our own that is still in the list gets other buttons, without coming up again
    function rearm(id, list) {
        if (!root._liveMap[String(id)]?.own) return
        root._acts(id, list)
        root.notifications = root.notifications.map(e => e.id === id ? Object.assign({}, e, { actions: list.map(a => ({ id: a.id, label: a.label })) }) : e)
    }

    NotifJump { id: jump; onJumped: Ui.notificationsOpen = false }

    // a click on a notification: the sender's own "open" when it has one, and its window or app either way.
    // none(): it belongs to nothing that can be opened
    function open(id, none) {
        const e = root.notifications.find(n => n.id === id)
        if (!e) return
        markRead(id)
        if (root._liveMap[String(id)] && e.actions.some(a => a.id === "default")) invokeAction(id, "default")
        else { dismissToast(id); jump.go(e, false, none) }
    }
    // the same from the list, where a click also takes the notification away
    function openAndClear(id) { open(id); dismiss(id) }

    function invokeAction(id, actionId) {
        const e = root.notifications.find(n => n.id === id), a = e ? e.actions.find(x => x.id === actionId) : null
        const live = root._liveMap[String(id)]
        if (live && live.actions) {
            for (let i = 0; i < live.actions.length; i++) {
                const act = live.actions[i]
                if (act && act.identifier === actionId) {
                    try { act.invoke() } catch (e) {}
                    break
                }
            }
        }
        if (a && !live?.own && Target.opens(a.id, a.label)) jump.go(e, true)
        dismissToast(id)
    }

    function sendInlineReply(id, replyText) {
        if (!replyText || !replyText.trim()) return
        const live = root._liveMap[String(id)]
        if (live && live.hasInlineReply) {
            try { live.sendInlineReply(replyText) } catch (e) {}
        }
        dismissToast(id)
    }

    function formatTime(ts) {
        const d = new Date(ts), time = String(d.getHours()).padStart(2, "0") + ":" + String(d.getMinutes()).padStart(2, "0"), ago = Keep.daysAgo(ts, Date.now())
        return ago <= 0 ? time : ago === 1 ? qsTr("Yesterday %1").arg(time) : Qt.formatDate(d, "d MMM") + " " + time
    }

    readonly property var _parts: ["summary", "body", "urgency", "actions", "image", "appName", "appIcon", "desktopEntry", "hasInlineReply", "expireTimeout"]
    property var _stale: ({})
    function _changed(id, obj) { if (root._liveMap[String(id)] === obj) { root._stale[String(id)] = true; Qt.callLater(root._renew) } }      // its parts change one by one
    function _renew() {
        const ids = Object.keys(root._stale)
        root._stale = ({})
        for (const id of ids) if (root._liveMap[id]) root._put(root._snapshot(root._liveMap[id]))
    }
    function _snapshot(n) {
        const acts = []
        if (n.actions) {
            for (let i = 0; i < n.actions.length; i++) {
                const a = n.actions[i]
                if (a) acts.push({ id: String(a.identifier || ""), label: String(a.text || (a.identifier === "default" ? qsTr("Open") : a.identifier) || "ACTION") })
            }
        }

        const wish = Keep.wish(n.expireTimeout)
        return {
            id: n.id, holdMs: wish.holdMs, stays: wish.stays,
            appName: String(n.appName || "SYSTEM"),
            summary: root._plain(n.summary),
            body: root._plain(n.body),   // markup is not advertised (bodyMarkupSupported false): drop any tags a sender sends anyway
            urgency: root._urgencyName(n.urgency),
            timestamp: Date.now(),
            actions: acts,
            image: String(n.image || ""),
            appIcon: String(n.appIcon || ""),
            desktopEntry: String(n.desktopEntry || ""),
            pid: Number((n.hints || {})["sender-pid"]) || 0,
            hasInlineReply: Boolean(n.hasInlineReply),
            inlineReplyPlaceholder: String(n.inlineReplyPlaceholder || "Reply..."),
            dismissed: false,
            toastActive: (!root.dnd || n.urgency === NotificationUrgency.Critical) && ContextProfile.allows("notify", root._urgencyName(n.urgency)),
            read: false,
            passing: n.transient === true      // its sender asks not to keep it
        }
    }
    function _put(entry) {
        // Replace existing id if updated, prepend newest, cap at maxEntries
        const filtered = root.notifications.filter(e => e.id !== entry.id)
        filtered.unshift(entry)
        if (filtered.length > root.maxEntries) {
            const dropped = filtered.splice(root.maxEntries)
            for (let i = 0; i < dropped.length; i++) {
                const gone = root._liveMap[String(dropped[i].id)]
                if (gone) { try { gone.dismiss() } catch (e) {} }   // closes it for its sender too (notify-send --wait returns)
                delete root._liveMap[String(dropped[i].id)]
            }
        }
        root.notifications = filtered
    }

    NotificationServer {
        id: server
        bodySupported: true
        actionsSupported: true
        persistenceSupported: true
        imageSupported: true
        inlineReplySupported: true
        keepOnReload: false

        onNotification: (n) => {
            if (!n) return
            n.tracked = true
            const map = Object.assign({}, root._liveMap)
            map[String(n.id)] = n
            root._liveMap = map
            const nid = n.id
            n.closed.connect(() => root._onClosed(nid, n))
            // a sender that replaces its notification (notify-send -r, a chat, a download) changes this same object: onNotification does not run again
            for (const s of root._parts) n[s + "Changed"].connect(() => root._changed(nid, n))
            root._put(root._snapshot(n))
        }
    }
}
