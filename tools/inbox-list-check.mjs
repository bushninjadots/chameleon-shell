#!/usr/bin/env node
// inbox-list-check — tools/inbox-list.py. Run: node tools/inbox-list-check.mjs
import assert from "node:assert/strict"
import { execFileSync } from "node:child_process"
import { mkdtempSync, writeFileSync, utimesSync, rmSync } from "node:fs"
import { tmpdir } from "node:os"
import { join } from "node:path"

const dir = mkdtempSync(join(tmpdir(), "inbox-check-"))
try {
    const older = join(dir, "older.txt")
    const newer = join(dir, "newer photo.png")
    const partial = join(dir, "half.part")
    writeFileSync(older, "old")
    writeFileSync(newer, "new")
    writeFileSync(partial, "partial")
    utimesSync(older, 1000, 1000)
    utimesSync(newer, 2000, 2000)
    utimesSync(partial, 3000, 3000)

    const out = execFileSync("python3", ["tools/inbox-list.py", dir], { encoding: "utf8" })
    const result = JSON.parse(out)

    assert.equal(result.count, 2, "partial files are ignored")
    assert.equal(result.items[0].name, "newer photo.png", "newest first")
    assert.equal(result.items[1].name, "older.txt", "older second")
    assert.equal(result.items[0].size, 3, "size reported")
    assert.ok(result.items[0].uri.startsWith("file://"), "uri reported")
    console.log("inbox-list-check: 5 checks passed")
} finally {
    rmSync(dir, { recursive: true, force: true })
}
