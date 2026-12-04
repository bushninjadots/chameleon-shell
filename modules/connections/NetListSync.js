.pragma library

// NetListSync — turn the rows a ListModel holds (keys, in order) into the next scan's keys with in-place edits, so the
// Wi-Fi list keeps its delegates across scans instead of rebuilding every row (WS3 V7). Pure; checked by
// tools/netlist-sync-check.mjs.

// -> [{ op: "remove", index } | { op: "move", from, to } | { op: "insert", index, key }], applied in order
function plan(oldKeys, newKeys) {
    const cur = (oldKeys || []).slice()
    const next = (newKeys || []).slice()
    const ops = []
    const wanted = Object.create(null)   // null prototype: an SSID named "constructor" must not look present
    for (let i = 0; i < next.length; i++) wanted[next[i]] = true
    for (let i = cur.length - 1; i >= 0; i--) {                 // gone rows first, from the end (indices stay valid)
        if (!wanted[cur[i]]) { ops.push({ op: "remove", index: i }); cur.splice(i, 1) }
    }
    for (let i = 0; i < next.length; i++) {
        if (cur[i] === next[i]) continue
        const j = cur.indexOf(next[i], i + 1)
        if (j >= 0) { ops.push({ op: "move", from: j, to: i }); cur.splice(i, 0, cur.splice(j, 1)[0]) }
        else { ops.push({ op: "insert", index: i, key: next[i] }); cur.splice(i, 0, next[i]) }
    }
    return ops
}

// reference applier (the QML side calls ListModel.remove / move / insert with the same arguments)
function apply(keys, ops) {
    const out = (keys || []).slice()
    for (const o of ops) {
        if (o.op === "remove") out.splice(o.index, 1)
        else if (o.op === "move") out.splice(o.to, 0, out.splice(o.from, 1)[0])
        else if (o.op === "insert") out.splice(o.index, 0, o.key)
    }
    return out
}
