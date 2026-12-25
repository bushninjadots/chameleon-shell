.pragma library

// PopoutIntent — what the pointer means for the panels that grow out of a bar (BarPopoutStage). Pure rules, no timers:
// the stage describes the moment, these say what to do, and the stage does it.

const REST = 280, PLAYER_REST = 700      // ms a panel waits for a pointer that left; the player's is a longer reach
const NEAR = 40                          // px: closer than this a closing panel turns round instead of finishing first

function graceMs(name) { return name === "player" ? PLAYER_REST : REST }

// Is x over a module, with a little give at its ends?
function over(left, width, x, give) {
    const g = give === undefined ? 4 : give, w = Number(width) || 0
    return w > 0 && Math.abs(x - (Number(left) || 0) - w / 2) <= w / 2 + g
}

// Neighbours hand a panel over; from further than this it closes, rather than crossing the bar.
function tooFar(from, to, barW) {
    return Math.abs((Number(to) || 0) - (Number(from) || 0)) > Math.max(240, 0.35 * (Number(barW) || 0))
}

// A panel still on its way in, with the next one wanted somewhere else: let it finish first.
function finishFirst(open, reveal, from, to) {
    return !open && Number(reveal) > 0 && Math.abs((Number(to) || 0) - (Number(from) || 0)) > NEAR
}

// The pointer moved. now: { onPanel, onBar, hit (over a module that opens on hover), between (on the bar, over no module),
// open, pinned, same (hit is what is open), page (same page, other module), taken (something opened on purpose), far }.
// "hold" keeps things as they are, "leave" starts the wait to close, "show" opens hit, "next" opens it after a moment.
function hover(now) {
    if (now.onPanel) return "hold"
    if (!now.onBar) return "leave"
    if (!now.hit) return now.between ? "hold" : "leave"
    if (!now.open) return now.taken ? "leave" : "show"
    if (now.same) return "hold"
    if (now.page) return "show"
    if (now.far && !now.pinned) return "leave"
    return now.pinned ? "hold" : "next"
}
