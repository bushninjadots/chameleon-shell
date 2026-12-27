.pragma library

// The toasts' right margin: `inset`, or just left of every open panel (Ui.cornerPanels) that covers their column.
// With no room left on that side they keep their usual corner.
function rightMargin(panels, screenName, screenW, toastW, inset, gap) {
    const open = Object.keys(panels || {}).map(k => panels[k]).filter(p => p && !p.low && p.screen === screenName)
    let right = inset
    for (let pass = 0; pass <= open.length; pass++) {
        const hit = open.find(p => p.x1 < screenW - right && p.x2 > screenW - right - toastW)
        if (!hit) return right
        right = screenW - hit.x1 + gap
        if (right + toastW > screenW - inset) return inset
    }
    return inset
}
