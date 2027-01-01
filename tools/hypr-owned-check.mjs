#!/usr/bin/env node
// hypr-owned-check — the shell writes only the Hyprland options that were chosen in it (services/hypr/HyprOwned.js); the
// rest of your own configuration stays as it is. Run: node tools/hypr-owned-check.mjs
import assert from "node:assert/strict"
import { readFileSync } from "node:fs"
import { join } from "node:path"
import { runInNewContext } from "node:vm"
import { fileURLToPath } from "node:url"

const root = fileURLToPath(new URL("..", import.meta.url)), read = f => readFileSync(join(root, f), "utf8")
const lib = (f, names, more = {}) => runInNewContext(read(f).replace(/^\.(pragma|import).*$/gm, "") + "\n;({ " + names + " })", { JSON, Object, Math, Number, String, Boolean, Array, ...more })
const Options = lib("services/hypr/HyprOptions.js", "setNested")
const H = { clone: o => JSON.parse(JSON.stringify(o)) }
const O = lib("services/hypr/HyprOwned.js", "OPTIONS, all, owns, adds, own, tree, reply, adopt", { Options, H })
const plain = o => JSON.parse(JSON.stringify(o))

const defaults = { layout: "dwindle", vrr: 0, animations: { enabled: true }, scrolling: { direction: "right", column_width: 0.5 },
    dwindle: { preserve_split: true }, master: { mfact: 0.55, orientation: "left" },
    decoration: { gaps_in: 5, border_size: 2, rounding: 10, active_opacity: 1, blur_enabled: true }, owned: [] }

assert.deepEqual(plain(O.tree(defaults, defaults)), {}, "a new install writes nothing of yours over")
const mine = O.own({ ...defaults, decoration: { ...defaults.decoration, rounding: 4 } }, ["decoration.rounding"])
assert.deepEqual(plain(O.tree(mine, defaults)), { decoration: { rounding: 4 } }, "what you chose in the shell, and only that")
assert.equal(O.own(mine, ["decoration.rounding"]), mine, "chosen twice is listed once")
assert.ok(!O.adds(mine, "owned") && !O.adds(mine, "owned.0"), "the list does not list itself")
assert.deepEqual(plain(O.tree({ ...defaults, presetSet: { border_size: true } }, defaults)), { general: { border_size: 2 } }, "what a look set counts too")

const old = plain(O.tree({ ...defaults, owned: ["*"] }, defaults))
assert.equal(old.general.border_size, 2); assert.equal(old.input.mouse_refocus, false); assert.equal(old.misc.focus_on_activate, true)
assert.match(read("services/state/StateRepair.js"), /owned = \["\*"\]|owned: \["\*"\]/, "settings from before the list keep everything they had")

// what Hyprland says now is shown for the options that are not ours
assert.equal(O.reply({ int: 7 }, 2), 7); assert.equal(O.reply({ css: "20 20 20 20" }, 5), 20); assert.equal(O.reply({ custom: "1 2 3 4" }, 5), undefined)
assert.equal(O.reply({ bool: false }, true), false); assert.equal(O.reply({ str: "[[EMPTY]]" }, "x"), undefined); assert.equal(O.reply(null, 1), undefined)
for (const none of [{ css: "" }, { custom: " " }, { str: "" }]) assert.equal(O.reply(none, 5), undefined, "an empty answer is not a zero")
const live = O.adopt(mine, defaults, { "decoration:rounding": { int: 22 }, "general:border_size": { int: 6 } })
assert.equal(live.decoration.rounding, 4, "your choice in the shell stands"); assert.equal(live.decoration.border_size, 6)
assert.equal(mine.decoration.border_size, 2, "the settings themselves are not touched")
assert.equal(O.adopt(live, defaults, { "general:border_size": { int: 6 } }), live, "nothing new, no new object")
console.log("hypr-owned-check: OK")
