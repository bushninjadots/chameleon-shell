#!/usr/bin/env node
// notif-history-check — the notification history layer masks input to its visible frame and sits just under
// the bar (no reserved-height double offset). Run: node tools/notif-history-check.mjs
import assert from "node:assert/strict"
import { readFileSync } from "node:fs"
import { join } from "node:path"
import { runInNewContext } from "node:vm"
import { fileURLToPath } from "node:url"

const root = fileURLToPath(new URL("..", import.meta.url))
const read = f => readFileSync(join(root, f), "utf8")
const hist = read("modules/notif/NotifHistory.qml")
const drawer = read("modules/NotificationsDrawer.qml")
const toasts = read("modules/notif/NotifToasts.qml")

assert.ok(hist.trimEnd().split("\n").length <= 350, "NotifHistory over 350 lines")
assert.match(hist, /mask: Region \{ item: drawerFrame \}/, "history layer input masks to the visible frame")
assert.match(hist, /margins \{ top: drawerWin\.drawer\.topClearance(?: - room)?; right: Place\.right\(Ui\.notificationsFrom, [^\n]*Ui\.panelInset\)(?: - room)?; bottom:/, "history drawer keeps the shared top clearance")
{   // next to the bell that opened it, and never off the screen; without one at the top right
    const P = runInNewContext(read("modules/notif/NotifPlace.js").replace(/^\.pragma.*$/m, "") + "\n;({ right, y, WIDE })", { Math })
    assert.equal(P.right(null, 1920, 14), 14); assert.equal(P.y(null, 30, 40, 1000, 300), 40)
    assert.equal(P.right({ side: "right", at: 500, clear: 44 }, 1920, 14), 52)
    assert.equal(P.right({ side: "left", at: 500, clear: 44 }, 1920, 14), 1920 - P.WIDE - 52)
    assert.equal(P.y({ side: "right", at: 500, clear: 44 }, 30, 40, 1000, 300), 360, "level with the bell")
    assert.equal(P.y({ side: "bottom", at: 900 }, 30, 40, 1000, 300), 660)
    for (const at of [0, 400, 960, 1915]) { const r = P.right({ side: "top", at }, 1920, 14); assert.ok(r >= 14 && r + P.WIDE + 14 <= 1920) }
    for (const at of [0, 500, 1080]) { const t = P.y({ side: "right", at, clear: 44 }, 30, 40, 1000, 300); assert.ok(t >= 40 && t + 300 <= 960) }
}
assert.match(drawer, /readonly property real topClearance: Ui\.panelTop\b/, "notification top clearance is the shared one")
assert.ok(!/topClearance:[\s\S]{0,240}topBarReservedHeight/.test(drawer), "top clearance does not add the bar's reserved height again")
assert.match(toasts, /margins \{\s*top: toastWin\.drawer\.topClearance(?: - room)?\s*right: ToastPlace\.rightMargin\(Ui\.cornerPanels,/, "toasts share the same aligned top clearance and keep clear of open panels")
const ui = read("services/Ui.qml")
assert.match(ui, /panelGap: 6\b/, "right-hand panels share a small gap below the bar")
assert.match(ui, /panelTop: panelGap \+ \(ShellState\.barInFrame\("top"\)[^?]*\? ShellState\.topBarReservedHeight : 0\)/, "only a bar that keeps no room of its own is stepped over")
for (const f of ["PrivacyPanel", "essentials/DisplayPopup", "essentials/DrivesPopup", "essentials/ColorPickerPopup"])
    assert.ok(!/margins[^\n]*topBarReservedHeight/.test(read(`modules/${f}.qml`)), f + " adds the bar's reserved height a second time")
// the toasts' right margin: the corner, or beside the open panels that cover it
const { rightMargin } = runInNewContext(read("modules/notif/ToastPlace.js").replace(/^\.pragma library\s*/m, "") + "\n;({ rightMargin })", { Object })
const at = panels => rightMargin(panels, "A", 1920, 332, 14, 6)
assert.equal(at({}), 14, "nothing open: the usual corner")
assert.equal(at({ a: { screen: "A", x1: 1540, x2: 1900 } }), 386, "left of a right-side panel, one gap away")
assert.equal(at({ a: { screen: "B", x1: 1540, x2: 1900 } }), 14, "a panel on another screen does not move them")
assert.equal(at({ a: { screen: "A", x1: 500, x2: 1300 } }), 14, "a centred panel they do not touch does not move them")
assert.equal(at({ a: { screen: "A", x1: 1540, x2: 1900 }, b: { screen: "A", x1: 1100, x2: 1530 } }), 826, "clear of two panels side by side")
assert.equal(at({ a: { screen: "A", x1: 200, x2: 1900 } }), 14, "no room beside it: back to the corner")
assert.equal(at({ a: { screen: "A", x1: 1540, x2: 1900, low: true } }), 14, "a panel at the bottom does not move them")
// a burst of notifications: the closed history builds no cards, and both lists take in changes at most every 120 ms
assert.match(drawer, /function regroup\(\) \{ appGroups = Ui\.notificationsOpen \? grouped\(\) : \[\] \}/, "the closed history holds cards")
assert.match(drawer, /if \(regroupGap\.running\) regroupGap\.again = true/, "the open history rebuilds on every arrival")
assert.match(toasts, /onVisibleToastsChanged: queueSync\(\)/, "toasts follow the list they show")
assert.match(toasts, /if \(marked && !leaveTimer\.running\) leaveTimer\.start\(\)/, "a steady stream keeps cards that left on screen")
console.log("PASS notif history mask + bar alignment")
