.pragma library

// NotifPlace — where the list of notifications opens: next to the bell that was pressed, or at the top right when a key or a
// corner of the screen opened it. from: Ui.notificationsFrom { side, at, clear } (NotificationsModule.place) or null.
var WIDE = 376

function beside(from) { return !!from && (from.side === "left" || from.side === "right") }

// its distance from the right side of the screen
function right(from, screenW, inset) {
    var most = Math.max(inset, screenW - WIDE - inset)
    if (!from) return inset
    if (from.side === "right") return Math.max(inset, from.clear + 8)
    if (from.side === "left") return Math.max(inset, screenW - WIDE - Math.max(inset, from.clear + 8))
    return Math.round(Math.max(inset, Math.min(most, screenW - from.at - WIDE / 2)))
}
// its top in the window, which begins `top` px down the screen and is `room` px wider all round than what it may fill
function y(from, top, room, windowH, h) {
    var most = Math.max(room, windowH - room - h)
    if (beside(from)) return Math.round(Math.max(room, Math.min(most, from.at - top + room - h / 2)))
    return from && from.side === "bottom" ? Math.round(most) : room
}
