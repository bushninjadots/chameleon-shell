.pragma library

// HerdrDemo — a made-up afternoon of coding agents, for `qs ipc call herdr demo true`: pictures and checks that show
// nobody's real work. herdr itself is not asked, and none of this is saved. Times are minutes before now.

// machine ("" = this one) → space → its agents. past: [state, from, to], to 0 = still so. age: minutes in the state now.
const DAY = {
    "": {
        "bakery-orders": [
            { id: "a1", app: "claude-code", now: "blocked", age: 7, title: "Let customers change a pick-up time", note: "Changing an order after the oven has started",
              past: [["working", 55, 40], ["needs", 40, 28], ["working", 28, 7], ["needs", 7, 0]] },
            { id: "a2", app: "codex", now: "done", age: 25, title: "Check the opening-hours change", past: [["working", 46, 25], ["done", 25, 0]] }
        ],
        "star-map": [{ id: "a3", app: "claude-code", now: "working", age: 33, title: "Draw the constellation lines", past: [["working", 33, 0]] }]
    },
    "attic": {
        "trail-app": [
            { id: "b1", app: "claude-code", now: "working", age: 19, title: "Keep the map usable without a signal",
              past: [["needs", 52, 44], ["working", 44, 31], ["done", 31, 19], ["working", 19, 0]] },
            { id: "b2", app: "claude-code", now: "working", age: 13, title: "Measure how big a saved map gets", helps: "b1", past: [["working", 13, 0]] },
            { id: "b3", app: "claude-code", now: "done", age: 10, title: "List what breaks when the signal drops", helps: "b1", past: [["working", 17, 10], ["done", 10, 0]] }
        ],
        "bird-counter": [{ id: "b4", app: "codex", now: "done", age: 15, title: "Count last spring's recordings again",
            past: [["working", 59, 50], ["done", 50, 39], ["working", 39, 15], ["done", 15, 0]] }]
    },
    "workshop": {
        "photo-sorter": [{ id: "c1", app: "claude-code", now: "working", age: 16, title: "Find near-identical pictures", past: [["working", 16, 0]] }],
        "seed-library": [{ id: "c2", app: "codex", now: "idle", age: 480, title: "Yearly stock list" }]
    }
}
// where you were looking: machine, space, from, to
const LOOKED = [["", "star-map", 54, 42], ["", "bakery-orders", 27, 18], ["attic", "trail-app", 18, 11], ["", "bakery-orders", 3, 0]]
const SAID = [
    "Customers can now move their pick-up time from the order page, and the kitchen list follows. The tests pass. I have only tried it with made-up orders.",
    "One thing I need from you: when the oven has already started on an order, should the page refuse the change, or let it through and warn the kitchen?"
]

const MIN = 60000
function on(machine, name) { return (machine ? machine + "/" : "") + name }

// every agent with the machine and space it is on
function everyone() {
    const all = []
    for (const machine in DAY) for (const space in DAY[machine]) for (const agent of DAY[machine][space])
        all.push(Object.assign({ machine: machine, space: space, address: on(machine, agent.id), parent: agent.helps ? on(machine, agent.helps) : "" }, agent))
    return all
}
function stretch(from, to, nowMs) { return { start: nowMs - from * MIN, end: to ? nowMs - to * MIN : null } }

// what herdr would send (`hc events --json`), so the demo runs through the real parser
function line(nowMs) {
    return JSON.stringify({ terminals: everyone().map(a => ({
        address: a.address, parent: a.parent, title: a.title, state: "live", cwd: (a.machine ? "/srv/" : "/home/demo/code/") + a.space,
        status: { app: a.app, state: a.now }, status_ms: nowMs - a.age * MIN, labels: { "herdr.space": "sp-" + a.space, "herdr.summary": a.note || "" }
    })) })
}

// the hour behind it, as HerdrHistory keeps it
function history(nowMs) {
    const spans = {}, meta = {}
    for (const a of everyone()) {
        meta[a.address] = { machine: a.machine, space: a.space, spaceID: on(a.machine, "sp-" + a.space), title: a.title, app: a.app, parent: a.parent }
        if (a.past) spans[a.address] = a.past.map(p => Object.assign({ state: p[0] }, stretch(p[1], p[2], nowMs)))
    }
    const you = LOOKED.map(v => Object.assign({ space: v[1], spaceID: on(v[0], "sp-" + v[1]) }, stretch(v[2], v[3], nowMs)))
    return { version: 2, since: nowMs - 180 * MIN, meta: meta, spans: spans, you: you }
}

function tail() { return SAID.slice() }
