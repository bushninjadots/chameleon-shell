#!/usr/bin/env node
// notif-history-check — the notification history layer masks input to its visible frame and sits just under
// the bar (no reserved-height double offset). Run: node tools/notif-history-check.mjs
import assert from "node:assert/strict"
import { readFileSync } from "node:fs"
import { join } from "node:path"
import { fileURLToPath } from "node:url"

const root = fileURLToPath(new URL("..", import.meta.url))
const read = f => readFileSync(join(root, f), "utf8")
const hist = read("modules/notif/NotifHistory.qml")
const drawer = read("modules/NotificationsDrawer.qml")
const toasts = read("modules/notif/NotifToasts.qml")

assert.ok(hist.trimEnd().split("\n").length <= 350, "NotifHistory over 350 lines")
assert.match(hist, /mask: Region \{ item: drawerFrame \}/, "history layer input masks to the visible frame")
assert.match(hist, /margins \{ top: drawerWin\.drawer\.topClearance; right: Ui\.panelInset; bottom:/, "history drawer keeps the shared top clearance")
assert.match(drawer, /readonly property real topClearance: Ui\.panelGap\b/, "notification top clearance is a small gap below the bar")
assert.ok(!/topClearance:[\s\S]{0,240}topBarReservedHeight/.test(drawer), "top clearance does not add the bar's reserved height again")
assert.match(toasts, /margins \{ top: toastWin\.drawer\.topClearance; right: Ui\.panelInset \}/, "toasts share the same aligned top clearance")
const ui = read("services/Ui.qml")
assert.match(ui, /panelGap: 6\b/, "right-hand panels share a small gap below the bar")
for (const f of ["PrivacyPanel", "essentials/DisplayPopup", "essentials/DrivesPopup", "essentials/ColorPickerPopup"])
    assert.ok(!/margins[^\n]*topBarReservedHeight/.test(read(`modules/${f}.qml`)), f + " adds the bar's reserved height a second time")
console.log("PASS notif history mask + bar alignment")
