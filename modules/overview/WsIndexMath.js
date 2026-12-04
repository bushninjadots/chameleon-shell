.pragma library
// WsIndexMath — pure rules for the workspace index switcher (pen.dev sandbox wsindex.js, layout.switcherStyle = "index"):
// which rows exist, their names, which windows sit on each, and the open-clock easing. No Qt objects; the node check loads it.

const NAMES = ["", "main", "code", "media", "comms", "scratch", "float"]
const DENSE_MAX = 12          // fill gaps up to here; beyond it only workspaces that exist get a row

function nameOf(id) { return NAMES[id] || ("ws " + id) }
function pad2(n) { return n < 10 ? "0" + n : String(n) }
function wrap(i, n) { return n > 0 ? ((i % n) + n) % n : 0 }

// Rows: 1 .. max(6, highest existing id up to DENSE_MAX), plus any existing id above DENSE_MAX.
function rowIds(existing) {
    const ids = (existing || []).map(Number).filter(n => isFinite(n) && n > 0 && Math.floor(n) === n)
    let top = 6
    for (const n of ids) if (n <= DENSE_MAX && n > top) top = n
    const out = []
    for (let i = 1; i <= top; i++) out.push(i)
    for (const n of ids.slice().sort((a, b) => a - b)) if (n > top && out.indexOf(n) < 0) out.push(n)
    return out
}

// One entry per row: { id, name, wins: [{ addr, cls, title, focused, hidden }] } — windows left to right as tiled.
function rows(ids, clients, focusedAddr) {
    const by = ({})
    for (const c of clients || []) {
        if (!c || !c.address || c.mapped === false) continue
        const ws = c.workspace && typeof c.workspace === "object" ? c.workspace.id : c.workspace
        if (!(ws > 0)) continue
        ;(by[ws] = by[ws] || []).push(c)
    }
    return (ids || []).map(id => {
        const list = (by[id] || []).slice().sort((a, b) => {
            const pa = a.at || [0, 0], pb = b.at || [0, 0]
            return pa[0] - pb[0] || pa[1] - pb[1]
        })
        return {
            id: id, name: nameOf(id),
            wins: list.map(c => ({ addr: String(c.address), cls: String(c["class"] || c.initialClass || ""),
                                   title: String(c.title || ""), focused: c.address === focusedAddr, hidden: c.hidden === true }))
        }
    })
}

function indexOfId(list, id) {
    for (let i = 0; i < (list || []).length; i++) if (list[i].id === id) return i
    return -1
}

// Eased 0..1 progress of a stage that starts at `start` design ms and lasts `len` (OutCubic, like the sandbox --ease).
function phase(clock, start, len) {
    const t = Math.max(0, Math.min(1, (clock - start) / Math.max(1, len)))
    return 1 - Math.pow(1 - t, 3)
}
