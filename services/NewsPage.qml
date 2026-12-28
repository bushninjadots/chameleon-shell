pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "./news/PageRules.js" as Rules
import "./news/NewsLines.js" as Lines

// NewsPage — the stories of the Front page widget (modules/widgets/PaperWidget.qml): the newest of your sources, the updates that
// wait and what was told today, with their pictures. A picture is fetched once from the story's own site (tools/news.py picture),
// only while a page is on screen and layout.news.pictures is on. Nothing here runs without a page.
Singleton {
    id: root
    readonly property bool shown: NewsVoice.pages > 0
    onShownChanged: if (shown) RadioService.measure()      // are the voices on this computer?
    readonly property bool enabled: NewsService.enabled
    readonly property bool pictures: (ShellState.layout.news || {}).pictures !== false
    property var told: []                 // facts and such, which are in no feed
    readonly property var stories: enabled ? Rules.stories(NewsService.latest, told, _waiting) : []
    readonly property var _waiting: NewsService.updates ? Object.assign({ id: "updates" }, NewsService.updates) : null
    property var heard: ({})              // ids, since the shell started
    readonly property int fresh: { const m = NewsService.missed.map(i => i.id); return stories.filter(s => !heard[s.id] && m.includes(s.id)).length }
    readonly property string speaking: NewsVoice.talking && NewsVoice.item ? String(NewsVoice.item.id || "") : ""
    onSpeakingChanged: if (speaking) heard = Object.assign({}, heard, { [speaking]: true })

    function keep(items) {
        const own = items.filter(i => i.id && Rules.OWN.includes(i.kind)).map(i => Object.assign({ at: Math.floor(Date.now() / 1000) }, i))
        if (own.length) told = own.concat(told.filter(t => !own.some(o => o.id === t.id))).slice(0, 6)
    }
    function read(items) { if (items.length) NewsService.read(items, false, true, true) }

    // ── pictures, one at a time ──
    property var files: ({})              // address -> file, or "" when there is none to be had
    function picture(item) { return item && item.image && pictures ? files[item.image] : "" }      // undefined: still being asked for
    readonly property var _wanted: shown && pictures ? stories.map(s => s.image).filter(u => u && files[u] === undefined) : []
    on_WantedChanged: Qt.callLater(_fetch)
    function _fetch() { if (!getter.running && _wanted.length) { getter.url = _wanted[0]; getter.running = true } }
    Process {
        id: getter
        property string url: ""
        command: [Quickshell.shellDir + "/tools/news.py", "picture", url]
        stdout: StdioCollector { id: got }
        onExited: {
            const r = Lines.parse(got.text), next = Object.assign({}, root.files)
            next[getter.url] = r && r.ok ? r.path : ""
            root.files = next
            Qt.callLater(root._fetch)
        }
    }
}
