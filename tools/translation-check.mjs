import assert from "node:assert/strict"
import { readFileSync } from "node:fs"
import { spawnSync } from "node:child_process"
const read = f => readFileSync(new URL("../" + f, import.meta.url), "utf8")
const src = read("modules/launcher/LauncherSources.qml")
assert.doesNotMatch(src, /transTimer|transProc.command = .*tq.text/)
assert.match(src, /onTransQueryChanged: syncTrans\(\)/)
assert.doesNotMatch(src.split("function syncTrans()")[1].split("function submitTranslation")[0], /running = true|submitTranslation/)
assert.match(read("modules/Launcher.qml"), /item.kind === "SUBMIT".*submitTranslation/)
assert.match(read("services/state/LayoutState.qml"), /translationMyMemory: false/)
const probe = `import io, runpy, sys
m = runpy.run_path(sys.argv[1])
calls = []
def fake(src, dst, text):
    assert text == "private draft"
    calls.append("google")
    raise OSError()
def fallback(*args):
    calls.append("fallback")
    return {"ok": True}
m["main"].__globals__.update(try_google=fake, try_mymemory=fallback)
for flags, expected in [([], ["google"]), (["--allow-mymemory"], ["google","fallback"])]:
    calls.clear()
    sys.argv = ["translate","auto","es"] + flags
    sys.stdin = io.StringIO("private draft")
    m["main"]()
    assert calls == expected
`
const r = spawnSync("python3", ["-I", "-c", probe, new URL("launcher-translate.py", import.meta.url).pathname], { encoding: "utf8" })
assert.equal(r.status, 0, r.stderr)
console.log("translation-check passed")
