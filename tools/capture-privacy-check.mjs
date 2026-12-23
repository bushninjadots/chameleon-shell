import assert from "node:assert/strict"
import { mkdtempSync, writeFileSync, readdirSync, statSync, rmSync } from "node:fs"
import { spawnSync } from "node:child_process"
import { join } from "node:path"
import { tmpdir } from "node:os"
const dir = mkdtempSync(join(tmpdir(), "capture-test-"))
try {
    const stub = (name, body) => writeFileSync(join(dir, name), "#!/bin/bash\n" + body, {mode:0o700})
    stub("slurp", '[[ -z "$CANCEL" ]] && echo "0,0 1x1"')
    stub("grim", 'echo png > "$3"; [[ -z "$FAIL" ]]')
    stub("magick", 'echo crop > "$5"')
    stub("curl", '[[ -z "$FAIL" ]] && echo https://lens.google.com/results')
    stub("setsid", "exit 0")
    stub("wl-copy", 'cat > "$TMPDIR/copied"')
    const run = (script, args, opts={}) => spawnSync("bash", [new URL(script+".sh", import.meta.url).pathname, ...args],
        {encoding:"utf8", env:{PATH:dir+":/usr/bin", TMPDIR:dir, CHAMELEON_SCREENSHOT_DIR:dir, ...opts}})
    const files = () => readdirSync(dir).sort()
    const initial = files()
    assert.notEqual(run("screenshot", ["region"], {CANCEL:"1"}).status, 0)
    assert.notEqual(run("screenshot", ["region"], {FAIL:"1"}).status, 0)
    assert.deepEqual(files(), initial)
    const shots = [1,2].map(() => run("screenshot", ["region"]).stdout.trim())
    assert.notEqual(...shots)
    for (const f of shots) assert.equal(statSync(f).mode & 0o777, 0o600)
    assert.deepEqual(shots.map(f => f.split("\n").length), [1, 1])       // only the path, unless asked where it was taken
    const placed = run("screenshot", ["region", "where"]).stdout.trim().split("\n")
    assert.equal(placed[1], "0,0 1x1")
    rmSync(placed[0])
    const before = files()
    assert(before.includes("copied"))
    const args = ["search", shots[0], "0", "0", "1", "1"]
    assert.equal(run("lens", args).status, 0)
    assert.equal(run("lens", args, {FAIL:"1"}).status, 4)
    assert.equal(run("lens", ["capture"], {FAIL:"1"}).status, 2)
    assert.deepEqual(files(), before)
} finally { rmSync(dir, {recursive:true,force:true}) }
console.log("capture-privacy-check passed")
