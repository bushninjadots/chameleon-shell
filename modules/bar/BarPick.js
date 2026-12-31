.pragma library

// BarPick — which bar a shortcut talks to (shell.qml).

// the top bar on the focused screen, or the bottom one where that is the only bar
function focused(tops, lows, monitor) {
    const on = list => list.find(i => monitor && i.screen && i.screen.name === monitor.name) || list[0]
    const top = on(tops), low = on(lows)
    return low && low.activeBar && !low.isRuler && !(top && top.activeBar) ? low : top
}
// the Control Center's button on that bar, else on whichever bar, side or corner of the same screen has one
function door(doors, bar) {
    const here = d => d && d.bar && bar && d.bar.screen === bar.screen && d.bar.visible
    return doors.find(d => here(d) && d.bar === bar) || doors.find(here) || null
}
