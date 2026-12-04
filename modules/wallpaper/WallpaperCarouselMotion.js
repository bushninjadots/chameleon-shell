.pragma library

function wrap(index, count) {
    return count > 0 ? ((index % count) + count) % count : -1
}

function visibleCards(position, count, limit) {
    const length = Math.min(count, limit)
    const first = Math.round(position) - Math.floor((length - 1) / 2)
    const cards = new Array(length)
    for (let i = 0; i < length; ++i) {
        const slot = first + i
        cards[wrap(slot, length)] = { index: wrap(slot, count), offset: slot }
    }
    return cards
}

function edgeFade(offset, length) {
    if (length <= 1) return 1
    const leading = Math.floor((length - 1) / 2)
    const trailing = length - leading - 1
    const edgeDistance = Math.min(offset + leading + 0.5, trailing + 0.5 - offset)
    return Math.max(0, Math.min(1, edgeDistance / 0.68))
}

function projectedTarget(position, velocity) {
    return Math.round(position + Math.max(-3, Math.min(3, velocity * 0.13)))
}
