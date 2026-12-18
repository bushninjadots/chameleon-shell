.pragma library

// Stable address order keeps a strand in place when its status changes.
// At most eight sectors are legible at clock size. Keep attention requests
// visible even if the remaining terminals overflow.
function pack(agents) {
    const rows = Object.values(agents || {}).sort((a, b) => a.address.localeCompare(b.address))
    const states = { idle: 0, working: 1, done: 2, needs: 3, fault: 3 }
    if (rows.length > 8) rows.sort((a, b) => states[b.state] - states[a.state])
    let bits = 0, waiting = false, working = false
    const done = []
    for (let i = 0; i < rows.length; i++) {
        const row = rows[i], code = states[row.state] || 0
        if (i < 8) bits |= code << (2 * i)
        if (code === 2) done.push(row.address)
        if (code === 3) waiting = true
        if (code === 1) working = true
    }
    return { count: Math.min(8, rows.length), bits, waiting, working, done }
}

function shape(s) {
    if (s.focus) return "halo"
    if (s.gaming) return "fracture"
    if (s.waiting) return "eclipse"
    if (s.transfer) return "halo"
    if (s.event) return s.event
    if (s.low) return "fracture"
    if (s.working && s.conscious) return "logogram"
    if (s.music) return "vortex"
    if (s.hot) return "nebula"
    return s.base
}
