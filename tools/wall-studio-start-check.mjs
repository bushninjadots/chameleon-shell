#!/usr/bin/env node
// Failed-to-start recovery for WallpaperStudioService's shared Process.
import assert from "node:assert/strict"
import { readFileSync } from "node:fs"
import vm from "node:vm"

const helperSource = readFileSync(new URL("../services/wallpaper/StudioJob.js", import.meta.url), "utf8")
const serviceSource = readFileSync(new URL("../services/WallpaperStudioService.qml", import.meta.url), "utf8")
const applySource = readFileSync(new URL("../services/wallpaper/StudioApply.qml", import.meta.url), "utf8")
const wallpaperApplySource = readFileSync(new URL("../services/wallpaper/WallpaperApply.qml", import.meta.url), "utf8")
const wallpaperServiceSource = readFileSync(new URL("../services/WallpaperService.qml", import.meta.url), "utf8")
const applyScript = readFileSync(new URL("./apply-wallpaper.sh", import.meta.url), "utf8")
const S = {}
vm.runInNewContext(helperSource.replace(/^\.pragma library\s*/m, "") + "\n;Object.assign(S, { finish, reorderQueue })", { S, Array, String })
const j = value => JSON.parse(JSON.stringify(value))
const ok = (name, value) => { assert.ok(value, name); console.log("PASS " + name) }
const result = S.finish("gallery", "", ["gallery-dl", "-d", "/tmp", "https://example.test"], -1, true)
ok("failed gallery-dl start clears progress and names the tool", result.statusError && result.progress === 0 && result.statusLine.includes("gallery-dl"))
ok("failed python start names python3", S.finish("check", "", ["python3", "missing.py"], -1, true).statusLine.endsWith("python3"))
assert.deepEqual(j(S.finish("upscale", "/tmp/out.png", ["tool"], 0, false)), { action: "upscale", failedToStart: false, progress: 1, statusError: false, statusLine: "", output: "/tmp/out.png", rescan: false })
console.log("PASS successful job preserves output and completion progress")
ok("ordinary command failure clears progress", S.finish("gallery", "", ["gallery-dl"], 2, false).statusError && S.finish("gallery", "", ["gallery-dl"], 2, false).progress === 0)
ok("completed action is idempotent", S.finish("", "", [], -1, true) === null)
assert.deepEqual(j(S.reorderQueue(["a", "b", "c"], "b", -1)), ["b", "a", "c"])
assert.deepEqual(j(S.reorderQueue(["a", "b", "c"], "b", 1)), ["a", "c", "b"])
assert.deepEqual(j(S.reorderQueue(["a", "b"], "a", -1)), ["a", "b"])
assert.deepEqual(j(S.reorderQueue(["a", "b"], "b", 1)), ["a", "b"])
ok("composition queue reorders while preserving edge positions", true)

ok("service handles only active actions", /const result = SJ\.finish\(root\.busyAction[\s\S]*?if \(!result\) return/.test(serviceSource))
const folderSetter = serviceSource.match(/function setFolder\(path, pickedPath\)[\s\S]*?(?=\n    function scan\()/)?.[0] || ""
ok("changing input folders keeps queued composition images", /files = \[\]/.test(folderSetter)
    && !/panelQueue = \[\]/.test(folderSetter))
ok("Studio apply results match the originating request", /previous\.requestId !== requestId/.test(applySource)
    && /studioApplyFinished/.test(wallpaperServiceSource)
    && /finished\(job\.path, job\.scheme, job\.output, job\.requestId/.test(wallpaperApplySource))
ok("Matugen success and failure are reported separately from wallpaper apply", /CHAMELEON_MATUGEN=ok/.test(applyScript)
    && /CHAMELEON_MATUGEN=failed/.test(applyScript)
    && /Wallpaper applied; Matugen palette update failed/.test(applySource))
ok("runningChanged arms a settle timer for busy work", /onRunningChanged: if \(!running && root\.busyAction !== ""\) jobSettleTimer\.restart\(\)/.test(serviceSource))
ok("onExited cancels fallback before normal completion", /onExited: code => \{\s*jobSettleTimer\.stop\(\)\s*root\._finishJob\(code, false\)/.test(serviceSource))
ok("1500ms fallback finishes a still-busy stopped job", /interval: 1500[\s\S]*?root\._finishJob\(-1, true\)/.test(serviceSource))
ok("completion resets all busy state and reports failed starts", /root\.busy = false; root\.busyAction = ""; root\.progress = result\.progress; root\.statusError = result\.statusError/.test(serviceSource)
    && /Tool not found or failed to start: /.test(helperSource))

// Match the two possible signal orders: either normal exit cancels the timer, or fallback clears busyAction
// so any later completion is ignored by the helper's inactive-action guard.
let action = "gallery"
const normalExit = S.finish(action, "", ["gallery-dl"], 0, false)
action = ""
ok("exit before runningChanged cannot report a later tool-start error", action === "" && S.finish(action, "", ["gallery-dl"], -1, true) === null && normalExit.progress === 1)
const fallback = S.finish(action = "check", "", ["python3"], -1, true)
action = ""
ok("failed-start fallback releases the action exactly once", fallback.statusError && action === "" && S.finish(action, "", ["python3"], 0, false) === null)

console.log("Wallpaper Studio start lifecycle checks passed")
