.pragma library
// SideFit — side sections that can't fit beside the centre give modules up from their inner end (left: the last,
// right: the first) to a +N overflow badge, so the centre is never covered and the outer modules stay put.
// Pure; budgets come from full content widths (hidden modules included), so trimming never feeds back into itself.

// budgets(free, leftNeed, rightNeed, centerFixed) -> { left, right }: content px each side may use; -1 = no limit.
// free = the room both sides share (bar width minus pads, the centre and its gaps). A side that fits in half keeps
// everything and the other side gets the rest; a fixed centre (notch) gives each side exactly half.
function budgets(free, leftNeed, rightNeed, centerFixed) {
    const f = Math.max(0, Number(free) || 0)
    const l = Math.max(0, Number(leftNeed) || 0), r = Math.max(0, Number(rightNeed) || 0)
    const half = f / 2
    if (centerFixed) return { left: l <= half ? -1 : half, right: r <= half ? -1 : half }
    if (l + r <= f) return { left: -1, right: -1 }
    if (l <= half) return { left: -1, right: f - l }
    if (r <= half) return { left: f - r, right: -1 }
    return { left: half, right: half }
}

// hidden(keys, widths, budget, gap, reserve, fromStart) -> the keys to hide, in bar order. widths[k] <= 0.5 means
// folded (idle visualiser): it takes no room and is never hidden. reserve = the badge and its gap, held back only
// when something has to go. fromStart (right section) gives up its first keys and keeps the outer end.
function hidden(keys, widths, budget, gap, reserve, fromStart) {
    if (!(Number(budget) >= 0) || !keys || !keys.length) return []
    const w = k => Math.max(0, Number(widths && widths[k]) || 0)
    const live = keys.filter(k => w(k) > 0.5)
    const g = Math.max(0, Number(gap) || 0)
    let total = 0
    live.forEach((k, i) => { total += w(k) + (i ? g : 0) })
    if (total <= budget) return []
    const limit = budget - Math.max(0, Number(reserve) || 0)
    const order = fromStart ? live.slice().reverse() : live
    const kept = {}
    let used = 0, n = 0
    for (const k of order) {
        const add = (n ? g : 0) + w(k)
        if (used + add > limit) break
        kept[k] = true; used += add; n++
    }
    return live.filter(k => !kept[k])
}
