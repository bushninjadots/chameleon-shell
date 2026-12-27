pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "deck/DeckRank.js" as Rank
import "deck/DeckAuto.js" as Auto

// DeckChains — your own chains: several commands under one name, listed in the Command Deck and run by
// tools/deck-chain.py. Saved in ~/.local/state/chameleon/deck-chains.json. `draft` is the one being made or changed
// (modules/deck/DeckChainEdit.qml); it stays while you look for the next step.
// A chain can also start by itself, at login or at a time (DeckAuto.js); that works while the shell runs.
Singleton {
    id: root
    readonly property string toolDir: Quickshell.shellDir + "/tools"
    property var chains: []
    property var draft: null             // { id: "" for a new one, name, steps: [{ name, run }], auto, work }
    readonly property var items: chains.map(c => Rank.chainItem(c, toolDir, Auto.says(c))).concat([{
        id: "chain.new", kind: "make", tab: "COMMANDS", group: "Your chains", name: qsTr("Make a chain"), run: "", source: "chain", tui: false, installed: true,
        blurb: qsTr("Several commands under one name, run in one go."), placeholders: [], anatomy: [], words: "chain macro sequence combine several" }])

    property int round: 0                // goes up when one is opened, also the same one again
    function begin(chain) { draft = chain ? { id: chain.id, name: chain.name, steps: chain.steps.slice(), auto: chain.auto, work: chain.work } : { id: "", name: "", steps: [], auto: "", work: false }; round++ }
    function edit(id) { const c = chains.find(x => x.id === id); if (c) begin(c) }
    function change(patch) { if (draft) draft = Object.assign({}, draft, patch) }
    // "" when added, else why not
    function add(item, values) {
        const step = Rank.stepOf(item, values, toolDir)
        if (step.error) return ({
            fields: qsTr("Fill in the fields first (right arrow key)."),
            key: qsTr("This one only works from its keys, so it can't be part of a chain."),
            chain: qsTr("A chain can't be part of another chain."),
            missing: qsTr("It is not installed.")
        })[step.error] || qsTr("Nothing is selected.")
        if (!draft) begin(null)
        change({ steps: draft.steps.concat([step]) })
        return ""
    }
    function addText(text) { const t = String(text).trim(); if (t && draft) change({ steps: draft.steps.concat([{ name: t, run: t }]) }) }
    function drop(index) { if (draft) change({ steps: draft.steps.filter((s, i) => i !== index) }) }
    function lift(index) {               // one place earlier
        if (!draft || index < 1) return
        const s = draft.steps.slice(); s.splice(index - 1, 0, s.splice(index, 1)[0]); change({ steps: s })
    }
    // "" when saved, else what is missing
    function save() {
        if (!draft) return ""
        const name = draft.name.trim()
        if (!name) return qsTr("Give it a name first.")
        if (!draft.steps.length) return qsTr("Add at least one command first.")
        const chain = { id: draft.id || Rank.slugOf(name, chains.map(c => c.id).concat(["new"])), name: name, steps: draft.steps, auto: draft.auto, work: draft.work }
        mark(chain)          // its time today has passed, and so has this login
        store(chains.some(c => c.id === chain.id) ? chains.map(c => c.id === chain.id ? chain : c) : chains.concat([chain]))
        draft = null
        return ""
    }
    function remove(id) { DeckKeys.take("chain." + id); store(chains.filter(c => c.id !== id)) }
    function store(list) { chains = list; file.setText(JSON.stringify({ chains: list }, null, 1) + "\n") }

    FileView {
        id: file
        path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/chameleon/deck-chains.json"      // where tools/deck-chain.py reads it
        printErrors: false
        atomicWrites: true
        onLoaded: {
            try {
                const ok = JSON.parse(text()).chains.filter(c => c && /^[a-z0-9-]{1,40}$/.test(c.id) && c.name && Array.isArray(c.steps))
                root.chains = ok.map(c => ({ id: c.id, name: String(c.name), steps: c.steps.filter(s => s && s.run).map(s => ({ name: String(s.name || s.run), run: String(s.run) })),
                    auto: c.auto === "login" ? "login" : Auto.clock(c.auto || ""), work: c.work === true }))
            } catch (e) {}
            loginDelay.start()
        }
    }

    // ── starting by themselves ──
    readonly property string session: Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") || ""
    property var ran: ({})               // chain id to what it last ran for; kept until you log out or restart the computer
    function mark(chain) {
        const now = new Date(), t = Auto.clock(chain.auto || ""), key = chain.auto === "login" ? "login:" + session
            : t && Auto.minutes(t) <= now.getHours() * 60 + now.getMinutes() ? Auto.dayOf(now) : ""
        const next = Object.assign({}, ran); if (key) next[chain.id] = key; else delete next[chain.id]
        ran = next; ranFile.setText(JSON.stringify(next) + "\n")
    }
    function startDue() {
        Auto.due(chains, new Date(), ran, session).forEach(c => {
            mark(c)
            const it = Rank.chainItem(c, toolDir)
            Quickshell.execDetached([toolDir + "/deck-run.sh", "--log", it.id, c.name, "bg", it.run])
        })
    }
    Timer { id: loginDelay; interval: 4000; onTriggered: root.startDue() }      // the bar, the network and the tray come first
    Timer { interval: 20000; repeat: true; running: Auto.timed(root.chains); onTriggered: root.startDue() }
    FileView {
        id: ranFile
        path: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/chameleon-chains.json"
        blockLoading: true; printErrors: false; atomicWrites: true
        Component.onCompleted: { try { const j = JSON.parse(text()); if (j && typeof j === "object") root.ran = j } catch (e) {} }
    }
}
