pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.services
import "activity/ActivityHeatmapMath.js" as AM

// SystemActivityService — estimated active session time, per day, hour, context profile and app.
// Excludes locked sessions and input idle periods of five minutes or longer. Historical data predates idle tracking.
// Coding minutes mean active time in the coding profile, not verified coding activity.
// A 60 s tick counts one minute while the screen isn't locked
// ($XDG_RUNTIME_DIR/chameleon-lock.locked, which the lock creates and tools/lock.sh removes on unlock).
// History persists in $XDG_STATE_HOME/chameleon/system-activity.json, written every 5 min and at midnight.
// Days before that history come from tools/sys-activity-seed.py (boot log), read once at start;
// commit counts come from GitActivityService.localGitDays while something holds that service.
Singleton {
    id: root

    readonly property var profileKeys: ["coding", "normal", "focus", "music", "gaming", "battery", "presentation"]

    // persisted: {days: {date: {activeMin, codingMin}}, today: {date, hours[24], profiles{}, apps{}}}
    property var _days: ({})
    property var _today: _blankToday(AM.dateKey(new Date()))
    property var _seed: ({})
    property int _rev: 0              // bumped on every change so the derived bindings below re-evaluate
    property bool _loaded: false
    property bool _dirty: false
    property bool _locked: false
    readonly property bool enabled: !ShellState.safeMode && ShellState.layout.activityTracking !== false
    readonly property bool trackApps: ShellState.layout.activityTrackApps !== false
    property bool _includeLegacySeed: true
    property double _lastTick: Date.now()
    property bool _saving: false
    property string saveError: ""
    readonly property bool idle: idleLoader.item ? idleLoader.item.isIdle : false
    // ext-idle-notify needs a Wayland compositor: without one (offscreen QA, CI) there is no idle signal, never a warning
    LazyLoader { id: idleLoader; active: Boolean(Quickshell.env("WAYLAND_DISPLAY")); IdleMonitor { timeout: 300; respectInhibitors: false } }

    // ActivityHeatmapMath caches the grid dates per day (2026-12-20)
    readonly property var days: (_rev, AM.mergeSystemDays(_days, _seed, GitActivityService.localGitDays, 20, "all"))
    readonly property var codingDays: (_rev, AM.mergeSystemDays(_days, ({}), GitActivityService.localGitDays, 20, "coding"))
    readonly property var _todayRec: (_rev, _days[_today.date] || ({ activeMin: 0, codingMin: 0 }))
    readonly property int todayActiveMin: Number(_todayRec.activeMin) || 0
    readonly property int todayCodingMin: Number(_todayRec.codingMin) || 0
    readonly property int todayCommits: Number((GitActivityService.localGitDays || {})[_today.date]) || 0
    readonly property var todayHours: (_rev, _today.hours.slice())
    readonly property var todayProfiles: (_rev, Object.assign({}, _today.profiles))
    readonly property var topApps: (_rev, Object.keys(_today.apps).map(k => ({ name: k, minutes: _today.apps[k] }))
                                                .sort((a, b) => b.minutes - a.minutes).slice(0, 5))
    readonly property int streak: AM.computeStreaks(days).current
    readonly property int codingStreak: AM.computeStreaks(codingDays).current

    function formatMinutes(mins) { return AM.formatMinutes(mins) }

    function _blankToday(date) {
        const profiles = {}
        for (const k of profileKeys) profiles[k] = 0
        return { date: date, hours: new Array(24).fill(0), profiles: profiles, apps: {} }
    }

    onEnabledChanged: _lastTick = Date.now()
    onIdleChanged: _lastTick = Date.now()
    readonly property bool locked: _locked
    readonly property bool loaded: _loaded
    onLockedChanged: _lastTick = Date.now()

    function _tick() {
        if (!_loaded) return
        const now = new Date()
        const elapsed = now.getTime() - _lastTick
        _lastTick = now.getTime()
        const key = AM.dateKey(now)
        if (key !== _today.date) {      // midnight: start a new day and write the old one now
            _today = _blankToday(key)
            _dirty = true
            save()
            _rev++
        }
        if (!enabled || _locked || idle || elapsed < 45000 || elapsed > 90000) return
        const rec = _days[key] || { activeMin: 0, codingMin: 0 }
        rec.activeMin = Math.min(1440, (Number(rec.activeMin) || 0) + 1)
        const profile = profileKeys.indexOf(ContextProfile.current) >= 0 ? ContextProfile.current : "normal"
        if (profile === "coding") rec.codingMin = Math.min(rec.activeMin, (Number(rec.codingMin) || 0) + 1)
        _days[key] = rec
        _today.hours[now.getHours()] = Math.min(60, _today.hours[now.getHours()] + 1)
        _today.profiles[profile] += 1
        // read only: Hypr fills activeWindow while someone else holds windowUsers; never bump it here
        const win = trackApps && Hypr.windowsWanted && Hypr.windowSnapshotFresh ? Hypr.activeWindow : null
        const app = win && win.class ? String(win.class).trim().toLowerCase() : ""
        if (app) _recordApp(app)
        else if (trackApps && !appProbe.running) {
            appProbe.day = key
            appProbe.running = true
        }
        _dirty = true
        _rev++
    }

    function _recordApp(app) {
        if (!app || app === "__proto__") return
        const apps = _today.apps
        apps[app] = (Object.prototype.hasOwnProperty.call(apps, app) ? Number(apps[app]) || 0 : 0) + 1
    }

    Process {
        id: appProbe
        property string day
        command: ["python3", Quickshell.shellDir + "/tools/active-app.py"]
        stdout: StdioCollector {
            onStreamFinished: {
                const app = text.trim()
                if (!app || !root.trackApps || root._locked || appProbe.day !== root._today.date) return
                root._recordApp(app)
                root._dirty = true
                root._rev++
            }
        }
    }

    function save() {
        if (ShellState.safeMode || !_loaded || !_dirty || _saving) return
        // keep 140 days
        const cutoff = new Date()
        cutoff.setDate(cutoff.getDate() - 140)
        const keep = AM.dateKey(cutoff)
        const days = {}
        for (const k of Object.keys(_days)) if (k > keep) days[k] = _days[k]
        _days = days
        _saving = true
        _dirty = false
        store.setText(JSON.stringify({ version: 2, includeLegacySeed: _includeLegacySeed, days: days, today: _today }) + "\n")
    }

    function _load(text) {
        let j = null
        try { j = JSON.parse(text) } catch (e) {}
        if (j && typeof j === "object") {
            _includeLegacySeed = j.includeLegacySeed !== false
            if (!_includeLegacySeed) _seed = ({})
            _days = {}
            if (j.days && typeof j.days === "object" && !Array.isArray(j.days)) {
                for (const k of Object.keys(j.days)) {
                    const r = j.days[k]
                    if (!/^\d{4}-\d{2}-\d{2}$/.test(k) || !r || typeof r !== "object") continue
                    const active = Math.min(1440, Math.max(0, Number(r.activeMin) || 0))
                    _days[k] = { activeMin: active, codingMin: Math.min(active, Math.max(0, Number(r.codingMin) || 0)) }
                }
            }
            const t = j.today
            if (t && t.date === AM.dateKey(new Date()) && Array.isArray(t.hours) && t.hours.length === 24) {
                _today = { date: t.date, hours: t.hours.map(n => Math.min(60, Math.max(0, Number(n) || 0))),
                           profiles: _fromPairs(profileKeys.map(k => [k, Math.min(1440, Math.max(0, Number((t.profiles || {})[k]) || 0))])), apps: _fromPairs(Object.entries(t.apps && typeof t.apps === "object" && !Array.isArray(t.apps) ? t.apps : {}).filter(([k, v]) => k !== "__proto__" && k !== "constructor" && k !== "prototype" && Number.isFinite(Number(v))).map(([k, v]) => [k, Math.min(1440, Math.max(0, Number(v)))])) }
            }
        }
        _loaded = true
        _rev++
    }

    // Object.fromEntries is missing from this QML JS engine
    function _fromPairs(pairs) { const o = {}; pairs.forEach(p => o[p[0]] = p[1]); return o }
    // Explicit user action only; boot-log estimates must not reappear after erasure.
    function clearHistory() {
        if (ShellState.safeMode) return
        _includeLegacySeed = false
        _days = ({})
        _seed = ({})
        _today = _blankToday(AM.dateKey(new Date()))
        _lastTick = Date.now()
        _dirty = true; _rev++
        save()
    }

    readonly property string _run: Quickshell.env("XDG_RUNTIME_DIR") || ""
    readonly property string _stateDir: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/chameleon"

    FileView {
        id: store
        path: root._stateDir + "/system-activity.json"
        printErrors: false
        atomicWrites: true
        onLoaded: root._load(text())
        onLoadFailed: root._load("")     // no file yet: start empty, first save creates it
        onSaved: { root._saving = false; root.saveError = ""; if (root._dirty && !root._includeLegacySeed) Qt.callLater(root.save) }
        onSaveFailed: error => { root._saving = false; root._dirty = true; root.saveError = String(error) }
    }
    FileView {
        id: lockMark
        path: root._run ? root._run + "/chameleon-lock.locked" : ""
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: root._locked = true
        onLoadFailed: root._locked = false
    }

    Timer { interval: 60 * 1000; repeat: true; running: root.enabled; onTriggered: root._tick() }
    Timer { interval: 5 * 60 * 1000; repeat: true; running: root._loaded && root._dirty; onTriggered: root.save() }

    Process {
        id: seedProc
        command: [Quickshell.shellDir + "/tools/sys-activity-seed.py"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { const j = JSON.parse(text); if (root._includeLegacySeed && j && j.days) { root._seed = j.days; root._rev++ } } catch (e) {}
            }
        }
    }
    onLoadedChanged: if (loaded && enabled && _includeLegacySeed) seedProc.running = true
    Component.onDestruction: {
        // Routine writes stay asynchronous; the final small snapshot is blocking on orderly shutdown.
        if (_saving) store.waitForJob()
        if (_dirty && _loaded) {
            _saving = false
            store.blockWrites = true
            save()
        }
    }

    IpcHandler {
        target: "sysactivity"
        function status(): string {
            return JSON.stringify({ loaded: root._loaded, locked: root._locked, idle: root.idle, enabled: root.enabled, trackApps: root.trackApps, saveError: root.saveError, todayActiveMin: root.todayActiveMin,
                                    todayCodingMin: root.todayCodingMin, todayCommits: root.todayCommits,
                                    streak: root.streak, codingStreak: root.codingStreak, topApps: root.topApps })
        }
        function flush(): string { if (ShellState.safeMode) return "ERR: safe mode"; root._dirty = true; root.save(); return root._loaded ? "save requested" : "not loaded yet" }
    }
}
