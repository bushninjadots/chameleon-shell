.pragma library

// Invented agents and an hour of history (port of herdr-notch Demo.swift) for `qs ipc call herdr demo true`:
// screenshots and QA that show no one's real work. Nothing here touches herdr, and demo history is never saved.

const AGENTS = [
    // id, machine, space, app, state (hc status), title, minutes ago, parent, summary
    ["t1", "", "checkout-api", "claude-code", "blocked", "Add idempotency keys to refunds", 9, "", "Refund retries must not charge twice"],
    ["t2", "", "checkout-api", "codex", "done", "Review the webhook retry change", 31, "", ""],
    ["t3", "", "docs-site", "claude-code", "working", "Rewrite the quickstart", 35, "", ""],
    ["t4", "build-box", "mobile-app", "claude-code", "working", "Fix the offline sync queue", 22, "", ""],
    ["t5", "build-box", "mobile-app", "claude-code", "working", "Reproduce the crash on a cold start", 18, "t4", ""],
    ["t6", "build-box", "mobile-app", "claude-code", "done", "List the queue's failure modes", 12, "t4", ""],
    ["t7", "build-box", "data-pipeline", "codex", "done", "Backfill last week's events", 12, "", ""],
    ["t8", "gpu-rig", "search-index", "claude-code", "working", "Rebuild the embeddings", 14, "", ""],
    ["t9", "gpu-rig", "billing-export", "codex", "idle", "Monthly export", 600, "", ""]
]
// state, minutes ago it started, minutes ago it ended (0 = still going)
const SPANS = {
    "t1": [["needs", 58, 41], ["needs", 41, 22], ["working", 22, 9], ["needs", 9, 0]],
    "t2": [["working", 50, 31], ["done", 31, 0]],
    "t3": [["working", 35, 0]],
    "build-box/t4": [["needs", 47, 38], ["working", 38, 30], ["done", 30, 22], ["working", 22, 0]],
    "build-box/t5": [["working", 18, 0]],
    "build-box/t6": [["working", 20, 12], ["done", 12, 0]],
    "build-box/t7": [["working", 56, 52], ["done", 52, 44], ["working", 44, 12], ["done", 12, 0]],
    "gpu-rig/t8": [["working", 14, 0]]
}
const VISITS = [["", "docs-site", 57, 44], ["", "checkout-api", 22, 15], ["build-box", "mobile-app", 15, 10], ["", "checkout-api", 2, 0]]
const TAIL = [
    "The refund handler now stores an idempotency key per request and returns the first result on a retry. The unit tests pass; I have not run it against the payment sandbox.",
    "I need a decision before going on: should a retry with the same key but a different amount be rejected, or treated as a new refund?"
]

function addr(machine, id) { return machine ? machine + "/" + id : id }
function spaceId(machine, space) { return machine ? machine + "/sp-" + space : "sp-" + space }

// one `hc events --json` snapshot line, so the real parser (HerdrParse.snapshot) builds the model
function line(nowMs) {
    const terminals = AGENTS.map(a => ({
        address: addr(a[1], a[0]), state: "live", title: a[5], cwd: (a[1] ? "/srv/" : "/home/demo/code/") + a[2],
        parent: a[7] ? addr(a[1], a[7]) : "", status_ms: nowMs - a[6] * 60000,
        status: { state: a[4], app: a[3] }, labels: { "herdr.space": "sp-" + a[2], "herdr.summary": a[8] }
    }))
    return JSON.stringify({ terminals: terminals })
}

function history(nowMs) {
    const h = { version: 2, since: nowMs - 3 * 3600000, meta: Object.create(null), spans: Object.create(null), you: [] }
    for (const a of AGENTS) {
        const id = addr(a[1], a[0])
        h.meta[id] = { space: a[2], spaceID: spaceId(a[1], a[2]), machine: a[1], title: a[5], app: a[3], parent: a[7] ? addr(a[1], a[7]) : "" }
    }
    for (const [id, spans] of Object.entries(SPANS))
        h.spans[id] = spans.map(s => ({ state: s[0], start: nowMs - s[1] * 60000, end: s[2] === 0 ? null : nowMs - s[2] * 60000 }))
    h.you = VISITS.map(v => ({ spaceID: spaceId(v[0], v[1]), space: v[1], start: nowMs - v[2] * 60000, end: v[3] === 0 ? null : nowMs - v[3] * 60000 }))
    return h
}

function tail() { return TAIL.slice() }
