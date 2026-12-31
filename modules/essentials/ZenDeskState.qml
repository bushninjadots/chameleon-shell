import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

// ZenDeskState — what modules/ZenDesk.qml answers the Zen start page with, and what its buttons do. Counts as one user of
// each service for as long as it lives; the program list only while the page shows it.
Scope {
    id: root
    property bool listing: false
    onListingChanged: ProcessService.users += listing ? 1 : -1
    Component.onCompleted: _use(1)
    Component.onDestruction: { listing = false; _use(-1) }
    function _use(n) {
        SystemStats.detailUsers += n; NetworkService.rateUsers += n; NetworkService.scanUsers += n
        BrightnessService.users += n; WeatherService.users += n; UpdatesService.users += n
        GitActivityService.users += n; LyricsService.users += n; MprisService.users += n
    }

    // ── the calendar file of the Control Center ──
    readonly property string today: Qt.formatDate(clock.date, "yyyy-MM-dd")
    readonly property string calendar: ControlCenterService.calendarPath
    property var events: []
    property string calendarError: ""
    SystemClock { id: clock; precision: SystemClock.Hours }
    function _agenda() {
        if (!calendar || agenda.running) return
        agenda.command = ["timeout", "6", "python3", Quickshell.shellDir + "/tools/bento-agenda.py", calendar, today,
                          ChronoService.tzValid ? ChronoService.clockTimezone : ""]
        agenda.running = true
    }
    onCalendarChanged: { events = []; calendarError = ""; _agenda() }
    onTodayChanged: _agenda()
    Timer { interval: 5 * 60000; running: true; repeat: true; triggeredOnStart: true; onTriggered: root._agenda() }
    Process {
        id: agenda
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const r = JSON.parse(text)
                    root.events = Array.isArray(r.events) ? r.events : []
                    root.calendarError = r.error || ""
                } catch (e) { root.calendarError = qsTr("Could not read the calendar.") }
            }
        }
    }

    function _round(list, digits) { const k = Math.pow(10, digits); return list.map(v => Math.round(v * k) / k) }

    function read(song, list) {
        listing = list
        const s = SystemStats, w = WeatherService, g = GitActivityService, m = MprisService, l = LyricsService
        const key = Qt.md5(l.key)
        const out = {
            stats: {
                every: s.sampleIntervalMs / 1000, cpu: _round(s.cpuHist, 3), gpu: s.gpu < 0 ? [] : _round(s.gpuHist, 3), mem: _round(s.memHist, 3),
                rx: _round(s.rxHist, 0), tx: Math.round(NetworkService.txRate), temp: Math.round(s.cpuTemp), used: s.memUsedGiB, total: s.memTotalGiB,
                cores: _round(s.cores, 2), disk: [s.diskUsed, s.diskSize], top: s.topProcs
            },
            weather: { ok: w.ok, error: w.error, place: w.placeName, now: w.current, word: w.condition, units: w.units, hourly: w.hourly,
                       daily: w.daily.map(d => Object.assign({ word: w.label(d.code) }, d)) },
            github: { ok: g.ghOk, message: g.ghMessage, prs: g.ghOpenPrs, week: g.ghWeek, today: g.ghToday, streak: g.ghStreak,
                      login: g.ghLogin, days: g.ghDays.map(d => [d.date, d.count, d.level]) },
            updates: { known: UpdatesService.checked && UpdatesService.lastMs > 0, count: UpdatesService.total, busy: UpdatesService.upgradePending },
            agenda: { file: calendar !== "", error: calendarError, events: events },
            notes: NotesService.items.filter(n => !n.done || Date.now() - n.updatedAt < 86400000).slice(0, 40)
                .map(n => ({ id: n.id, text: String(n.text || n.body || "").slice(0, 200), done: n.done === true, todo: n.kind === "todo", day: n.day || "" })),
            controls: {
                wifi: NetworkService.wifiOn, wifiName: NetworkService.ssid, wired: NetworkService.wired,
                bt: NetworkService.btAvailable ? NetworkService.btOn : null, btName: (NetworkService.btDevices.find(d => d.connected) || {}).name || "",
                dnd: NotificationService.dnd, night: NightLightService.enabled, awake: CaffeineService.enabled,
                mic: AudioService.source?.audio ? !AudioService.micMuted : null,
                volume: AudioService.sink?.audio ? Math.round(AudioService.volume * 100) : null, muted: AudioService.muted,
                brightness: BrightnessService.available ? Math.round(BrightnessService.brightness * 100) : null,
                error: NetworkService.wifiRadioError || NetworkService.btRadioError || NightLightService.error
            },
            player: { none: !m.hasPlayer, title: m.title, artist: m.artist, album: m.album, playing: m.playing, position: m.now(), length: m.length,
                      art: String(m.artUrl), seek: m.canSeek, next: m.canNext, previous: m.canPrevious, song: key, nudge: l.nudge }
        }
        // the words are long and stay the same for a whole song
        if (song !== key || !l.synced.length) out.lyrics = l.synced
        if (list) out.programs = { error: ProcessService.errorMsg || ProcessService.listError,
            rows: ProcessService.processes.slice().sort((a, b) => b.cpu - a.cpu || b.rssMiB - a.rssMiB).slice(0, 14)
                .map(p => ({ pid: p.pid, id: p.identity, name: p.comm, cpu: p.cpu, mb: Math.round(p.rssMiB), keep: p.critical })) }
        return out
    }

    // -> "" when done, or "ERR: …"
    function act(name, value) {
        const on = value === "1", n = Number(value)
        switch (name) {
        case "wifi": NetworkService.setWifi(on); return ""
        case "bt": NetworkService.setBt(on); return ""
        case "dnd": NotificationService.setDnd(on); return ""
        case "night": NightLightService.setEnabled(on); return ""
        case "awake": CaffeineService.setEnabled(on); return ""
        case "mic": if (AudioService.micMuted === on) AudioService.toggleMicMute(); return ""
        case "volume": if (!Number.isFinite(n)) return "ERR: not a number"; AudioService.unmute(); AudioService.setVolume(n / 100); return ""
        case "brightness": if (!Number.isFinite(n)) return "ERR: not a number"; BrightnessService.set(n / 100); return ""
        case "update": UpdatesService.upgrade(); return ""
        case "toggle": MprisService.togglePlay(); return ""
        case "next": MprisService.next(); return ""
        case "previous": MprisService.previous(); return ""
        case "seek": if (!Number.isFinite(n)) return "ERR: not a number"; MprisService.seekTo(n); return ""
        case "note": { const r = NotesService.capture(value, "todo"); return r.ok ? "" : "ERR: " + r.message }
        case "tick": return NotesService.toggleDone(value) ? "" : "ERR: that note is gone"
        case "end": {
            const p = ProcessService.processes.find(q => q.pid + ":" + q.identity === value)
            if (!p || p.critical) return "ERR: that program is gone"
            ProcessService.terminate(p.pid, p.comm, p.identity)
            return ProcessService.errorMsg ? "ERR: " + ProcessService.errorMsg : ""
        }
        }
        return "ERR: unknown action"
    }
}
