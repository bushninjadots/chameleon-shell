import assert from "node:assert/strict"
import { spawnSync } from "node:child_process"
import { mkdtempSync, rmSync } from "node:fs"
import { join } from "node:path"
import { tmpdir } from "node:os"
const dir = mkdtempSync(join(tmpdir(), "stash-check-"))
try {
    const probe = `import runpy, sys, json
from pathlib import Path
m = runpy.run_path(sys.argv[1])
root = Path(sys.argv[2])
sys.argv = ["ingest", str(root)]
src = root / "file name"
history = m["HISTORY"]
history.write_text(json.dumps(dict(status="received", timestamp=1, file_path=str(src), file_size=0)))
m["main"]()
src.write_bytes(b"unfinished")
m["main"]()
claim, = root.glob(".claim-*/file name")
assert claim.read_bytes() == b"unfinished"
claim.write_bytes(b"")
src.write_bytes(b"replacement")
m["main"]()
assert src.read_bytes() == b"replacement" and not claim.exists()
copy, = root.glob("chameleon/stash/*/content/file name")
assert copy.read_bytes() == b""
copy.write_bytes(b"bad")
src.write_bytes(b"abc")
m["import_claim"].__globals__["add"] = lambda _: {"value":copy.as_uri()}
try:
    m["import_claim"](src,"received",{})
except RuntimeError:
    pass
else:
    raise AssertionError("same-size corruption accepted")
`
    const r = spawnSync("python3", ["-I", "-c", probe, new URL("stash-ingest.py", import.meta.url).pathname, dir],
        {encoding:"utf8", env:{...process.env, XDG_DATA_HOME:dir, XDG_STATE_HOME:dir, LOCALGO_HISTORY:join(dir,"history")}})
    assert.equal(r.status, 0, r.stderr)
} finally { rmSync(dir, {recursive:true,force:true}) }
console.log("stash-ingest-check passed")
