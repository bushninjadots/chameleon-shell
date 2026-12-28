pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "./news/NewsLines.js" as Lines

// NewsService — the spoken news: what is new from the sources you chose (news sites, YouTube channels, podcasts), as a notification
// that is also read aloud (all of them layout.news.speak, one source its quiet), and the system updates that wait. Off until switched on (layout.news.enabled). tools/news.py looks at the sources every layout.news.every
// minutes; tools/news-say.py speaks with the radio's voices, on this computer, and is gone again when it has finished.
// It keeps quiet in a call, a game, at night and with Do not disturb (hush says why); the notifications still wait in their list.
Singleton {
    id: root
    readonly property var cfg: (ShellState.layout || {}).news || ({})
    readonly property bool enabled: cfg.enabled === true
    readonly property bool aloud: cfg.speak !== false      // says new things as they come; otherwise only when a notification is picked
    readonly property var sources: Array.isArray(cfg.sources) ? cfg.sources.map(Lines.source).filter(s => s !== null) : []
    readonly property bool live: enabled && (sources.length > 0 || withUpdates || withGames) && ShellState.allDomainsReady
    readonly property bool withUpdates: cfg.updates !== false
    readonly property bool withMusic: cfg.music !== false
    readonly property bool withGames: cfg.games !== false
    readonly property var followed: { const have = sources.map(s => s.url); return sources.concat(withGames ? Lines.games(GameLibrary.found).filter(g => !have.includes(g.url)) : []) }
    property var latest: []              // newest first, from all sources: what "read me the latest" reads
    property var errors: ({})            // feed address -> what is wrong with it, in words
    property double checkedAt: 0
    readonly property bool checking: checker.running
    readonly property bool speaking: talker.running
    property string trouble: ""          // why the voice did not work
    property int _turn: Math.floor(Math.random() * 60)

    // ── when to keep quiet ──
    property int _hour: new Date().getHours()
    readonly property var _around: ({ locked: SystemActivityService.locked, dnd: NotificationService.dnd, mic: PrivacyWatch.mic.length > 0,
        sharing: PrivacyWatch.screen.length > 0, game: GameService.playing, quiet: ContextProfile.quiet, radio: RadioService.on, night: cfg.night ?? "23-8", hour: _hour })
    readonly property string hush: Lines.hushed(_around)
    // while the radio plays, the news is told on the radio: Max Buffer cuts in (integrations/radio), unless something else asks for quiet too
    readonly property bool breaking: live && aloud && RadioService.on && cfg.breaking !== false && Lines.hushed(Object.assign({}, _around, { radio: false })) === ""
    onHushChanged: { if (hush && speaking && !talker.asked) stop(); if (!hush) { Qt.callLater(root._offer); Qt.callLater(root._hello); Qt.callLater(root._tellUpdates) } }

    function set(key, value) { const err = ShellState.set("layout", "news." + key, value); if (err) console.warn("chameleon: news:", err); return !err }

    // ── the sources ──
    property string findError: ""
    readonly property bool finding: finder.running || _queue.length > 0
    signal found(string name)
    function find(words) { const w = String(words || "").trim(); if (!w || finder.running) return; findError = ""; finder.idea = null; finder.command = [checker.tool, "find", w]; finder.running = true }
    readonly property var ideas: Lines.ideas(sources)
    property var _queue: []               // "follow them all": one after the other
    property var _failed: []
    function follow(some) { _failed = []; _queue = some.slice(); _follow() }
    function _follow() { if (finder.running || !_queue.length) return; const i = _queue[0]; _queue = _queue.slice(1); find(i.what); finder.idea = i }
    function silence(url, on) { set("sources", sources.map(s => s.url === url ? Lines.source({ kind: s.kind, url: s.url, name: s.name, quiet: on }) : s)) }
    function remove(url) { set("sources", sources.filter(s => s.url !== url)); latest = latest.filter(i => i.from !== url) }

    Process {
        id: finder
        property var idea: null
        stdout: StdioCollector { id: finds }
        onExited: {
            _add(Lines.parse(finds.text))
            if (idea && root.findError) root._failed = root._failed.concat(idea.name)
            if (root._queue.length) Qt.callLater(root._follow)
            else if (root._failed.length > 1 || idea && root._failed.length) root.findError = qsTr("Could not follow %1 now. Try again later.").arg(root._failed.join(", "))
        }
        function _add(r) {
            if (!r || !r.ok) { root.findError = r?.error || qsTr("That did not work. Try again."); return }
            if (idea?.call) r.name = idea.call
            const next = Lines.add(root.sources, r)
            if (!next) { root.findError = root.sources.length >= 40 ? qsTr("40 sources is the most.") : qsTr("You already follow that one."); return }
            if (root.set("sources", next)) { root.found(r.name); Qt.callLater(root.check) }      // what is there now is not news; what comes after it is
        }
    }

    // ── looking ──
    readonly property string _watched: sources.map(s => s.url).join("\n")
    on_WatchedChanged: if (live) soon.restart()
    onLiveChanged: if (live) soon.restart(); else { soon.stop(); stop() }
    Timer { id: soon; interval: root.checkedAt ? 1500 : 20000; onTriggered: if (root._awake || !root._hello()) root._wake() }      // after a start the desktop goes first
    Timer {
        interval: Math.max(15, Number(root.cfg.every) || 30) * 60000 * Math.max(1, ContextProfile.pollScale)
        repeat: true; running: root.live || root.aired
        onTriggered: { root.check(); root._trivia() }
    }
    // the radio's news show (96.4) reads the same sources, also with the spoken news switched off
    readonly property bool aired: RadioService.on && RadioService.st.station === "max" && !RadioService.st.flash && sources.length > 0 && ShellState.allDomainsReady
    onAiredChanged: if (aired && Date.now() - checkedAt > 600000) check()
    Timer { interval: 60000; repeat: true; running: root.live; onTriggered: root._hour = new Date().getHours() }
    function check() { _tellUpdates(); if (withGames && !GameLibrary.checked) { GameLibrary.freshen(0); games.restart() } else if (withGames) GameLibrary.freshen(6 * 3600000)
        if (followed.length === 0) return; if (checker.running) { checker.again = true; return } checker.running = true }

    Timer { id: games; interval: 8000; onTriggered: if (root.live && GameLibrary.checked) root.check() }      // the list of games is read once, then looked at

    Process {
        id: checker
        readonly property string tool: Quickshell.shellDir + "/tools/news.py"
        property bool again: false
        command: [tool, "check"]
        stdinEnabled: true
        stdout: StdioCollector { id: checks }
        onStarted: { write(JSON.stringify(root.followed)); stdinEnabled = false }
        onExited: {
            stdinEnabled = true
            const r = Lines.parse(checks.text)
            root.checkedAt = Date.now()
            if (r && r.ok) {
                const mine = i => root.followed.some(s => s.url === i.from)
                root.latest = r.latest.filter(mine); root.errors = r.errors
                if (root.enabled) root.announce(r.new.filter(mine))
                root._missed([])
            } else console.warn("chameleon: news:", r?.error || "no answer")
            if (again) { again = false; Qt.callLater(root.check) }
        }
    }

    // ── catch me up: what came and was not heard, told in two minutes ──
    property var missed: []
    property int _held: 0                // came while it had to be quiet
    property bool _telling: false        // the show waits for its list
    function catchUp() { _telling = true; _held = 0; _missed([]) }
    function _missed(heard) { misser.heard = misser.heard.concat(heard); if (!misser.running) misser.running = true; else misser.again = true }
    function _offer() {
        const n = _held; _held = 0
        if (live && aloud && n >= 3) NotificationService.post({ appName: qsTr("Spoken news"), summary: qsTr("%1 things came in while it was quiet").arg(n), body: qsTr("Hear them in two minutes at most.") },
            [{ id: "default", label: qsTr("Catch me up"), run: catchUp }, { id: "catch", label: qsTr("Catch me up"), run: catchUp }])
    }
    Process {
        id: misser
        property var heard: []
        property bool again: false
        command: [checker.tool, "missed"]
        stdinEnabled: true
        stdout: StdioCollector { id: misses }
        onStarted: { write(JSON.stringify(heard)); heard = []; stdinEnabled = false }
        onExited: {
            stdinEnabled = true
            const r = Lines.parse(misses.text)
            if (r && r.ok) root.missed = r.items
            if (again) { again = false; Qt.callLater(root._missed, []); return }
            if (!root._telling) return
            root._telling = false
            const show = Lines.roundup((root.updates ? [root.updates] : []).concat(root.missed), root._turn++, cfg.voice)
            show[0].show = { appName: qsTr("Spoken news"), summary: qsTr("Catching you up"), body: qsTr("%1 things").arg(root.missed.length + (root.updates ? 1 : 0)), holdMs: show.reduce((t, l) => t + Lines.lasts(l.say), 0) * 1000 }
            root.read(show, false, true)
        }
    }

    // ── the first word of the day, soon after the shell started ──
    readonly property double _since: Date.now()
    property bool _greeted: false
    function _wake() { _awake = true; check() }
    function _hello() {
        if (_greeted || cfg.hello === false || !live || aloud && hush || Date.now() - _since > 600000 || greeter.running) return false
        _greeted = true; greeter.running = true
        return true
    }
    Process {
        id: greeter
        command: [checker.tool, "hello"]
        stdout: StdioCollector { id: greets }
        onExited: {
            const w = WeatherService.ok ? qsTr("%1 degrees and %2").arg(Math.round(Number(WeatherService.current.temp) || 0)).arg(WeatherService.condition.toLowerCase()) : ""
            if (Lines.parse(greets.text)?.tell === true && root.live) root.announce([Lines.hello(new Date(), w)])
            if (!root._awake) root._wake()
        }
    }

    // ── the band that plays: one sentence of its Wikipedia article (ArtistService), as a new band starts ──
    readonly property string _band: _awake && live && withMusic && MprisService.playing && MprisService.album ? MprisService.artist : ""      // a video in the browser has no album
    property string _told: ""
    on_BandChanged: if (_band && _band !== _told) song.restart()
    Timer { id: song; interval: 4000; onTriggered: if (root._band && !root.hush) { ArtistService.request(root._band); root._fact() } }
    Connections { target: ArtistService; enabled: root._band !== ""; function onInfoChanged() { root._fact() } }
    function _fact() {
        const who = _band && _band !== _told && !hush && !facts.running ? ArtistService.get(_band) : null
        if (!who) return
        _told = _band
        if (!who.none) { facts.who = who; facts.running = true }
    }
    Process {
        id: facts
        property var who: null
        command: [checker.tool, "fact"]
        stdinEnabled: true
        stdout: StdioCollector { id: factoid }
        onStarted: { write(JSON.stringify({ name: who.name, wiki: who.wiki, story: who.story })); stdinEnabled = false }
        onExited: { stdinEnabled = true; const i = Lines.parse(factoid.text)?.item; if (i && root.live) root.announce([i]) }
    }

    // ── a fact now and then (news.py keeps the hours between two) ──
    function _trivia() { if (cfg.facts !== false && live && !(aloud && hush) && !oddity.running) oddity.running = true }
    Process {
        id: oddity
        command: [checker.tool, "trivia"]
        stdout: StdioCollector { id: odd }
        onExited: { const i = Lines.parse(odd.text)?.item; if (i && root.live) root.announce([i]) }
    }

    // ── the website that is open, only when that is switched on (tools/news-site.py) ──
    Timer { interval: 120000; repeat: true; running: root.live && root._awake && root.cfg.site === true && !(root.aloud && root.hush) && !root.speaking; onTriggered: if (!visitor.running) visitor.running = true }
    Process {
        id: visitor
        command: [Quickshell.shellDir + "/tools/news-site.py"]
        stdout: StdioCollector { id: visit }
        onExited: { const i = Lines.parse(visit.text)?.item; if (i && root.live && root.cfg.site === true) root.announce([i]) }
    }

    // ── the system updates: counted by UpdatesService, which looks every 30 minutes while somebody wants to know ──
    property bool _awake: false
    readonly property bool _counting: live && withUpdates && _awake
    on_CountingChanged: UpdatesService.users += _counting ? 1 : -1
    readonly property var updates: withUpdates && UpdatesService.lastMs > 0 ? Lines.updates(UpdatesService.list, UpdatesService.total, UpdatesService.aur) : null
    Connections { target: UpdatesService; enabled: root._counting; function onLastMsChanged() { Qt.callLater(root._tellUpdates) } }
    // once a day at most (news.py remembers). One that would be spoken waits until it may be
    function _tellUpdates() { if (_counting && updates && (!(aloud && hush) || breaking) && !teller.running) { teller.item = updates; teller.list = UpdatesService.list; teller.running = true } }
    Process {
        id: teller
        property var item: null
        property var list: []
        command: [checker.tool, "updates"]
        stdinEnabled: true
        stdout: StdioCollector { id: told }
        onStarted: { write(JSON.stringify(list)); stdinEnabled = false }
        onExited: { stdinEnabled = true; if (Lines.parse(told.text)?.tell === true && root.live) root.announce([item]) }
    }

    // ── telling ──
    function announce(fresh) {
        if (!fresh.length) return; NewsPage.keep(fresh)
        const flash = breaking ? Lines.flash(fresh.filter(i => !sources.some(s => s.url === i.from && s.quiet))) : []
        if (flash.length) { RadioService.send({ do: "breaking", items: flash }); _missed(flash.map(i => i.id).filter(id => id)) }
        if (aloud && hush) _held += fresh.length - flash.length
        const p = Lines.pick(fresh, i => sources.some(s => s.url === i.from && s.quiet)), say = aloud && !hush ? p.say : []
        if (say.length && speaking) { _waiting = _waiting.concat(fresh); return }      // its turn comes when this has been said
        for (const i of p.show) if (!say.includes(i)) show(i, 0)
        if (say.length) read(say, true, false)
    }
    // read them out. withNotes: each one's notification appears as its turn comes. asked: a person pressed the button, so nothing hushes it. page: on the Front page, which shows the voice itself
    function read(items, withNotes, asked, page) {
        if (!items.length) return
        if (asked && talker.running && !talker.cut && (talker.next ? talker.next[0] : talker.items)[0] === items[0] && (talker.next || talker.at <= 0)) return      // clicked again while it gets ready
        if (asked && withNotes) show(items[0], 15000, true)
        if (talker.running) { if (talker.next?.[1] && talker.next[2]) show(talker.next[0][0], 0); talker.next = [items, withNotes, asked, page]; talker.running = false; return }
        const v = Lines.voice(cfg.voice)
        trouble = ""; NewsVoice.onPage = page === true
        talker.items = items; talker.at = -1; talker.withNotes = withNotes; talker.asked = asked
        talker.job = JSON.stringify({ voice: v.id, manner: v.manner, blend: v.blend, speed: v.speed, volume: Lines.VOLUMES[cfg.volume] || Lines.VOLUMES.normal, asked: asked, lines: items.map(i => Lines.sounded(i.say || Lines.line(i, cfg.style || "host", _turn++, v.v))) })
        if (asked) NewsVoice.wait(items[0])
        talker.running = true
    }
    property var _waiting: []
    function _settings() { Ui.settingsTab = "panels/news"; Ui.settingsOpen = true }
    function readLatest() { read((updates ? [updates] : []).concat(latest).slice(0, 5), false, true) }
    function sample() { read([{ title: qsTr("This is how I sound"), say: cfg.voice === "dad" ? qsTr("Oh, hey. I'll tell you what's new. Then I'm going back to the couch.") : qsTr("Hi! I'll tell you what's new, and then I'll leave you alone. Deal?") }], false, true) }
    function stop() { if (talker.running) { talker.cut = true; talker.next = null; talker.running = false } }

    // its buttons. A click on it reads it out; while it is being read, a click opens it
    function _acts(item, talking, soon) {
        const open = () => AppCatalog.open(item.url), acts = []
        if (!talking) acts.push({ id: "default", label: qsTr("Listen"), run: () => root.read([item], true, true) }, { id: "listen", label: qsTr("Listen"), run: () => root.read([item], true, true) })
        else if (soon) acts.push({ id: "default", label: qsTr("Listen"), run: () => {} })      // a second click, too early
        else if (item.url) acts.push({ id: "default", label: qsTr("Open"), run: open })
        if (item.kind === "updates") acts.push({ id: "update", label: qsTr("Update"), run: () => UpdatesService.upgrade() })
        if (item.kind === "podcast" && item.audio) acts.push({ id: "play", label: qsTr("Play"), run: () => AppCatalog.open(item.audio) })
        else if (item.url) acts.push({ id: "open", label: item.kind === "youtube" ? qsTr("Watch") : qsTr("Open"), run: open })
        if (talking) acts.push({ id: "hush", label: qsTr("Stop talking"), run: () => root.stop() })
        return acts
    }
    function show(item, ms, soon) {
        if (item.note) NotificationService.dismiss(item.note)
        item.note = NotificationService.post({ appName: item.source, summary: item.title, body: soon ? qsTr("Getting the voice ready…") : Lines.body(item), holdMs: ms, quiet: ms > 0 && NewsVoice.taken }, _acts(item, ms > 0, soon))
    }
    function _said(item) { if (item?.note) NotificationService.rearm(item.note, _acts(item, false)) }

    Process {
        id: talker
        property var items: []
        property int at: -1
        property bool withNotes: false
        property bool asked: false
        property bool cut: false            // told to stop: what waits is shown, not said
        property var next: null
        property int note: 0                // of a whole show
        property var ears: []               // ids of what was said to its end
        function heard(n) { const i = items[n]; if (i) ears = ears.concat(i.ids || (i.id ? [i.id] : [])) }
        property string job: ""
        property string said: ""
        command: [Quickshell.shellDir + "/tools/news-say.py"]
        stdinEnabled: true
        stdout: SplitParser {
            onRead: l => {
                if (NewsVoice.hear(l)) return      // a sentence, for the pop-up
                const n = Lines.now(l)
                if (!n || !talker.items[n.n]) return
                if (talker.withNotes) root._said(talker.items[talker.at])
                talker.heard(talker.at)
                talker.at = n.n
                NewsVoice.begin(talker.items[n.n])
                const show = talker.items[n.n].show
                if (show) talker.note = NotificationService.post(Object.assign({ quiet: NewsVoice.taken }, show), [{ id: "hush", label: qsTr("Stop talking"), run: () => root.stop() }])
                root._pause()
                if (talker.withNotes) root.show(talker.items[n.n], n.ms)
            }
        }
        stderr: SplitParser { onRead: l => { if (l.trim()) talker.said = l.trim() } }
        onStarted: { said = ""; write(job); stdinEnabled = false }
        onExited: code => {
            stdinEnabled = true
            NewsVoice.end()
            if (code === 3) { root.trouble = qsTr("The voices are not on this computer yet."); RadioService.measure() }
            else if (code !== 0 && !cut && !next) { root.trouble = said || qsTr("The voice did not work."); console.warn("chameleon: news:", root.trouble) }
            // what was not reached is still news: it goes in the list, silently, unless it is there already
            if (withNotes) root._said(items[at])
            if (withNotes) for (const i of items.slice(at + 1)) if (!i.note || asked && next?.[0][0] !== i) root.show(i, 0)
            if (code !== 0 && code !== 3 && asked && !cut && !next) NotificationService.post({ appName: qsTr("Spoken news"), summary: qsTr("The voice did not work"), body: root.trouble }, [{ id: "default", label: qsTr("Settings"), run: root._settings }])
            if (code === 3 && asked && withNotes) NotificationService.post({ appName: qsTr("Spoken news"), summary: root.trouble, body: qsTr("Download them once in Settings › Panels › News, and then it can talk.") },
                [{ id: "default", label: qsTr("Open"), run: root._settings }, { id: "open", label: qsTr("Settings"), run: root._settings }])
            if (code === 0) heard(at)
            if (ears.length) root._missed(ears)
            if (note) NotificationService.dismiss(note)
            ears = []; note = 0
            const n = next, w = root._waiting, silent = cut || code === 3
            items = []; next = null; cut = false; root._waiting = []
            if (n) { root._waiting = w; Qt.callLater(root.read, n[0], n[1], n[2], n[3]); return }
            root._resume()
            if (silent) for (const i of w) root.show(i, 0)
            else if (w.length) Qt.callLater(root.announce, w)
        }
    }

    // music stops for the voice and goes on after it
    property var _paused: []
    function _pause() {
        if (cfg.pause === false || _paused.length) return
        _paused = MprisService.players.filter(p => p.isPlaying && p.canPause)
        for (const p of _paused) p.pause()
    }
    function _resume() { for (const p of _paused) if (MprisService.players.includes(p) && !p.isPlaying && p.canPlay) p.play(); _paused = [] }

    // ── the voices, shared with the radio (integrations/radio) ──
    readonly property bool voices: RadioService.files.voices
    readonly property bool fetching: voiceGetter.running
    property string fetchStep: ""
    function fetchVoices() { if (fetching) return; trouble = ""; fetchStep = ""; voiceGetter.running = true }
    Process {
        id: voiceGetter
        command: [Quickshell.shellDir + "/integrations/radio/station.sh", "voices"]
        stdout: SplitParser { onRead: l => { const m = /^STEP (.+)$/.exec(l); if (m) root.fetchStep = m[1] + "." } }
        stderr: SplitParser { onRead: l => { if (l.trim()) root.trouble = l.trim() } }
        onExited: code => { root.fetchStep = ""; if (code === 0) root.trouble = ""; else if (!root.trouble) root.trouble = qsTr("That did not work. Try again."); RadioService.measure() }
    }
}
